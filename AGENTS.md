# AGENTS.md — Engineering Rules for `victory-bygone`

This file defines the architecture, boundaries, and verification workflow for AI coding agents and human contributors working in `Xbygone/victory-bygone`.

---

## 1. Hard Legal, Clean-Room & Security Rules

1. **Zero Binaries in Git:** NEVER commit `.exe`, `.dll`, `.pdb`, `.rpf`, `.gfx`, `.bin`, or compiled artifacts to this repository.
   - The launcher **must remain Zero-EXE** (`Bygone-Launcher.cmd` + `launcher/Bygone-Launcher.ps1`). Do not replace it with a compiled `.exe`.
   - AMD FidelityFX DLLs are fetched on demand by the user via `scripts/get-amd-fidelityfx.ps1`, never committed.
2. **Clean-Room & DMCA Safety:** NEVER include copyrighted game assets, encryption keys, title-specific strings/dumps, or personal local paths (`C:\Users\<name>\...`) in source, scripts, or docs.
3. **GPL-3.0 Attribution:** When porting changes from other VIctory forks (e.g., `lobomfz/VIctory-xmem`, `nebb31/ProjectNeptuneVI`, `ToLIManl/VIctory-Hydra`, `trustno1-coder/VIctory-NVIDIA`, `makenomistakesfaster/VIctory-9060xt-v13`), keep the `victory-bygone` architecture intact, adapt cleanly, and credit the upstream author/PR in commit messages and `README.md`.
4. **Never Modify User Game Files or Saves:** Runtime overrides (like `VICTORY_REPLACE_STREAMS` or `crates/victory-loader/src/engine.rs`) must operate strictly in memory. Never write to the title executable on disk or delete `%LOCALAPPDATA%\VIctory\data\`.

---

## 2. Repository Architecture

- `apps/victory/` — CLI entry point (`run.rs`), FSR 1080p/4K override (`fsr_4k.rs`), and launcher integration.
- `crates/victory-gpu/` — Direct3D 12 host renderer:
  - `ambient.rs` / `draw.rs`: Ambient/Air/Alpha/Specular stand-ins and RDNA4 NaN/violet sanitizer.
  - `fsr_fg.rs`: FidelityFX SDK 2.x DX12 Frame Generation swap chain.
  - `host.rs` / `queue.rs`: Two-pass `victory-relay`, upload buffer pool, async command submission.
  - `shadow.rs` / `texture.rs` / `tex_cache.rs`: 16 GB RAM card-buffer sizing, AVX2 shadow diffing, lockless texture refresh.
  - `descriptor/`: Striped `HostHeap` with batching and monotonic heap IDs.
- `crates/victory-hle/` — Xbox Scarlett HLE modules:
  - `modules/apu.rs`: Async Opus audio decode worker (`VICTORY_APU_ASYNC`).
  - `modules/dstorage.rs`: DirectStorage HLE + `VICTORY_REPLACE_STREAMS` zlib stream hook.
  - `modules/lifecycle.rs`: UI-thread borderless fullscreen (`VICTORY_BORDERLESS`) + live `F11`/`Alt+Enter`.
  - `modules/input.rs`: Controller-less GTA-style KBM (`VICTORY_KBM_GTA`, `VICTORY_MOUSE_AUTOLOCK`).
- `crates/victory-loader/` — PE loader and byte-verified RAGE 9 Stage 14 engine knobs (`engine.rs`, `patch.rs`).
- `crates/victory-shader/` — DXBC/DXIL shader translation layer.
- `launcher/` & `Bygone-Launcher.cmd` — Zero-EXE Windows WPF launcher GUI.
- `scripts/` — Helper utilities (`get-amd-fidelityfx.ps1`, `make-kbm-icons.py`).

---

## 3. Critical Engineering Invariants

1. **Protect User Shader Caches:** Do **NOT** edit `crates/victory-shader/` unless there is a proven shader-compiler bug with explicit justification. Modifying shader translation invalidates users' warm 60,000+ file RDNA4 shader caches and causes severe stutter/regressions.
2. **Avoid Known Stability Regressions:**
   - Keep `VICTORY_LEVELS_ON_DEMAND=0` as the default (enabling it causes solid-black unfilled mip textures in the open world).
   - Keep `VICTORY_PC_TEX_CACHE=0` and `VICTORY_THIN=0` as defaults (enabling them on this base can trigger the 30-second open-world watchdog hang).
   - Keep `VICTORY_CARD_AWAKE=0` as the default on AMD Radeon GPUs to reduce CPU wakeups.
   - Never call `SetWindowLongW` / `SetWindowPos` cross-thread from render/input threads (causes Win32 UI-thread deadlock).
3. **Preserve Fork Identity:** `victory-bygone` is an independent RDNA4 + 16 GB RAM fork. Port targeted, measurable improvements rather than rebasing wholesale onto another fork.

---

## 4. Build & Verification Checklist

Before committing or claiming any change works:

```powershell
# 1. Unit tests
cargo test --locked -p victory-loader engine
cargo test --locked -p victory-hle apu

# 2. Release build
cargo build --release -p victory --locked

# 3. Launcher WPF self-test (must print BYGONE_LAUNCHER_WPF_OK)
powershell -NoProfile -ExecutionPolicy Bypass -STA -File .\launcher\Bygone-Launcher.ps1 -SelfTest

# 4. Clean-room check (ensure zero binaries or personal paths)
git status --short
```

For renderer, loader, or HLE changes, **always** perform a live automated smoke test into the open world (confirming `draws/frame >= 500`, `2x Frame Generation LIVE` when FG DLLs are present, and `0` unhandled exceptions) before reporting success.
