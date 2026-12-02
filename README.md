# VIctory — Bygone Fork (`bygone-v16`)

An open-source **Xbox Series X|S (Scarlett) GDK & Direct3D 12 compatibility and shader translation layer** for Windows, built on [VIctory](https://github.com/fxceless/victory-fork) and engineered for **AMD RDNA4 GPUs (RX 9000 series)**, **16 GB RAM / 16 GB VRAM systems**, low-latency multi-threaded command submission, and an interactive **Zero-EXE Windows Launcher**.

> **Legal & Clean-Room Notice:** This repository contains **only** clean-room compatibility, HLE, D3D12 translation, shader-compiler, and launcher source code. It ships **zero `.exe` binaries, zero `.dll` files, zero copyrighted game assets, zero keys, and zero dumps**. Everything compiles locally from readable source.

---

## Quick Start (Beginner-Friendly — 3 Steps, No Coding Needed)

You do **not** need to write `.bat` files or edit environment variables by hand.

1. **Install Prerequisites (one-time):**
   - Windows 11 (x64, AVX2 CPU, DirectX 12 GPU)
   - [Rust toolchain](https://rustup.rs/) + Visual Studio 2022 C++ Build Tools (Desktop development with C++)
   - *(Optional, for PC keyboard/mouse prompt icons)* [Python 3](https://www.python.org/)
2. **Open the Zero-EXE Launcher:**
   - Double-click **`Bygone-Launcher.cmd`** in the repository root.
   - *(Why `.cmd` + PowerShell WPF instead of an `.exe`? Because every line is plain, inspectable text — no unsigned executables in the repository and no antivirus false positives.)*
3. **One-Click Setup & Play:**
   - In the **Play & Setup** tab, click **`Build victory.exe`** (compiles from source) and **`Get FidelityFX DLLs`** (fetches AMD's official signed FidelityFX SDK 2.3.0 DX12 DLLs).
   - *(Optional)* Click **`Generate KBM Icons`** to build PC keyboard/mouse prompt icons aligned with GTA-style PC controls.
   - Click **`Browse...`** to select your legally obtained Scarlett title executable, choose a preset (**`Performance (RT Off)`**, **`Balanced (FSR Quality)`**, or **`Full RTX (BVH On)`**), and click **`LAUNCH GAME`**.

All settings are saved automatically to `%LOCALAPPDATA%\VIctory\bygone-launcher.json` and can be fine-tuned across 5 tabs (**Play & Setup**, **Graphics & FSR**, **RAGE 9 Engine**, **Memory, CPU & Ports**, **Keyboard & Mouse**).

---

## What's New in `bygone-v16`

### 1. Zero-EXE Bygone Launcher (`Bygone-Launcher.cmd` + `launcher/Bygone-Launcher.ps1`)
- Native dark-themed Windows WPF GUI with **zero compiled binaries** in the repo.
- **3 One-Click Presets:** `Performance (RT Off)`, `Balanced (FSR Quality)`, and `Full RTX (BVH On)`.
- **Full Fine-Tuning:** Exposes every `VICTORY_*` knob (FSR 1080p mode, 2× FSR 3 Frame Generation, HUD-less FG, Borderless, FPS Cap, BVH/RT, Ambient/Air/Alpha/Specular, all 5 RAGE 9 LOD/Cull knobs, Memory budgets, `LEVELS_ON_DEMAND`, `CARD_AWAKE`, CPU thread counts, all 5 GPU renderer ports, Async Opus audio, KBM mouse autolock, and PC icon stream replacement).
- **1-Click Tools:** Build `victory.exe`, Download AMD FidelityFX DLLs, Generate PC KBM Icons, Backup Saves, Open Cache Folder.

### 2. Indoor Dust / Particle Alpha Volume Control (`VICTORY_AMBIENT_ALPHA`)
- Ported from **lobomfz/VIctory-xmem** (PR #186, GPL-3.0) into `crates/victory-gpu/src/ambient.rs` and `draw.rs`.
- Bounds indoor atmospheric dust/particle light volumes via `VICTORY_AMBIENT_ALPHA` (default `1.0`), eliminating blown-out or noisy indoor particle haze when running with or without hardware BVH.

### 3. Runtime Zlib Stream Replacement & PC Keyboard/Mouse Icons (`VICTORY_REPLACE_STREAMS`)
- Ported from **nebb31/ProjectNeptuneVI** (GPL-3.0) into `crates/victory-hle/src/modules/dstorage.rs`.
- Allows clean, non-destructive runtime replacement of compressed DirectStorage streams (`VICTORY_REPLACE_STREAMS=archive.rpf:offset:path\to\file`) without ever modifying game files on disk.
- Includes `scripts/make-kbm-icons.py` to generate `input_icons_kbm.gfx` aligned with Bygone's PC control mapping (`Y=F`, `LB=Tab`, `RB=Q`, `RT=LMB`, `LT=RMB`, `B=R`, `X=Space`, `L3=Ctrl`, `R3=C`).

### 4. Texture & AMD Radeon Stability Fixes
- **`VICTORY_LEVELS_ON_DEMAND=0` by default:** Prevents unfilled mip levels from sampling as solid black textures in the open world while staying OOM-free on 16 GB RAM (`VICTORY_CARD_BUFFERS_MB=3072`, `VICTORY_TEXTURE_POOL=0`).
- **`VICTORY_CARD_AWAKE=0` by default:** Reduces unnecessary CPU wakeups on AMD Radeon GPUs (community finding from `VIctory-Hydra` Issue #8).
- **Warm Shader Cache Preserved:** `crates/victory-shader` is kept binary-compatible with existing `bygone-v14` RDNA4 shader caches (`%LOCALAPPDATA%\VIctory\cache-bygone-rdna4\shaders`).

---

## Core Architecture & Previous Milestones (`v9` – `v14`)

- **Zero-Contention `HostHeap` & Two-Pass Relay (`v9`):** Eliminated 7.7 ms cross-thread `HostHeap` lock convoys (descriptor sync `5.57 ms → 1.94 ms/frame`) and split `victory-relay` landing into critical-path wakeups + background recycling (`19.14 ms → 4.22 ms/frame`).
- **AMD RDNA4 Screen-Probe Sanitizer & 16 GB RAM Zero-OOM (`v10`):** Filters NaN/Inf and electric blue-violet `CS_ScreenProbes_TemporalResolve` artifacts (PR #29 by **Ahyildiz**), adds 6-core helper thread priority (PR #22), BC7 rotation fix (PR #23), raw buffer clamping (PR #24), and dynamic descriptor heap identity (PR #28).
- **AMD FSR 3 2× Frame Generation (`v11`):** FidelityFX SDK 2.x DX12 frame interpolation swap chain (`crates/victory-gpu/src/fsr_fg.rs`, adapted from **trustno1-coder/VIctory-NVIDIA**, GPL-3.0) working on AMD Radeon RX 9000 / RDNA4, RDNA3, and RDNA2.
- **Specular Stand-In & AVX2 Shadow Diffing (`v12`):** `CS_RayMiss` specular reflections stand-in (`VICTORY_AMBIENT_SPECULAR=1`, `VICTORY_AMBIENT_SPECULAR_BOUND=1`), AVX2 256-bit shadow buffer compare (PR #145), lockless texture refresh (PR #59), split-submission descriptor return (PR #223), and console texture formats 189–191 (PR #225).
- **Native 1080p FSR 4.1.2 & Pooled Upload Buffers (`v13`):** `VICTORY_FSR_1080P=quality|balanced|performance` (`apps/victory/src/fsr_4k.rs`), pooled HostList upload buffers (`VICTORY_UPLOAD_POOL_MB=512`, PR #57), and opt-in persistent PC-linear texture cache (`VICTORY_PC_TEX_CACHE=0` by default).
- **RAGE 9 Engine LOD/Cull Knobs, Async Opus Audio & Controller-less KBM (`v14`):** Byte-verified Stage 14 engine knobs (`crates/victory-loader/src/engine.rs`, ported from **ToLIManl/VIctory-Hydra**, cutting open-world draw calls by ~48% from `12,400 → 6,415`), dedicated async Opus worker (`VICTORY_APU_ASYNC=1`, ported from **makenomistakesfaster/VIctory-9060xt-v13**), controller-less KBM (`VICTORY_KBM_GTA=1`, `VICTORY_MOUSE_AUTOLOCK=1`), and deadlock-free UI-thread borderless fullscreen with live **`F11` / `Alt+Enter`** toggle.

---

## Building Manually from Command Line

```powershell
# 1. Build release executable -> target\release\victory.exe
cargo build --release -p victory --locked

# 2. (Optional) Download official AMD FidelityFX SDK 2.3.0 DX12 DLLs
.\scripts\get-amd-fidelityfx.ps1 -OutDir .\fidelityfx

# 3. Run unit tests
cargo test --locked -p victory-loader engine
cargo test --locked -p victory-hle apu

# 4. Verify launcher UI syntax (headless self-test)
powershell -NoProfile -ExecutionPolicy Bypass -STA -File .\launcher\Bygone-Launcher.ps1 -SelfTest
```

### Keyboard & Mouse Controls (`VICTORY_KBM_GTA=1`)
- **Click inside game window:** Lock mouse for camera look.
- **`Esc`, `P`, `F2`, or `` ` ``:** Unlock mouse immediately for menus.
- **`F11` or `Alt+Enter`:** Toggle borderless fullscreen ↔ windowed live.
- **Core bindings:** `WASD` Move · `Shift` Sprint · `Space` Jump/Vault (`X`) · `F` Enter/Exit Vehicle (`Y`) · `R` Reload/Melee (`B`) · `Tab` Weapon Wheel (`LB`) · `Q` Cover (`RB`) · `LMB` Fire (`RT`) · `RMB` Aim (`LT`) · `Ctrl` Stealth (`L3`) · `C` Look Behind (`R3`).

---

## Credits & License

- Built on upstream **VIctory** and community GPL-3.0 research by **fxceless**, **beloooo**, **Geckomacabre**, **Ahyildiz**, **Indy2l**, **CuteBooty**, **lichenlang89**, **wike1701**, **DexNom**, **trustno1-coder**, **ToLIManl**, **makenomistakesfaster**, **lobomfz**, **nebb31**, **mutlusinan**, **Aggjeau**, and contributors.
- Licensed under **GNU General Public License v3.0 or later** — see [LICENSE](LICENSE).
