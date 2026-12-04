# VIctory-Bygone (`bygone-v19`) — Pure Native 1080p + Hardware DXR 1.1 (AMD RDNA 4 / 16 GB RAM)

**VIctory-Bygone** is a performance- and memory-focused **GPL-3.0** fork of [Marvisak/VIctory](https://github.com/Marvisak/VIctory), built on top of [maren-halv/VIctory-Fast](https://github.com/maren-halv/VIctory-Fast) and community optimizations, tailored specifically for **Pure Native 1080p (`1920x1080`, `1:1` internal render scale)** with **Hardware DirectX Raytracing (DXR Tier 1.1 `RayQuery`)**, **zero FSR / zero Frame Generation**, and **long-session 16 GB system RAM stability** on **AMD RDNA 4** (`Radeon RX 9060 XT / 9070 / 9070 XT`).

> **Legal & Asset Policy**
>
> **This repository contains zero copyrighted game files, executables, DLLs, shaders, textures, audio, keys, or personal paths.** You must supply your own legally obtained dump outside this repository. Licensed under **GNU General Public License v3.0** ([LICENSE](LICENSE)).

---

## What's New in `bygone-v19` (Zero-Leak Long-Session Stability)

### 1. Fixed `+22 MB/s` Retired `memory.rs` Arena VRAM + RAM Commit Leak (`descriptor/host.rs`, `shadow.rs`)
- **Root Cause:** When `memory.rs` retired emptied 16 MiB `by_address` UAV arenas and replaced their `copies[n]` slot with the 4 KiB null UAV, `HostHeap::raw_page_views()` skipped all indices `< run.populated`. As a result, `HostHeap::kept` retained an `ID3D12Resource` COM reference to **every retired 16 MiB `D3D12_HEAP_TYPE_DEFAULT` arena forever** (~6.4 GB leaked across 6 minutes → guaranteed OOM crash after ~4 minutes on 16 GB RAM).
- **Fix:**
  - `RawPageRun` now tracks per-slot `buffers: Vec<usize>` (`ID3D12Resource::as_raw()`) and rewrites any slot whose buffer changed, immediately releasing retired arena COM references from `HostHeap::kept`.
  - `shadow::by_address()` now checks live `WINDOW_CARD_BYTES` instead of a monotonic never-decremented `USED` counter.
  - Added 16 GB RAM (`compact_host_ram()`) split-floor commit thresholds in `residency.rs` and critical-commit `send::SPARE` pressure trimming in `host/send.rs`.
- **Result (360-second / 6-minute open-world stress test):**
  - **398 arenas (~6.4 GB)** rotated and 100% reclaimed cleanly.
  - **`VRAM local`:** `7,476 MB -> 7,412 MB` (**0 MB leaked**, flat line across 6 full minutes).
  - **`RAM private` (Commit):** `18,498 MB -> 18,845 MB` (flat, down from `24.6 GB` OOM crash).
  - **`CPU preparing` / `copying back`:** `22.3 ms` / `0.6 MB` (`VICTORY_PORT_EXPAND=3`, 3.2× faster prep and 25× less copyback).
  - **`0` crashes, `0` `ERROR` lines, `0` `0x8007000E`, `0` dropped draws.**

---

## Highlights from `bygone-v18`

### 1. Pure Native 1080p (`1:1` Render Scale) — Zero FSR, Zero Frame Generation
- **100% FSR-Free & FrameGen-Free Codebase:** Removed `fsr_4k.rs`, `fidelityfx.rs`, `fsr_fg.rs`, FidelityFX DLL hooks, and all `VICTORY_FSR_*` / `VICTORY_FRAMEGEN_*` paths so nothing interferes with native rendering or temporal history.
- **True `1920x1080` Internal Rendering (`VICTORY_OUTPUT=1920x1080`, `VICTORY_RENDER_SCALE=1.0`):**
  - Patches the output size (`+0x224352b`), back-buffer pool check (`+0x247af25`), and the Series X internal render-scale constant (`+0x28f1e78`, `2/3 -> 1.0`).
  - Eliminates the blurry `1280x720` internal downscale, temporal ghosting / double silhouettes behind characters, and washed-out lighting caused by mismatched `2/3` console upscaling.
- **Clean 1080p Display & Swapchain:** `VICTORY_DISPLAY_MODE=1920x1080` reports native 1080p to the title, with `DXGI_MWA_NO_ALT_ENTER` preventing DXGI exclusive-fullscreen freezes on `Alt+Enter`.

### 2. Native Hardware DXR Tier 1.1 Ray Tracing + AMD RDNA 4 Wave32
- **Hardware `RayQuery` Acceleration (`VICTORY_NATIVE_RT=1`, `VICTORY_BVH_BUILDER=0`, `VICTORY_AMBIENT=0`):**
  - Replaces slow software compute BVH traversal (`~10–11 FPS`, `~85 ms` GPU busy) with native D3D12 DXR Tier 1.1 hardware ray tracing (`tier=11`, `ID3D12Device5`), achieving full indoor/outdoor Series X lighting parity (`missing_blas=0`, `normals_oom=0`).
- **AMD RDNA 4 Wave32 Shader Lowering (`VICTORY_RDNA_WAVE32=2`, `VICTORY_SHADER_OPT=127`, `VICTORY_LEGACY_MUL_PLAIN=1`, `VICTORY_LDS_INIT_HOIST=1`):**
  - Tuned DXIL emission for RDNA 4 Wave32 occupancy, plain IEEE mul/fmad, and clean water/compute LDS initialization.
- **GPU Compute Detiler & BCPack Decoder:** Offloads tiled texture detiling and BCPack decompression onto D3D12 compute queues.

### 3. 16 GB RAM Zero-OOM & High-Throughput GPU/CPU Pipeline
- **Eliminated Per-Frame `VICTORY_SEND_OWN` Upload Churn:**
  - `VICTORY_PORT_CONSTANTS=1` + `VICTORY_PORT_EXPAND=2` + `VICTORY_INPLACE_PRIVATE_MB=256` places eligible 64-bit view/private buffers in-place, cutting `VICTORY_SEND_OWN` from **`121.9 MB/frame (23.2 ms, 3.3 allocs/f)`** down to **`~25 MB/frame (2.26 ms, 0.0 allocs/f)`** (10× faster).
  - `VICTORY_SEND_SPARE_MB=160` prevents per-frame `CreateCommittedResource` allocation/eviction storms.
- **Mode-2 Tripwired GPU-Only Copyback (`VICTORY_GPU_ONLY_COPYBACK=2`):** Cuts GPU→CPU readback traffic from `18.4 MB/f` down to `3.3–6.6 MB/f`.
- **Balanced 16 GB RAM / 16 GB VRAM Residency:**
  - `VICTORY_CARD_BUFFERS_MIN_KB=64`, `VICTORY_CARD_BUFFERS_MB=2048`, `VICTORY_TEXTURE_BUDGET_MB=2560`, `VICTORY_LEVELS_ON_DEMAND=1`, `VICTORY_WINDOW_KB=512`, `VICTORY_CARD_AWAKE=0`.
  - Keeps Windows 11 commit flat (`~21.7 GB` total commit, `~11.2 GB` working set, `~10.1 / 15.4 GB` dedicated VRAM) with **zero `0x8007000E` OOM errors**.
- **Parallel Recording & Submission:** `VICTORY_THIN=1`, `VICTORY_JOIN_PARTS=8`, `VICTORY_UPLOAD_AHEAD=1`, `VICTORY_RELAY=2`, `VICTORY_RELAY_COPY=1`, `VICTORY_PORT_RT=1`, `VICTORY_PORT_DESCRIPTORS=1`, `VICTORY_PORT_GUARD=1`, `VICTORY_PORT_JOURNAL=1`.

### 4. In-Game Performance HUD & Live Debug Menu (`F3` / `F4`)
- **`F3`:** Cycles HUD (`Off -> Compact -> Full`: FPS, 1% Low, frametime graph, RAM/VRAM usage).
- **`F4`:** Live arrow-key debug menu (HUD scale/corner, live `VICTORY_AMBIENT` slider, stats reset).

---

## Verified Benchmark Results (Real Open World — Series X Mode)

**Test System:** AMD Ryzen 5 7500X3D (6C/12T) • AMD Radeon RX 9060 XT (16 GB VRAM, RDNA 4, DXR Tier 1.1) • **16 GB System RAM** • Windows 11 x64 (`1920x1080`)

| Metric | Before (Software BVH, `1280x720` upscaled) | After (`bygone-v18`, True Native `1920x1080` + DXR 1.1) |
|---|---|---|
| **3D Render Resolution** | `1280x720` (temporal ghosting) | **True `1920x1080` (`1:1`, zero ghosting)** |
| **Ray Tracing Backend** | Software Compute BVH (`VICTORY_BVH_BUILDER=1`) | **Hardware DXR Tier 1.1 (`VICTORY_NATIVE_RT=1`)** |
| **Heavy Indoor Open World (Jason's House)** | `10.7–11.8 FPS` (`85–93 ms/f`) | **`21.0–21.5 FPS` (`46.5–47.7 ms/f`, `p1 13.8 FPS`)** |
| **GPU Utilization** | `~47%` (CPU starved) | **`84–87%`** (`0.0 ms` CPU wait on GPU) |
| **`VICTORY_SEND_OWN` Upload Overhead** | `121.9 MB/f` (`23.2 ms`, `3.3 allocs/f`) | **`25.5 MB/f` (`2.26 ms`, `0.0 allocs/f`)** |
| **GPU→CPU Readback (`copying back`)** | `18.4 MB/f` (`21.4 ms`) | **`3.3–6.6 MB/f` (`9.6–11.2 ms`)** |
| **16 GB RAM Commit / VRAM** | `~21–24 GB` commit | **`~21.7 GB` flat commit / `10.1 GB` VRAM (`0` `0x8007000E`)** |
| **Pipelines Dropped (Warm Cache)** | `0` | **`0` (`25,782` shaders pre-translated)** |

---

## Building & Running

### 1. Build Release Binary
```powershell
cargo build --release --locked -p victory
```

### 2. Pre-Translate Shaders (One-Time, Recommended)
```powershell
$env:VICTORY_CACHE_DIR = "$env:LOCALAPPDATA\VIctory\cache-bygone-dxr1080"
$env:VICTORY_NATIVE_RT = "1"
$env:VICTORY_RDNA_WAVE32 = "2"
$env:VICTORY_LEGACY_MUL_PLAIN = "1"
$env:VICTORY_SHADER_OPT = "127"
$env:VICTORY_LDS_INIT_HOIST = "1"
.\target\release\victory.exe shaders --jobs 10 "<path-to-your-game-dir>"
```

### 3. Recommended Series X Native 1080p + DXR 1.1 Launch Profile (16 GB RAM)
```bat
set VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-bygone-dxr1080
set VICTORY_OUTPUT=1920x1080
set VICTORY_DISPLAY_MODE=1920x1080
set VICTORY_RENDER_SCALE=1.0
set VICTORY_BORDERLESS=1
set VICTORY_FRAME_INTERVAL_MS=0

set VICTORY_NATIVE_RT=1
set VICTORY_DXR_SLAB_DEFRAG=1
set VICTORY_BVH_BUILDER=0
set VICTORY_AMBIENT=0
set VICTORY_RDNA_WAVE32=2
set VICTORY_LEGACY_MUL_PLAIN=1
set VICTORY_SHADER_OPT=127
set VICTORY_LDS_INIT_HOIST=1

set VICTORY_GPU_DETILE=0
set VICTORY_GPU_BCPACK=0
set VICTORY_GPU_ONLY_COPYBACK=2
set VICTORY_PORT_RT=1
set VICTORY_PORT_CONSTANTS=1
set VICTORY_PORT_EXPAND=3
set VICTORY_INPLACE_PRIVATE_MB=1024
set VICTORY_PORT_DESCRIPTORS=1
set VICTORY_PORT_GUARD=1
set VICTORY_PORT_JOURNAL=1
set VICTORY_SEND_OWN=1
set VICTORY_SEND_SPARE_MB=128
set VICTORY_CARD_BUFFERS_MIN_KB=64
set VICTORY_CARD_BUFFERS_MB=1536
set VICTORY_TEXTURE_BUDGET_MB=2048
set VICTORY_LEVELS_ON_DEMAND=1
set VICTORY_TEXTURE_NO_WAIT=1
set VICTORY_RELAY=2
set VICTORY_WIDE_BACK=1
set VICTORY_CARD_REHASH_RUNS=1
set VICTORY_JOIN_COPIES=1
set VICTORY_INDIRECT_WINDOW=1
set VICTORY_RELAY_COPY=1
set VICTORY_CARD_STEPS=2
set VICTORY_INDIRECT_BATCH=2
set VICTORY_MAP_THREADS=1
set VICTORY_TITLE_PRIORITIES=0
set VICTORY_CARD_AWAKE=0
set VICTORY_SHOW_AFTER=1
set VICTORY_THIN=1
set VICTORY_JOIN_PARTS=8
set VICTORY_UPLOAD_AHEAD=1
set VICTORY_WINDOW_KB=512
set VICTORY_PIPELINE_WAIT_MS=50
set VICTORY_LOG=warn

victory.exe run "<path-to-your-title.exe>" --console series-x --execute
```

---

## Credits & License

Licensed under **GNU General Public License v3.0** ([LICENSE](LICENSE)).

Built upon the work of the VIctory open-source community:
- **[Marvisak/VIctory](https://github.com/Marvisak/VIctory)** — core loader, HLE runtime, D3D12 backend, and shader recompiler.
- **[maren-halv/VIctory-Fast](https://github.com/maren-halv/VIctory-Fast)** — Native DXR 1.1 `RayQuery` backend, RDNA 4 Wave32 lowering, GPU compute detiler & BCPack, Mode-2 tripwired copyback, `VICTORY_PORT_EXPAND`, `resolution.rs`, and F3/F4 live HUD.
- **ReTerryDavis/ReVIctory**, **lobomfz/VIctory-xmem**, **eikkapine/victory-amd**, **fxceless**, and all upstream VIctory contributors.
