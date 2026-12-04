# AGENTS.md — Engineering & Clean-Room Rules for `victory-bygone`

This file defines the legal boundaries, architecture, invariants, and CI verification workflow for AI coding agents and human contributors working in `Xbygone/victory-bygone`.

---

## 1. Hard Legal, Clean-Room & Security Rules

1. **Zero Copyrighted Assets or Binaries in Git:**
   - NEVER commit `.exe`, `.dll`, `.pdb`, `.rpf`, `.gfx`, `.bin` (other than the policy-exempt `bcpack-tables.bin`), shaders, textures, audio, encryption keys, or compiled artifacts.
   - Official third-party SDK DLLs (e.g., AMD FidelityFX SDK) must live outside the git repository.
2. **Strict DMCA / Clean-Room Terminology:**
   - NEVER reference commercial title names, publisher/studio names, character/location names, release-group tags, or personal local filesystem paths (`C:\Users\<name>\...`) in code, comments, commit messages, scripts, or documentation.
   - Use neutral technical terminology (`the target title`, `retail executable`, `indoor scene`, `open-world scene`).
3. **GPL-3.0 Attribution & Security Auditing:**
   - Always audit every line of any external PR/diff before porting. Never execute untrusted binaries, DLLs, or scripts from third-party forks or PRs.
   - Credit upstream open-source authors/PRs under GPL-3.0 in commit messages and `README.md`.
4. **Never Modify User Title Files or Saves:**
   - Runtime hooks (`VICTORY_REPLACE_STREAMS`, memory patches) operate strictly in memory. Never mutate files on disk or delete `%LOCALAPPDATA%\VIctory\data\` or pre-warmed shader caches.

---

## 2. Repository Architecture

- `apps/victory/` — CLI entry point (`run.rs`, `main.rs`, `warm.rs`, `translate.rs`), FidelityFX integration wiring, and console configuration.
- `crates/victory-gpu/` — Direct3D 12 host renderer:
  - `dxr.rs`: Native Hardware DXR Tier 1.1 (`RayQuery`) acceleration structure & slab defragmentation.
  - `descriptor/host.rs`: Striped `HostHeap`, `RawPageRun` zero-leak retired-arena tracking, `VICTORY_OCCLUSION_FAR`, `VICTORY_PLACED_BY_VIEW`, AMD `amdxc64.dll` sampler guard.
  - `draw.rs` / `list/thin.rs`: Parallel recording (`VICTORY_THIN`), `VICTORY_SNAPSHOT_UAV_TABLES`, `find_root` SRV resolution.
  - `shadow.rs` / `host/send.rs` / `residency.rs`: ReBAR VRAM offloading (`VICTORY_WINDOWS_BAR_MB`, `VICTORY_SEND_BAR`), 16 GB RAM commit pressure management.
  - `resolution.rs` / `dxgi.rs`: `1920x1080` display & swapchain configuration.
- `crates/victory-hle/` — Console HLE runtime modules:
  - `modules/apu.rs`: Multi-threaded async Opus/PCM decoder (`VICTORY_APU_ASYNC`, `VICTORY_APU_THREADS`).
  - `modules/dsp.rs`: Multi-threaded async FFT overlap-add convolution reverb (`VICTORY_DSP_ASYNC`, `VICTORY_DSP_THREADS`).
  - `modules/fidelityfx.rs`: AMD FidelityFX SDK 2.4.0 Super Resolution (`4.1.2`, Super Resolution only — zero Frame Generation).
  - `modules/gameinput.rs`: Native `GameInput.dll` + Win32 fallback + PC KB/M click-to-lock (`VICTORY_KBM`, `VICTORY_MOUSE_AUTOLOCK`, `VICTORY_INPUT_LATCH`).
  - `modules/dstorage.rs`: DirectStorage HLE + in-memory `VICTORY_REPLACE_STREAMS` hook.
- `crates/victory-shader/` — DXBC/DXIL shader recompiler & RDNA 4 Wave32 lowering.
- `crates/victory-loader/` — PE image loader and memory mapping.
- `xtask/` — Static asset-policy enforcement (`xtask/src/policy.rs`, checked in CI).

---

## 3. Critical Engineering Invariants

1. **Protect Warm Shader Caches:** Do **NOT** alter emitted DXIL in `crates/victory-shader/` unless fixing a proven shader-compiler bug. Style-only lint fixes must preserve identical emitted bitcode.
2. **Zero Frame Generation:** Keep the codebase free of Frame Generation DLL hooks or synthetic frame pacing; only Super Resolution (`fidelityfx.rs`) is supported.
3. **Keep `VICTORY_THIN_ORDER=0` with FSR 4.1.2:** `fidelityfx.rs` calls `for_external(list)`, which stalls ~23 ms/f if `VICTORY_THIN_ORDER=1` holds the list behind earlier lists.
4. **Never Break 16 GB RAM Stability:** Preserve `RawPageRun` retired-arena COM ref release in `descriptor/host.rs` and the `< 80%` VRAM ceiling on BAR allocations in `shadow.rs`.

---

## 4. Mandatory CI Verification Checklist

Before committing or pushing to `main`, ALL THREE GitHub Actions CI gates MUST pass locally:

```powershell
# 1. Clippy (default features, all targets, deny warnings)
cargo clippy --workspace --all-targets --locked -- -D warnings

# 2. Clippy (diagnostics / all features, all targets, deny warnings)
cargo clippy --workspace --all-targets --all-features --locked -- -D warnings

# 3. Full workspace unit tests (including xtask repository_passes_policy)
cargo test --workspace --locked

# 4. Release binary build
cargo build --release --locked --bin victory
```
