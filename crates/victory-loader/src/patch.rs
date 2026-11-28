//! Shared byte-verified, transactional code-patching core for title images.
//! Ported from ToLIManl/VIctory-Hydra (GPL-3.0).

/// Outcome of a byte-verified patch attempt.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Patched {
    Done,
    Differs,
    Failed(&'static str),
}

/// One place in the title's image to compare and optionally patch: its image
/// offset (RVA), a human label, and the full bytes expected there before
/// patching. Any replacement must be at most `bytes.len()` long.
pub struct Site {
    pub at: usize,
    pub what: &'static str,
    pub bytes: &'static [u8],
}

/// One concrete replacement bound to a verified [`Site`].
pub struct Change {
    pub site: &'static Site,
    pub code: Vec<u8>,
}

/// Compares `site`'s bytes in the image of `size` bytes at `base`.
///
/// # Safety
/// The image of `size` bytes at `base` is mapped and readable.
pub unsafe fn matches(base: usize, size: usize, site: &Site) -> Patched {
    if site.at.checked_add(site.bytes.len()).is_none_or(|end| end > size) {
        return Patched::Failed("outside the image");
    }
    // SAFETY: inside the mapped image (checked above).
    let there = unsafe { std::slice::from_raw_parts((base + site.at) as *const u8, site.bytes.len()) };
    if there == site.bytes { Patched::Done } else { Patched::Differs }
}

/// Writes `code` over an already-verified `site`.
///
/// # Safety
/// `site` has already passed [`matches`] and `code.len() <= site.bytes.len()`,
/// and no thread is executing title code yet.
#[cfg(windows)]
unsafe fn write_checked(base: usize, site: &Site, code: &[u8]) -> Patched {
    use windows_sys::Win32::System::Diagnostics::Debug::FlushInstructionCache;
    use windows_sys::Win32::System::Memory::{PAGE_EXECUTE_READWRITE, VirtualProtect};
    use windows_sys::Win32::System::Threading::GetCurrentProcess;

    let at = base + site.at;
    let mut old = 0;
    // SAFETY: inside the mapped image (verified); made writable only for the
    // copy and restored immediately, followed by icache flush.
    unsafe {
        if VirtualProtect(at as *const _, code.len(), PAGE_EXECUTE_READWRITE, &mut old) == 0 {
            return Patched::Failed("Windows would not make it writable");
        }
        std::ptr::copy_nonoverlapping(code.as_ptr(), at as *mut u8, code.len());
        VirtualProtect(at as *const _, code.len(), old, &mut old);
        FlushInstructionCache(GetCurrentProcess(), at as *const _, code.len());
    }
    Patched::Done
}

/// Applies a group of dependent [`Change`]s transactionally: every site's
/// length and original bytes are verified before *any* site is written.
///
/// # Safety
/// The image of `size` bytes at `base` stays mapped and no thread runs its
/// code yet.
#[cfg(windows)]
pub unsafe fn apply_set(base: usize, size: usize, changes: &[Change]) -> Patched {
    for change in changes {
        if change.code.len() > change.site.bytes.len() {
            return Patched::Failed("replacement longer than the bytes compared");
        }
        // SAFETY: the caller's promise.
        let found = unsafe { matches(base, size, change.site) };
        if found != Patched::Done {
            return found;
        }
    }
    for change in changes {
        // SAFETY: every site in `changes` passed `matches` above.
        let done = unsafe { write_checked(base, change.site, &change.code) };
        if done != Patched::Done {
            return done;
        }
    }
    Patched::Done
}
