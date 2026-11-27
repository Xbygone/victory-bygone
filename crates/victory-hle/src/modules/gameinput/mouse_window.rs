//! Mouse capture belongs to the foreground title window. WM_SETCURSOR must be handled
//! by its owner thread; changing the cursor on the GameInput polling thread is ineffective.
use std::sync::Mutex;
use windows_sys::Win32::Foundation::{HWND, LPARAM};
use windows_sys::Win32::UI::Input::*;
use windows_sys::Win32::UI::WindowsAndMessaging as wm;

#[derive(Default)]
struct Mouse {
    hwnd: usize,
    raw: bool,
    absolute: bool,
    delta: (i32, i32),
}

static MOUSE: Mutex<Mouse> = Mutex::new(Mouse { hwnd: 0, raw: false, absolute: false, delta: (0, 0) });

pub(super) fn capture(window: Option<HWND>) {
    let hwnd = window.unwrap_or(std::ptr::null_mut());
    let mut mouse = MOUSE.lock().unwrap_or_else(|e| e.into_inner());
    if mouse.hwnd == hwnd as usize { return; }
    let previous = mouse.hwnd;
    *SCROLL.lock().unwrap_or_else(|e| e.into_inner()) = Scroll::default();
    // Foreground-only registration. Legacy button, cursor and wheel messages remain enabled.
    let device = RAWINPUTDEVICE { usUsagePage: 1, usUsage: 2, dwFlags: 0, hwndTarget: hwnd };
    let registered = !hwnd.is_null() && unsafe {
        RegisterRawInputDevices(&device, 1, size_of::<RAWINPUTDEVICE>() as u32) != 0
    };
    if hwnd.is_null() && mouse.raw {
        let remove = RAWINPUTDEVICE { dwFlags: RIDEV_REMOVE, ..device };
        unsafe { RegisterRawInputDevices(&remove, 1, size_of::<RAWINPUTDEVICE>() as u32); }
    }
    *mouse = Mouse { hwnd: hwnd as usize, raw: registered, absolute: false, delta: (0, 0) };
    drop(mouse);
    let refresh = if hwnd.is_null() { previous as HWND } else { hwnd };
    // Re-evaluate the cursor even if the mouse is stationary.
    unsafe { wm::PostMessageW(refresh, wm::WM_SETCURSOR, refresh as usize, wm::HTCLIENT as isize); }
}

pub(super) fn motion() -> Option<(i32, i32)> {
    let mut mouse = MOUSE.lock().unwrap_or_else(|e| e.into_inner());
    (mouse.raw && !mouse.absolute).then(|| std::mem::take(&mut mouse.delta))
}

// Keep a notch down long enough for a low-frame-rate menu, then allow a release
// before consuming the next one. High-resolution wheels contribute fractions.
#[derive(Default)]
struct Scroll {
    units: i32,
    pulse: Option<(std::time::Instant, u32)>,
}
static SCROLL: Mutex<Scroll> = Mutex::new(Scroll { units: 0, pulse: None });

pub(super) fn menu_scroll(now: std::time::Instant) -> u32 {
    let mut scroll = SCROLL.lock().unwrap_or_else(|e| e.into_inner());
    if let Some((since, button)) = scroll.pulse {
        let elapsed = now.saturating_duration_since(since).as_millis();
        if elapsed < 100 { return button; }
        if elapsed < 180 { return 0; }
        scroll.pulse = None;
    }
    if scroll.units.abs() < 120 { return 0; }
    let sign = scroll.units.signum();
    scroll.units -= 120 * sign;
    let button = if sign > 0 { super::UP } else { super::DOWN };
    scroll.pulse = Some((now, button));
    button
}

pub(crate) fn window_message(hwnd: HWND, message: u32, wparam: usize, lparam: LPARAM) -> bool {
    if message == wm::WM_KILLFOCUS || message == wm::WM_NCDESTROY {
        *SCROLL.lock().unwrap_or_else(|e| e.into_inner()) = Scroll::default();
    }
    if message == wm::WM_MOUSEWHEEL && super::gta_kbm() && unsafe { wm::GetForegroundWindow() } == hwnd {
        let mouse = MOUSE.lock().unwrap_or_else(|e| e.into_inner());
        if mouse.hwnd == 0 {
            let mut scroll = SCROLL.lock().unwrap_or_else(|e| e.into_inner());
            scroll.units = (scroll.units + i32::from((wparam >> 16) as i16)).clamp(-1920, 1920);
        }
        return false;
    }
    if !matches!(message, wm::WM_INPUT | wm::WM_SETCURSOR | wm::WM_KILLFOCUS | wm::WM_NCDESTROY) {
        return false;
    }
    let mut mouse = MOUSE.lock().unwrap_or_else(|e| e.into_inner());
    if mouse.hwnd != hwnd as usize { return false; }
    match message {
        wm::WM_KILLFOCUS | wm::WM_NCDESTROY => {
            drop(mouse);
            capture(None);
        }
        wm::WM_SETCURSOR if (lparam as u32 & 0xffff) == wm::HTCLIENT => {
            unsafe { wm::SetCursor(std::ptr::null_mut()); }
            return true;
        }
        wm::WM_INPUT if mouse.raw => {
            let mut input: RAWINPUT = unsafe { std::mem::zeroed() };
            let mut size = size_of::<RAWINPUT>() as u32;
            let read = unsafe {
                GetRawInputData(lparam as _, RID_INPUT, (&raw mut input).cast(), &mut size, size_of::<RAWINPUTHEADER>() as u32)
            };
            if read == size_of::<RAWINPUT>() as u32 && input.header.dwType == RIM_TYPEMOUSE {
                let movement = unsafe { input.data.mouse };
                if movement.usFlags & 1 == 0 {
                    mouse.absolute = false;
                    mouse.delta.0 = mouse.delta.0.saturating_add(movement.lLastX);
                    mouse.delta.1 = mouse.delta.1.saturating_add(movement.lLastY);
                } else {
                    // Absolute pointing devices use the existing screen-position path.
                    mouse.absolute = true;
                    mouse.delta = (0, 0);
                }
            }
        }
        _ => {}
    }
    false
}
