//! Stage 1 Hybrid PC Conversion: Persistent Content-Addressed PC-Linear Texture Cache.
//!
//! Xbox Series X|S textures arrive in console-tiled (`SW_64KB_*`) layouts and are
//! normally detiled on the CPU every time they stream in, get evicted under VRAM
//! pressure, or reload in a new session.
//!
//! When `VICTORY_PC_TEX_CACHE=1`, detiled PC-linear staging payloads (>= 64 KiB)
//! are cached locally under `<VICTORY_CACHE_DIR>/pc_textures/` with a strict disk
//! budget (`VICTORY_PC_TEX_CACHE_MB`, default `4096` MiB = 4 GiB max).
//!
//! - **Cache hit:** Copies pre-detiled PC-linear bytes directly into the D3D12
//!   staging buffer (`memcpy`), completely skipping CPU swizzle math.
//! - **Cache miss:** Detiles once on CPU and queues a non-blocking background
//!   write so future reloads/sessions hit immediately with zero frame stutter.
//! - **Clean-room / DMCA-safe:** Stores only local runtime cache files on the
//!   user's machine; never ships any game assets.

use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::mpsc::{self, SyncSender};
use std::sync::OnceLock;

/// Minimum staging payload size worth caching on disk (64 KiB).
const MIN_BYTES: usize = 64 << 10;
/// Maximum single texture cached on disk (32 MiB).
const MAX_SINGLE_BYTES: usize = 32 << 20;
/// Bounded async write queue so background I/O never accumulates RAM.
const QUEUE_CAP: usize = 32;

struct Cache {
    dir: PathBuf,
    budget: u64,
    used: AtomicU64,
    hits: AtomicU64,
    misses: AtomicU64,
    saved_bytes: AtomicU64,
    tx: SyncSender<(PathBuf, Vec<u8>)>,
}

static CACHE: OnceLock<Option<Cache>> = OnceLock::new();

pub(crate) fn on() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| std::env::var("VICTORY_PC_TEX_CACHE").is_ok_and(|v| v.trim() == "1"))
}

fn budget_bytes() -> u64 {
    let mb: u64 = std::env::var("VICTORY_PC_TEX_CACHE_MB")
        .ok()
        .and_then(|v| v.trim().parse().ok())
        .unwrap_or(4096);
    mb.clamp(256, 32768) << 20
}

fn cache_dir() -> Option<PathBuf> {
    if let Some(dir) = std::env::var_os("VICTORY_CACHE_DIR").filter(|v| !v.is_empty()) {
        return Some(PathBuf::from(dir).join("pc_textures"));
    }
    let local = std::env::var_os("LOCALAPPDATA").filter(|v| !v.is_empty())?;
    Some(PathBuf::from(local).join("VIctory").join("pc_textures"))
}

fn scan_used(dir: &Path) -> u64 {
    let Ok(entries) = fs::read_dir(dir) else {
        return 0;
    };
    entries
        .flatten()
        .filter_map(|e| e.metadata().ok())
        .filter(|m| m.is_file())
        .map(|m| m.len())
        .sum()
}

fn get() -> Option<&'static Cache> {
    if !on() {
        return None;
    }
    CACHE
        .get_or_init(|| {
            let dir = cache_dir()?;
            fs::create_dir_all(&dir).ok()?;
            let budget = budget_bytes();
            let used = scan_used(&dir);
            let (tx, rx) = mpsc::sync_channel::<(PathBuf, Vec<u8>)>(QUEUE_CAP);
            std::thread::Builder::new()
                .name("victory-pc-tex-cache".to_owned())
                .spawn(move || {
                    while let Ok((path, data)) = rx.recv() {
                        if path.exists() {
                            continue;
                        }
                        let tmp = path.with_extension("tmp");
                        if fs::write(&tmp, &data).is_ok() {
                            let _ = fs::rename(&tmp, &path);
                        } else {
                            let _ = fs::remove_file(&tmp);
                        }
                    }
                })
                .ok()?;
            tracing::info!(
                dir = %dir.display(),
                used_mb = used >> 20,
                budget_mb = budget >> 20,
                "PC-linear texture cache active"
            );
            Some(Cache {
                dir,
                budget,
                used: AtomicU64::new(used),
                hits: AtomicU64::new(0),
                misses: AtomicU64::new(0),
                saved_bytes: AtomicU64::new(0),
                tx,
            })
        })
        .as_ref()
}

/// Computes a 128-bit content key for a detiled PC-linear texture payload.
pub(crate) fn key(
    guest_digest: [u64; 2],
    format: u32,
    width: u32,
    height: u32,
    depth: u32,
    mips: u32,
    swizzle: u32,
    first: u32,
    held: u32,
    linear_len: usize,
) -> [u64; 2] {
    let mut a = guest_digest[0] ^ ((format as u64) << 32) ^ (width as u64);
    let mut b = guest_digest[1] ^ ((height as u64) << 32) ^ (depth as u64);
    a = a.wrapping_mul(0x9e37_79b9_7f4a_7c15) ^ ((mips as u64) << 32 | swizzle as u64);
    b = b.wrapping_mul(0xbf58_476d_1ce4_e5b9) ^ ((first as u64) << 32 | held as u64);
    a ^= (linear_len as u64).rotate_left(17);
    b ^= a.rotate_right(29);
    [a, b]
}

fn entry_path(dir: &Path, key: [u64; 2]) -> PathBuf {
    dir.join(format!("{:016x}{:016x}.pctex", key[0], key[1]))
}

/// Attempts to load pre-detiled PC-linear bytes directly into `dst`.
/// Returns `true` on cache hit (skipping CPU detiling completely).
pub(crate) fn try_load(key: [u64; 2], dst: &mut [u8]) -> bool {
    if dst.len() < MIN_BYTES || dst.len() > MAX_SINGLE_BYTES {
        return false;
    }
    let Some(c) = get() else {
        return false;
    };
    let path = entry_path(&c.dir, key);
    let Ok(bytes) = fs::read(&path) else {
        c.misses.fetch_add(1, Relaxed);
        return false;
    };
    if bytes.len() != dst.len() {
        let _ = fs::remove_file(&path);
        c.misses.fetch_add(1, Relaxed);
        return false;
    }
    dst.copy_from_slice(&bytes);
    c.hits.fetch_add(1, Relaxed);
    c.saved_bytes.fetch_add(dst.len() as u64, Relaxed);
    true
}

/// Queues a freshly detiled PC-linear texture payload for async disk persistence
/// if within the configured disk budget.
pub(crate) fn store_async(key: [u64; 2], src: &[u8]) {
    if src.len() < MIN_BYTES || src.len() > MAX_SINGLE_BYTES {
        return;
    }
    let Some(c) = get() else {
        return;
    };
    let len = src.len() as u64;
    let prev = c.used.fetch_add(len, Relaxed);
    if prev.saturating_add(len) > c.budget {
        c.used.fetch_sub(len, Relaxed);
        return;
    }
    let path = entry_path(&c.dir, key);
    if c.tx.try_send((path, src.to_vec())).is_err() {
        c.used.fetch_sub(len, Relaxed);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn key_distinguishes_layout_and_held_mask() {
        let k1 = key([1, 2], 77, 1024, 1024, 1, 10, 9, 0, u32::MAX, 1048576);
        let k2 = key([1, 2], 77, 1024, 1024, 1, 10, 9, 0, 0x3f, 1048576);
        let k3 = key([1, 3], 77, 1024, 1024, 1, 10, 9, 0, u32::MAX, 1048576);
        assert_ne!(k1, k2);
        assert_ne!(k1, k3);
    }

    #[test]
    fn round_trip_entry_path_and_scan() {
        let dir = std::env::temp_dir().join("victory_pc_tex_cache_unit_test");
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        let k = key([0xdead, 0xbeef], 98, 512, 512, 1, 9, 9, 0, u32::MAX, 131072);
        let p = entry_path(&dir, k);
        let payload = vec![0x5Au8; 131072];
        fs::write(&p, &payload).unwrap();
        assert_eq!(scan_used(&dir), 131072);
        assert_eq!(fs::read(&p).unwrap(), payload);
        let _ = fs::remove_dir_all(&dir);
    }
}
