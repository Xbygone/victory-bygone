//! The title's busy waits for a value in memory, as real waits.
//!
//! Where it must not be late, the title waits for what the card writes at the
//! end of its pipe with `monitorx` and `mwaitx`: the console's processor rests
//! until the line is written. A PC's processor may not have those instructions,
//! and in their place stood a `pause` (`victory_loader`, `console_insn`): a
//! title thread polling such a value burns CPU time on a 6-core host.
//!
//! What writes such values wakes who waits at their address
//! ([`crate::queue::Written::write`], [`crate::fence::set`]), as it must for the
//! title's own `WaitOnAddress`. So the thread can wait there.

/// Maximum OS wait per pass in milliseconds: a value written elsewhere wakes
/// on the next pass.
const MOST_MS: u32 = 1;

/// Spins briefly before sleeping in `WaitOnAddress` (~5 us syscall cost).
const LOOKS: u32 = 100;

/// The title's thread has found that the eight bytes at `address` are not yet
/// what it waits for (`VICTORY_VALUE_WAITS=1`). It looks again when this returns.
pub extern "system" fn value_wait(address: usize) {
    use windows_sys::Win32::System::Threading::WaitOnAddress;
    if !crate::toggled!("VICTORY_VALUE_WAITS") {
        std::hint::spin_loop();
        return;
    }
    // SAFETY: the title reads them ahead of the call and behind it.
    let look = || unsafe { (address as *const u64).read_volatile() };
    let seen = look();
    for _ in 0..LOOKS {
        std::hint::spin_loop();
        if look() != seen {
            return;
        }
    }
    // SAFETY: eight readable bytes, and eight of ours to compare them with.
    let _ = unsafe { WaitOnAddress(address as *const _, (&raw const seen).cast(), 8, MOST_MS) };
}

#[cfg(test)]
mod tests {
    use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};

    /// A wait ends with the write that wakes it, and by itself when nobody does.
    #[test]
    fn a_wait_ends_with_the_write() {
        let value: &'static AtomicU64 = Box::leak(Box::new(AtomicU64::new(5)));
        let address = value.as_ptr() as usize;
        let done: &'static AtomicBool = Box::leak(Box::new(AtomicBool::new(false)));
        let waiter = std::thread::spawn(move || {
            let mut waits = 0;
            while value.load(Ordering::Acquire) != 6 {
                super::value_wait(address);
                waits += 1;
            }
            done.store(true, Ordering::Release);
            waits
        });
        std::thread::sleep(std::time::Duration::from_millis(60));
        assert!(!done.load(Ordering::Acquire));
        crate::queue::Written::Value(6).write(address as *mut u8, 8);
        let waits = waiter.join().expect("ended");
        assert!((1..2000).contains(&waits), "{waits} waits in 60 ms");
    }
}
