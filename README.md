# VIctory — Bygone Fork (AMD RDNA4 & D3D12 Performance / Stability Fork)

An open-source **Xbox Series X|S (Scarlett) GDK & Direct3D 12 compatibility and shader translation layer** for Windows, forked from [VIctory](https://github.com/fxceless/victory-fork) and engineered for **modern AMD RDNA4 GPUs (RX 9000 series)**, **16 GB RAM / 16 GB VRAM systems**, low-latency multi-threaded command submission, and full hardware-emulated ray tracing.

> **Legal & Clean-Room Notice:** This repository contains **only** clean-room compatibility, HLE, D3D12 translation, and shader-compiler source code. It includes **zero copyrighted game assets, zero binaries, zero keys, zero dumps, and zero game-specific binary patches**. Users must supply their own legally obtained Xbox Series X|S GDK binaries.

---

## Key Engineering Improvements in Bygone Fork

### 1. Eliminated 7.7 ms Cross-Thread `HostHeap` Lock Convoy
- Wrapped parallel `victory-views` descriptor workers (`heap_buffer_pass`) in nesting-safe `HostHeap::with_texture_batch` so workers coalesce texture-queue updates into a single lock acquisition instead of contending per slot.
- Refactored `HostHeap::mirror`, `texture_slot_show_after`, and `texture_slot_publish` to release the striped `made` bucket lock **before** touching `self.textures` (`finish_note_texture`), eliminating lock-ordering convoys across all 5 title recording threads, `victory-aside`, and `victory-views`.
- **Measured impact:** Descriptor sync dropped from **5.57 ms → 1.94 ms/frame** with **0.00 ms** mutex wait.

### 2. Two-Pass Relay Early-Wakeup & Submission Path Optimization
- Split `victory-relay` landing (`crates/victory-gpu/src/host.rs`) into two passes:
  - **Pass 1 (Critical Path):** Lands CPU-visible read-backs, memory writes, and fence signals immediately so waiting title threads wake up as early as possible.
  - **Pass 2 (Background):** Recycles host card buffers, preludes, command lists, and descriptor tables after the title has already resumed recording the next frame.
- Gated `Host::card_sent` diagnostic fence signals (`VICTORY_CARD_CLOCK=0` by default when `INFO` logging is off), eliminating a redundant `ID3D12CommandQueue::Signal` + mutex + condvar wakeup on every submission in release builds.

### 3. AMD RDNA4 Violet/Blue & NaN Screen-Probe Sanitizer
- Filters both `NaN`/`Inf` and electric blue-violet `CS_ScreenProbes_TemporalResolve` garbage (`was.b > 2.5 * was.g && was.b > was.r && was.b > 0.02`, ported from community PR #29 by **Ahyildiz**) across `raise`, `clear_air`, and standalone `SANITIZE` passes in `crates/victory-gpu/src/ambient.rs`.
- Eliminates blue/purple sky blocks and glowing eye/mouth reflections without muting real sky or sunsets.

### 4. 16 GB VRAM / 16 GB RAM Stability & Community Renderer Fixes (`v10`)
- **Dedicated Card-Buffer Scaling (`shadow.rs`):** Tuned 16 GB VRAM adapters (`12–20 GiB` local budget) to `(4, 3072)` MiB (~6 GiB with before-twins), avoiding Windows' 7.36 GiB WDDM shared-RAM `0x8007000E` ceiling on 16 GB PCs.
- **6-Core CPU Helper Thread Priority (PR #22 by Indy2l):** Raises helper/worker threads (`victory-views`, `victory-aside`, `victory-land`, `shadow`) to `ABOVE_NORMAL` so 6-core CPUs don't starve the GPU submission thread.
- **BC7 Rotation Mode Fix (PR #23 by fxceless / CuteBooty):** Restricts BC7 channel rotation to modes 4 and 5 only in `crates/victory-formats/src/bcpack.rs`, fixing corrupted BC7 textures.
- **Raw Buffer View Clamping (PR #24 by lichenlang89 / CuteBooty):** Clamps out-of-bounds raw buffer SRVs/UAVs to the host shadow buffer extent in `crates/victory-gpu/src/descriptor/host.rs`.
- **Dynamic Descriptor Slot Heap Identity (PR #28 by wike1701 / fxceless):** Tags every `HostHeap` with a monotonic `NEXT_ID` so stale command lists resetting after heap replacement cannot free live dynamic descriptor slots belonging to another list.

### 5. AMD FSR 3 Frame Generation (`v11`, Native Series X & Series S)
- Added `crates/victory-gpu/src/fsr_fg.rs` (FidelityFX SDK 2.x DX12 frame interpolation swap chain, adapted from **trustno1-coder/VIctory-NVIDIA** `29d8dbf7`, GPL-3.0) wired directly into `crates/victory-gpu/src/host.rs` (`CreateSwapChainForHwnd`, `ResizeBuffers`, `present_planes`) and `crates/victory-hle/src/modules/fidelityfx.rs`.
- Captures live depth, motion vectors, jitter, camera near/far/FOV, and HUD-less color directly from the host FidelityFX upscaler dispatch so **2× AMD FSR 3 Frame Generation** runs on **AMD Radeon GPUs (RX 9000 / RDNA4, RDNA3, RDNA2)** on both **Native Series X** and **Series S** profiles (falls back safely to plain DXGI if DLLs are absent).
- Enabled with `VICTORY_FSR_FRAMEGEN=1` and user-supplied AMD FidelityFX SDK 2.x DLLs (`amd_fidelityfx_loader_dx12.dll` + `amd_fidelityfx_framegeneration_dx12.dll`, never shipped in this repository) placed in `VICTORY_FIDELITYFX_DIR` or `fidelityfx\` beside `victory.exe`.

### 6. Specular Reflections Stand-In, AVX2 Shadow Diffing & 16 GB RAM Zero-OOM (`v12`)
- **Indoor Specular Reflections & Eyes/Skin Fix (`crates/victory-gpu/src/ambient.rs`, `draw.rs`):** Ported full `CS_RayMiss` specular reflections stand-in (`VICTORY_AMBIENT_SPECULAR=1`), depthless opening-scene fallback (`VICTORY_AMBIENT_SPECULAR_BOUND=1`, PR #124), `VICTORY_AMBIENT_ONCE=1`, and indirect-dispatch hook (`ExecuteIndirect`) plus blue-violet/NaN scrubbing across all ambient passes — eliminates glowing sky-blue eyes, mouths, and indoor specular artifacts.
- **AVX2 Shadow Buffer Compare (PR #145):** Switched `shadow::put_changed` and `Shadow::refresh` (`crates/victory-gpu/src/shadow.rs`) from scalar `dword_runs` to existing 256-bit AVX2 `word_runs`.
- **Lockless Texture Refresh (PR #59):** Added `VICTORY_REFRESH_LOCKLESS=1` (`crates/victory-gpu/src/texture.rs`) to read non-streaming textures without taking the global mapping lock.
- **Split-Submission Descriptor Slot Return & Moved-View Min-LOD Fix (PR #223):** `queue.rs::submit_split` now releases fresh dynamic descriptor slots immediately after executing, and `tiles.rs::show_from` preserves `ResourceMinLODClamp` (measured from resource mip 0).
- **Console Texture Formats 189–191 (PR #225):** Added layout mappings for console formats `189`, `190`, and `191` in `crates/victory-formats/src/texture.rs`.
- **Sparse Interior-Page Texture Recovery, Full-Queue Remap Rescan & Depth-Only Shadow Prewarm (`v11` / DexNom `921d8d3b`):** Added `any_mapped()` / `mapped_regions()`, full-range remap rescan on overflow, and `early_depth` PSO prewarming.

### 7. Hybrid PC Conversion (`v13`): Persistent PC-Linear Texture Cache, Native 1080p FSR 4.1.2 + 2× FSR 3 FG & Pooled Upload Buffers
- **Persistent PC-Linear Texture Cache (`crates/victory-gpu/src/tex_cache.rs`, `texture.rs`):** Opt-in (`VICTORY_PC_TEX_CACHE=1`, configurable cap `VICTORY_PC_TEX_CACHE_MB=4096`) content-addressed disk cache under `<VICTORY_CACHE_DIR>/pc_textures/`. Pre-detiled PC-linear staging payloads (>= 64 KiB) load directly via `memcpy` on cache hits, skipping CPU Xbox-swizzle detiling completely on reloads, evictions, and subsequent sessions; misses persist asynchronously on a background thread with zero frame stutter.
- **Fixed Lockless Texture Refresh Bug (`crates/victory-gpu/src/texture.rs`):** Fixed `VICTORY_REFRESH_LOCKLESS=1` so unchanged textures return `0` bytes (preventing per-frame re-uploads) and `on_demand` streamed textures skip the double-read/double-hash path.
- **Native 1080p FSR 4.1.2 + 2× FSR 3 Frame Generation (`apps/victory/src/fsr_4k.rs`, `run.rs`):** Added `VICTORY_FSR_1080P=quality|balanced|performance` (`1280x720 → 1920x1080` Quality, `1129x635 → 1920x1080` Balanced, `960x540 → 1920x1080` Performance), cutting shaded pixels by 2.25×, output/post-process/FG pixels by 4× vs 4K, and freeing ~1.5 GB of VRAM for open-world textures.
- **Pooled HostList Upload Buffers (`crates/victory-gpu/src/host.rs`, PR #57):** Added power-of-2 size-class upload/shared buffer pool (`VICTORY_UPLOAD_POOL_MB`, default `512` MiB) with gentle pressure trimming down to `SPARE_MOST_LIMITED`, eliminating thousands of per-frame buffer allocations.

### 8. Parallel PSO Library Loader & RDNA4 Stability
- Parallelized pipeline library loading (`VICTORY_LIBRARY_LOCK=store`, `VICTORY_PIPELINE_LOWEST=0`, `VICTORY_PIPELINE_WAIT_MS=50`), cutting cold-scene pipeline stall times by **32×** (`6,902 ms → 215 ms`).
- Added Win32 SEH guard around driver PSO creation, RDNA4 wave-op / helper-lane fixes, null-CBV protection, and opt-in scoped enhanced UAV barriers (`VICTORY_SMART_BARRIERS=0|1|2`).

### 9. RAGE 9 Engine LOD/Cull Knobs, Async Audio & Controller-less KBM (`v14`)
- **Byte-Verified Engine Quality Knobs (`crates/victory-loader/src/engine.rs`, `patch.rs`):** Ported from **ToLIManl/VIctory-Hydra** (Stage 14, GPL-3.0). Opt-in switches (`VICTORY_LOW_SHADOWS=1024`, `VICTORY_LOW_VOLUMETRIC=1`, `VICTORY_LOD_SCALE=0.25`, `VICTORY_SMALL_CULL=3.5`, `VICTORY_VEHICLE_LOD_BIAS=1.5`) reduce open-world draw calls by **~48%** (`12,400 → 6,415 draws/frame`).
- **Async Opus Audio Worker (`VICTORY_APU_ASYNC=1`):** Ported from **makenomistakesfaster/VIctory-9060xt-v13** (`crates/victory-hle/src/modules/apu.rs`, GPL-3.0) to offload Opus decoding off title threads onto a dedicated per-connection worker thread.
- **Controller-less Keyboard & Mouse (`VICTORY_KBM_GTA=1`, `VICTORY_MOUSE_AUTOLOCK=1`):** Left-clicking inside the foreground game window locks mouse look; `Esc`, `P`, `F2`, or `` ` `` unlocks the cursor immediately for menus.
- **UI-Thread Borderless Fullscreen + Live Toggle (`VICTORY_BORDERLESS=1`):** Applied directly in `CreateWindowExW/A` (`crates/victory-hle/src/modules/lifecycle.rs`) with zero cross-thread `SetWindowPos` deadlocks, plus live **`F11` / `Alt+Enter`** borderless ↔ windowed switching.

---

## Measured Benchmarks

Test rig: **AMD Ryzen 5 7500X3D (6C/12T) · AMD Radeon RX 9060 XT (16 GB VRAM, RDNA4) · 16 GB DDR5 · Windows 11 · 1080p Native**

| Metric | Baseline (`v8` Full RTX) | Bygone Fork (`v9.1` Full RTX) | Improvement |
|---|---:|---:|---|
| **First-Scene PSO Startup Stall** | `6,902 ms` | **`215 ms`** | **32× faster** |
| **Full Real RTX Median FPS** | `13.7 – 14.4 FPS` | **`19.61 FPS`** | **+43%** |
| **Full Real RTX Peak FPS** | `14.4 FPS` | **`24.88 FPS`** | **+73%** |
| **Descriptor Sync Time** | `5.57 ms/frame` | **`1.94 ms/frame`** | **2.9× faster** |
| **Relay Landing Merge (4 threads)** | `19.14 ms/frame` | **`4.22 ms/frame`** | **4.5× faster** |
| **DXGI Device Loss (`0x887A`) / OOM** | Frequent on 16 GB RAM | **`0` / `0`** | **100% stable** |

---

## Building from Source

### Prerequisites
- Windows 11 (x64, AVX2 CPU, DirectX 12 Feature Level 12_1+ GPU)
- [Rust toolchain](https://rustup.rs/) (see `rust-toolchain.toml`)
- Visual Studio 2022 C++ Build Tools (Windows 10/11 SDK)

### Build Release Binary
```powershell
cargo build --release -p victory --locked
```
The compiled executable is output to `target\release\victory.exe`.

### Fetch Official AMD FidelityFX SDK DLLs (Optional, for FSR 4.1.2 + 2× FSR 3 FG)
Run the helper script to download AMD's signed FidelityFX SDK v2.3.0 DX12 DLLs (`amd_fidelityfx_loader_dx12.dll`, `amd_fidelityfx_upscaler_dx12.dll`, `amd_fidelityfx_framegeneration_dx12.dll`) into `fidelityfx\`:
```powershell
.\scripts\get-amd-fidelityfx.ps1 -OutDir .\fidelityfx
```

### Run a Scarlett Binary
```powershell
.\target\release\victory.exe run "C:\path\to\your\title.exe" --console series-x --execute
```

### Recommended `v14` Profile (16 GB RAM / 16 GB VRAM, 720p→1080p FSR + 2× FSR 3 FG + KBM)
> Set `VICTORY_BVH_BUILDER=0` (`VICTORY_BVH_NO_HIT=1`, `VICTORY_AMBIENT=1.0`) for **Performance / Low CPU**, or `VICTORY_BVH_BUILDER=1` (`VICTORY_BVH_NO_HIT=0`, `VICTORY_AMBIENT=0.8`) for **Full Ray Tracing**.

```bat
set VICTORY_FIDELITYFX_DIR=%CD%\fidelityfx
set VICTORY_FSR_1080P=performance
set VICTORY_FSR_FRAMEGEN=1
set VICTORY_FRAMEGEN_HUDLESS=1
set VICTORY_BORDERLESS=1
set VICTORY_FPS_CAP=240

REM RAGE 9 Engine LOD / Cull / Shadow Knobs
set VICTORY_LOW_SHADOWS=1024
set VICTORY_LOW_VOLUMETRIC=1
set VICTORY_LOD_SCALE=0.25
set VICTORY_SMALL_CULL=3.5
set VICTORY_VEHICLE_LOD_BIAS=1.5
set VICTORY_APU_ASYNC=1

REM Lighting & Anti-Artifact
set VICTORY_BVH_BUILDER=0
set VICTORY_BVH_NO_HIT=1
set VICTORY_AMBIENT=1.0
set VICTORY_AMBIENT_ONCE=0
set VICTORY_AMBIENT_AIR=1.5
set VICTORY_AMBIENT_SPECULAR=1
set VICTORY_AMBIENT_SPECULAR_BOUND=1
set VICTORY_RDNA4_FIX=1

REM 16 GB RAM Zero-OOM Memory & Upload Profile
set VICTORY_TEXTURE_POOL=0
set VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536
set VICTORY_CARD_BUFFERS_MB=3072
set VICTORY_TEXTURE_BUDGET_MB=6656
set VICTORY_UPLOAD_POOL_MB=512
set VICTORY_INPLACE=0
set VICTORY_LEVELS_ON_DEMAND=1
set VICTORY_WINDOWS_BAR_MB=1024
set VICTORY_REFRESH_LOCKLESS=1
set VICTORY_SMART_BARRIERS=0

REM All 5 GPU Renderer Ports & Async Submission
set VICTORY_PORT_CONSTANTS=1
set VICTORY_PORT_DESCRIPTORS=1
set VICTORY_PORT_DESCRIPTORS_EVERY=8
set VICTORY_PORT_DESCRIPTORS_CHECK=2
set VICTORY_PORT_CBV=1
set VICTORY_PORT_GUARD=1
set VICTORY_PORT_JOURNAL=1
set VICTORY_WIDE_THREADS=5
set VICTORY_LAND_THREADS=4
set VICTORY_ASYNC_SUBMIT=1
set VICTORY_RELAY=2

REM Keyboard & Mouse (Click window to lock look; Esc/P/F2/` unlocks; F11/Alt+Enter toggles fullscreen)
set VICTORY_KBM_GTA=1
set VICTORY_MOUSE_AUTOLOCK=1
set VICTORY_INPUT_LATCH=1
```

---

---

## Credits & License

- Built on upstream **VIctory** and community renderer/RDNA4 research by **fxceless**, **beloooo**, **Geckomacabre**, **Ahyildiz**, **Indy2l**, **CuteBooty**, **lichenlang89**, **wike1701**, **DexNom**, **trustno1-coder**, **ToLIManl**, **makenomistakesfaster**, **mutlusinan**, **Aggjeau**, and contributors.
- Licensed under **GNU General Public License v3.0 or later** — see [LICENSE](LICENSE).
