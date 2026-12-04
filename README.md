# VIctory-Bygone (`bygone-v21.1`) — FSR 4.1.2 1080p + Hardware DXR 1.1 + Async Audio (AMD RDNA 4 / 16 GB RAM)

[![CI](https://github.com/Xbygone/victory-bygone/actions/workflows/ci.yml/badge.svg)](https://github.com/Xbygone/victory-bygone/actions/workflows/ci.yml)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/tag/Xbygone/victory-bygone?label=release)](https://github.com/Xbygone/victory-bygone/tags)
[![GitLab Mirror](https://img.shields.io/badge/Mirror-GitLab-fc6d26?logo=gitlab)](https://gitlab.com/Xbygone/victory-bygone)

**VIctory-Bygone** is a clean-room, performance- and memory-focused **GPL-3.0** fork of [Marvisak/VIctory](https://github.com/Marvisak/VIctory), built on top of [maren-halv/VIctory-Fast](https://github.com/maren-halv/VIctory-Fast) and community contributions, tuned for **1080p (`1920x1080`) output** with **AMD FidelityFX Super Resolution 4.1.2 (Super Resolution only — zero Frame Generation)**, **Hardware DirectX Raytracing (DXR Tier 1.1 `RayQuery`)**, **asynchronous multi-threaded audio offload**, **ReBAR VRAM offloading**, and **16 GB system RAM stability** on **AMD RDNA 4** (`Radeon RX 9060 XT / 9070 / 9070 XT`).

> **Legal, Clean-Room & Asset Policy**
>
> **This repository is an independent clean-room interoperability runtime.** It contains **zero** copyrighted title assets, executables, DLLs, shaders, textures, audio, encryption keys, title-specific dumps, or personal paths (enforced in CI via `xtask` `repository_passes_policy`). Users must supply their own legally obtained copy outside this repository. All external SDK binaries (such as official AMD FidelityFX SDK DLLs) stay outside git. Licensed under **GNU General Public License v3.0** ([LICENSE](LICENSE)).

---

## Playability & Feature Matrix (Verified on Series X Mode)

| Milestone / Subsystem | Status | Session & Verification Details |
|---|---|---|
| **Executable Boots & Menus** | Working | Reaches title screen, navigates menus, loads playable 3D world |
| **3D Gameplay & Camera Control** | Working | Full 3D indoor/outdoor rendering, character movement, camera look |
| **Hardware Ray Tracing (DXR 1.1)** | Working | Native D3D12 `RayQuery` (`tier=11`), `missing_blas=0`, `normals_oom=0` |
| **Upscaling (FSR 4.1.2 `1080p`)** | Working | `1280x720 -> 1920x1080` temporal dispatch (`provider="4.1.2"`), **0 FrameGen** |
| **Audio (Opus + Convolution Reverb)** | Working | Async 4-thread Opus decode (`VICTORY_APU_ASYNC=1`) + 2-thread FFT reverb (`VICTORY_DSP_ASYNC=1`) |
| **PC Keyboard & Mouse + Icons** | Working | Click-to-lock mouse look, Win32 union + read-counted tap latch, in-memory `VICTORY_REPLACE_STREAMS` |
| **Long-Session Stability (16 GB RAM)** | Working | 360 s (6 min) continuous run: `0 MB` VRAM leak (`398` rotated arenas reclaimed), `0` errors / `0` OOM |
| **CI & Asset Policy** | Passing | `clippy --all-targets`, `clippy --all-features`, `cargo test --workspace --locked`, `xtask` policy |

---

## What's New in `bygone-v21`

### 1. Asynchronous Audio Offload (`apu.rs`, `dsp.rs`) — Eliminates Crackling / Popping
- **Root Cause:** Opus decoding (`xapu.dll`) and partitioned FFT convolution reverb (`chad.dll`) previously executed synchronously on the title's audio mixer thread, starving the mixer and causing audible crackling/popping under heavy CPU load.
- **Fix:** Ported dedicated high-priority (`THREAD_PRIORITY_HIGHEST`) worker threads with strict per-stream ordering:
  - `VICTORY_APU_ASYNC=1` (`VICTORY_APU_THREADS=4`): offloads Opus decode, sample-rate conversion, and PCM conversion off the mixer thread.
  - `VICTORY_DSP_ASYNC=1` (`VICTORY_DSP_THREADS=2`): offloads FFT overlap-add convolution reverb with reusable zero-allocation scratch buffers.

### 2. ReBAR VRAM Offloading for 16 GB System RAM (`shadow.rs`, `host/send.rs`)
- **Fix:** Lifted the cold-allocation `640 MiB` cap in `create_loose_shadow` to honor `VICTORY_WINDOWS_BAR_MB` (still strictly guarded by `< 80%` dedicated VRAM usage) and enabled `VICTORY_SEND_BAR=1`.
- Moves `~1.5–2.5 GB` of loose GPU shadow windows and staging uploads out of 16 GB System RAM (`SHR`) into empty Dedicated ReBAR VRAM (`BAR`) on 16 GB GPUs.

### 3. PC Keyboard & Mouse + Runtime Stream Replacement (`gameinput.rs`, `dstorage.rs`)
- **Click-to-Lock PC KB/M (`VICTORY_KBM=1`, `VICTORY_MOUSE_AUTOLOCK=1`, `VICTORY_INPUT_LATCH=1`):**
  - Full 26-key PC layout, click-to-lock mouse look (`F2` / `` ` `` toggle, `Esc` / `P` auto-unlock, ADS sensitivity multiplier, vehicle toggle), and 65 ms low-FPS tap latching so quick inputs are never dropped.
- **In-Memory Stream Replacement (`VICTORY_REPLACE_STREAMS`):**
  - Allows overriding zlib streams in memory (e.g., PC button-prompt icon tables) without modifying any files on disk.

### 4. FSR 4.1.2 Super Resolution (`1080p` Output, Zero FrameGen) & Anti-Flicker (`fidelityfx.rs`, `descriptor/host.rs`, `draw.rs`, `shadow.rs`)
- **FSR 4.1.2 Super Resolution:** Renders at `1280x720` (`VICTORY_FFX_SCALE=0.667`) and upscales temporally to `1920x1080` (`VICTORY_UPSCALER=7`, `provider="4.1.2"`), with **zero Frame Generation** paths.
- **Anti-Flicker & RDNA 4 Stability:**
  - `VICTORY_OCCLUSION_FAR`: 128×72 `R32_FLOAT` (`1.0e6`) stand-in for pending CPU occlusion textures (prevents geometry popping/flicker).
  - `VICTORY_PLACED_BY_VIEW` + `VICTORY_SNAPSHOT_UAV_TABLES`: fixes zero-width culling UAVs and record-time descriptor races.
  - `find_root` 4 MiB cell bridge (`VICTORY_ROOT_REACH_KB=1024`): fixes missing panels / dark bodywork on dynamic geometry.
  - AMD `amdxc64.dll` guard: never calls `CreateSampler` inside the CBV/SRV/UAV view heap.
  - `VICTORY_TEXTURE_BUDGET_MB=4096`: cuts texture eviction churn 5× on 16 GB VRAM cards.

### 5. Zero-Leak Long-Session Stability (from `bygone-v19`)
- Fixed the `+22 MB/s` retired `memory.rs` 16 MiB arena COM reference leak in `descriptor/host.rs` (`RawPageRun` per-slot buffer tracking) and live `WINDOW_CARD_BYTES` accounting in `shadow.rs`.
- Verified **0 MB VRAM leak** across 360-second (6-minute) continuous stress tests (`398` rotated arenas / `6.4 GB` reclaimed cleanly).

---

## Verified Benchmark Results (Series X Mode — 1080p Output)

**Test System:** AMD Ryzen 5 7500X3D (6C/12T) • AMD Radeon RX 9060 XT (16 GB VRAM, RDNA 4, ReBAR, DXR Tier 1.1) • **16 GB System RAM** • Windows 11 x64 (`1920x1080`)  
**Session Protocol:** Boot to playable 3D starting indoor scene with warm `25,782`-shader RDNA 4 cache (`VICTORY_NATIVE_RT=1`), continuous `120 s` and `360 s` runs measured via built-in `victory-gpu` telemetry logs (no Frame Generation).

| Metric | Baseline (Software BVH) | `bygone-v21.1` (FSR 4.1.2 `1080p` + DXR 1.1 + Async Audio + BAR) |
|---|---|---|
| **Output / Upscaler** | `1280x720` console upscale | **`1920x1080` via FSR 4.1.2 (`1280x720 -> 1920x1080`, 0 FrameGen)** |
| **Ray Tracing Backend** | Software Compute BVH | **Hardware DXR Tier 1.1 (`VICTORY_NATIVE_RT=1`)** |
| **Playable Indoor 3D Scene** | `10.7–11.8 FPS` (`85–93 ms/f`) | **`23.0+ FPS` (`~43.5 ms/f`, `85%` GPU busy)** |
| **Audio Pipeline** | Synchronous on mixer thread (crackling) | **Async 4T Opus + 2T FFT Reverb (`0` mixer stalls)** |
| **VRAM / Working Set RAM** | `6.3 GB` VRAM / `+22 MB/s` leak | **`8.35+ GB / 15.4 GB` VRAM (`bar 1,894 MB`), `11.2 GB` working set, `0 MB` leaked** |
| **Texture Eviction Churn** | `3,375 MB` evicted | **`145 MB` (`VICTORY_TEXTURE_BUDGET_MB=6144`)** |

---

## Building & Running

### 1. Build Release Binary
```powershell
cargo build --release --locked -p victory
```

### 2. Optional: AMD FidelityFX SDK 2.4.0 Super Resolution DLLs
Place official `amd_fidelityfx_loader_dx12.dll` and `amd_fidelityfx_upscaler_dx12.dll` (from AMD GPUOpen FidelityFX SDK 2.4.0) in a `fidelityfx\` folder next to `victory.exe` (outside git) and point `VICTORY_FIDELITYFX` to it.

### 3. Recommended Series X `1080p` Launch Profile (16 GB RAM / 16 GB VRAM)
```bat
set VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-bygone-dxr1080
set VICTORY_OUTPUT=1920x1080
set VICTORY_DISPLAY_MODE=1920x1080
set VICTORY_UPSCALER=7
set VICTORY_FFX_SCALE=0.667
set VICTORY_FIDELITYFX=%~dp0fidelityfx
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

set VICTORY_APU_ASYNC=1
set VICTORY_DSP_ASYNC=1
set VICTORY_WINDOWS_BAR_MB=3584
set VICTORY_INPLACE_PRIVATE_MB=0
set VICTORY_SEND_SPARE_MB=64
set VICTORY_TEXTURE_BUDGET_MB=6144
set VICTORY_CARD_BUFFERS_MIN_KB=16
set VICTORY_CARD_BUFFERS_MB=4096
set VICTORY_THIN=1
set VICTORY_THIN_ORDER=0
set VICTORY_KBM=1
set VICTORY_MOUSE_AUTOLOCK=1
set VICTORY_INPUT_LATCH=1
set VICTORY_LOG=warn

victory.exe run "<path-to-your-title.exe>" --console series-x --execute
```

---

## Credits & License

Licensed under **GNU General Public License v3.0** ([LICENSE](LICENSE)).

Built upon the open-source VIctory community:
- **[Marvisak/VIctory](https://github.com/Marvisak/VIctory)** — core loader, HLE runtime, D3D12 backend, and shader recompiler.
- **[maren-halv/VIctory-Fast](https://github.com/maren-halv/VIctory-Fast)** — Native DXR 1.1 `RayQuery` backend, RDNA 4 Wave32 lowering, GPU compute detiler & BCPack, Mode-2 copyback, `VICTORY_PORT_EXPAND`, and F3/F4 live HUD.
- **ReVIctory contributors** — async Opus/DSP audio offload (`PR #37`), `find_root` cell bridge (`PR #41`), and AMD `amdxc64.dll` sampler guard (`PR #24`).
