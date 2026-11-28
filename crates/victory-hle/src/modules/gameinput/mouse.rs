//! Opt-in foreground Win32 Raw Input for the stand-in pad's right stick.

use std::io;
use std::ptr::null_mut;
use std::sync::atomic::Ordering;
use std::sync::{LazyLock, Mutex};

use windows_sys::Win32::Foundation::{
    ERROR_INSUFFICIENT_BUFFER, HWND, LPARAM, POINT, RECT, WPARAM,
};
use windows_sys::Win32::Graphics::Gdi::ClientToScreen;
use windows_sys::Win32::UI::Input::KeyboardAndMouse::{
    GetAsyncKeyState, VK_F9, VK_LBUTTON, VK_MBUTTON, VK_RBUTTON, VK_XBUTTON1, VK_XBUTTON2,
};
use windows_sys::Win32::UI::Input::{
    GetRawInputData, GetRegisteredRawInputDevices, MOUSE_MOVE_ABSOLUTE, RAWINPUT, RAWINPUTDEVICE,
    RAWINPUTHEADER, RAWMOUSE, RID_INPUT, RIDEV_PAGEONLY, RIDEV_REMOVE, RIM_TYPEMOUSE,
    RegisterRawInputDevices,
};
use windows_sys::Win32::UI::WindowsAndMessaging::{self as wm, GetForegroundWindow, RIM_INPUT};

use super::{PadState, lock};

// HID Generic Desktop page, Mouse usage.
const USAGE_PAGE: u16 = 1;
const USAGE: u16 = 2;
const DEVICE_SIZE: u32 = size_of::<RAWINPUTDEVICE>() as u32;
const HEADER_SIZE: u32 = size_of::<RAWINPUTHEADER>() as u32;

#[derive(Default)]
struct Capture {
    window: usize,
    owns_registration: bool,
    clip: Option<RECT>,
    resume_on_focus: bool,
    suppress_left: bool,
    look: Look,
}

#[derive(Default)]
struct Look {
    pending_x: i64,
    pending_y: i64,
    x: f32,
    y: f32,
    last_poll: Option<u64>,
    last_motion: Option<(u64, u64)>,
}

impl Look {
    fn add(&mut self, x: i32, y: i32) {
        self.pending_x = self.pending_x.saturating_add(i64::from(x));
        self.pending_y = self.pending_y.saturating_add(i64::from(y));
    }

    /// Keep motion visible until the next title frame, with a limit during stalls.
    fn stick(&mut self, now: u64, frame: u64, sensitivity: f32) -> (f32, f32) {
        let elapsed = self
            .last_poll
            .replace(now)
            .map_or(0, |then| now.saturating_sub(then));
        let motion_x = std::mem::take(&mut self.pending_x) as f32;
        let motion_y = -(std::mem::take(&mut self.pending_y) as f32);
        let moving = motion_x != 0.0 || motion_y != 0.0;
        let waiting_for_frame = !moving
            && self.last_motion.is_some_and(|(then, last_frame)| {
                frame == last_frame && now.saturating_sub(then) <= 120_000
            });
        let decay = if waiting_for_frame {
            1.0
        } else {
            0.82_f32.powf(elapsed as f32 / 8_000.0)
        };
        if moving {
            self.last_motion = Some((now, frame));
        }
        let scale = sensitivity * 0.055;
        let axis = |previous: f32, motion: f32| {
            let value = (previous * decay + motion * scale).clamp(-1.0, 1.0);
            if value.abs() < 0.01 { 0.0 } else { value }
        };
        self.x = axis(self.x, motion_x);
        self.y = axis(self.y, motion_y);
        (self.x, self.y)
    }
}

static PAD_ENABLED: LazyLock<bool> =
    LazyLock::new(|| std::env::var_os("VICTORY_MOUSE").is_some_and(|v| v == "1"));
static SENSITIVITY: LazyLock<f32> = LazyLock::new(|| {
    std::env::var("VICTORY_MOUSE_SENSITIVITY")
        .ok()
        .and_then(|value| value.parse::<f32>().ok())
        .filter(|value| value.is_finite() && *value > 0.0)
        .unwrap_or(1.0)
        .clamp(0.05, 20.0)
});
static CAPTURE: LazyLock<Mutex<Capture>> = LazyLock::new(|| Mutex::new(Capture::default()));

pub(in crate::modules) fn pad_enabled() -> bool {
    *PAD_ENABLED
}

fn settings_menu_open() -> bool {
    victory_gpu::SETTINGS_MENU_OPEN.load(Ordering::Acquire)
}

/// Raw Input is process-wide. Inspect the registrations before adding ours.
fn registered_mouse() -> io::Result<Option<RAWINPUTDEVICE>> {
    let mut slots = 0;
    // SAFETY: the null pointer asks for the required size in `slots`.
    let result = unsafe { GetRegisteredRawInputDevices(null_mut(), &mut slots, DEVICE_SIZE) };
    if result == u32::MAX {
        let error = io::Error::last_os_error();
        if error.raw_os_error() != Some(ERROR_INSUFFICIENT_BUFFER as i32) {
            return Err(error);
        }
    }
    if slots == 0 {
        return Ok(None);
    }
    let mut devices = vec![RAWINPUTDEVICE::default(); slots as usize];
    // SAFETY: the buffer holds `slots` device registrations.
    let count =
        unsafe { GetRegisteredRawInputDevices(devices.as_mut_ptr(), &mut slots, DEVICE_SIZE) };
    if count == u32::MAX {
        return Err(io::Error::last_os_error());
    }
    Ok(devices.into_iter().take(count as usize).find(|d| {
        d.usUsagePage == USAGE_PAGE && (d.usUsage == USAGE || d.dwFlags & RIDEV_PAGEONLY != 0)
    }))
}

fn register(window: HWND, flags: u32) -> io::Result<()> {
    let device = RAWINPUTDEVICE {
        usUsagePage: USAGE_PAGE,
        usUsage: USAGE,
        dwFlags: flags,
        hwndTarget: window,
    };
    // SAFETY: one initialized device registration; removal uses a null window.
    if unsafe { RegisterRawInputDevices(&device, 1, DEVICE_SIZE) } == 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(())
}

pub(in crate::modules) fn attach(window: HWND) {
    let mut capture = lock(&CAPTURE);
    if capture.window != 0 {
        return;
    }
    let owns_registration = match registered_mouse() {
        Ok(None) => {
            // Keep normal mouse messages and limit Raw Input to the foreground.
            if let Err(error) = register(window, 0) {
                tracing::warn!(%error, "could not register mouse Raw Input for the title window");
                return;
            }
            true
        }
        Ok(Some(device)) if device.hwndTarget == window && device.usUsage == USAGE => false,
        Ok(Some(_)) => {
            tracing::warn!(
                "the process already receives mouse Raw Input; keeping its registration"
            );
            return;
        }
        Err(error) => {
            tracing::warn!(%error, "could not check existing Raw Input registrations");
            return;
        }
    };
    capture.window = window as usize;
    capture.owns_registration = owns_registration;
    capture.resume_on_focus = true;
    drop(capture);
    tracing::info!("mouse camera enabled; capture follows focus until released with F9");
    // The window may already have focus before Raw Input was registered.
    window_message(window, wm::WM_SETFOCUS, 0, 0);
}

pub(in crate::modules) fn detach(window: HWND) {
    let owns_registration = {
        let mut capture = lock(&CAPTURE);
        if capture.window != window as usize {
            return;
        }
        release(&mut capture);
        capture.resume_on_focus = false;
        capture.window = 0;
        std::mem::take(&mut capture.owns_registration)
    };
    if owns_registration
        && registered_mouse().is_ok_and(|device| {
            device.is_some_and(|d| d.hwndTarget == window && d.usUsage == USAGE && d.dwFlags == 0)
        })
        && let Err(error) = register(null_mut(), RIDEV_REMOVE)
    {
        tracing::warn!(%error, "could not remove mouse Raw Input registration");
    }
}

fn clip_to_client(window: HWND) -> Option<RECT> {
    // SAFETY: do not clip a background or minimized window, including on resize.
    if unsafe { GetForegroundWindow() != window || wm::IsIconic(window) != 0 } {
        return None;
    }
    let mut rect = RECT::default();
    let mut top_left = POINT::default();
    // SAFETY: the caller handles messages for this window; all output pointers are valid.
    if unsafe {
        wm::GetClientRect(window, &mut rect) == 0 || ClientToScreen(window, &mut top_left) == 0
    } || rect.right <= 0
        || rect.bottom <= 0
    {
        return None;
    }
    rect.left = top_left.x;
    rect.top = top_left.y;
    rect.right += top_left.x;
    rect.bottom += top_left.y;
    // SAFETY: restrict the pointer to the foreground window's client rectangle.
    (unsafe { wm::ClipCursor(&rect) } != 0).then_some(rect)
}

fn release(capture: &mut Capture) {
    let Some(clip) = capture.clip.take() else {
        return;
    };
    capture.look = Look::default();
    capture.suppress_left = false;
    let mut current = RECT::default();
    // SAFETY: restore the pointer; don't undo a different window's clipping rectangle.
    unsafe {
        if wm::GetClipCursor(&mut current) != 0
            && (current.left, current.top, current.right, current.bottom)
                == (clip.left, clip.top, clip.right, clip.bottom)
        {
            wm::ClipCursor(null_mut());
        }
        wm::SetCursor(wm::LoadCursorW(null_mut(), wm::IDC_ARROW));
    }
}

/// Capture follows the foreground title window until F9 releases it.
/// A client-area click or F9 enables it again.
pub(in crate::modules) fn window_message(
    window: HWND,
    message: u32,
    wparam: WPARAM,
    lparam: LPARAM,
) -> bool {
    let toggle = message == wm::WM_KEYDOWN && wparam == usize::from(VK_F9);
    let click = message == wm::WM_LBUTTONDOWN;
    let deactivated = message == wm::WM_ACTIVATE && wparam & 0xffff == wm::WA_INACTIVE as usize;
    let loses_focus =
        message == wm::WM_KILLFOCUS || message == wm::WM_ACTIVATEAPP && wparam == 0 || deactivated;
    let gains_focus = message == wm::WM_SETFOCUS
        || message == wm::WM_ACTIVATEAPP && wparam != 0
        || message == wm::WM_ACTIVATE && !deactivated;
    let cursor_in_client = message == wm::WM_SETCURSOR && lparam as u32 & 0xffff == wm::HTCLIENT;
    let moves = matches!(message, wm::WM_MOVE | wm::WM_SIZE);
    let menu_changed = message >= 0xc000 && message == victory_gpu::settings_menu_changed_message();
    if !toggle
        && !click
        && !loses_focus
        && !gains_focus
        && !cursor_in_client
        && !moves
        && !menu_changed
    {
        return false;
    }
    let mut capture = lock(&CAPTURE);
    if capture.window != window as usize {
        return false;
    }
    if loses_focus {
        if capture.clip.is_some() {
            tracing::info!("mouse capture suspended while the title is out of focus");
        }
        release(&mut capture);
    } else if toggle && lparam & (1 << 30) != 0 {
        return true; // Ignore key repeat.
    } else if settings_menu_open() {
        if capture.clip.is_some() {
            release(&mut capture);
            tracing::info!("mouse capture suspended while F1 is open");
        }
        if toggle {
            capture.resume_on_focus = !capture.resume_on_focus;
        }
        if cursor_in_client {
            // SAFETY: give the window's client area a visible cursor while the menu is open.
            unsafe { wm::SetCursor(wm::LoadCursorW(null_mut(), wm::IDC_ARROW)) };
        }
        return menu_changed || toggle || click || cursor_in_client;
    } else if toggle && capture.clip.is_some() {
        capture.resume_on_focus = false;
        release(&mut capture);
        tracing::info!("mouse capture released by F9");
        return true;
    } else if capture.clip.is_none()
        && (click
            || toggle
            || capture.resume_on_focus && (menu_changed || gains_focus || cursor_in_client || moves))
    {
        capture.clip = clip_to_client(window);
        if capture.clip.is_some() {
            capture.resume_on_focus = true;
            // SAFETY: a key state query. A click that gave the window focus
            // must not fire while capture is being restored.
            capture.suppress_left = click || unsafe { GetAsyncKeyState(i32::from(VK_LBUTTON)) } < 0;
            // SAFETY: hide the pointer for this window while it owns the capture.
            unsafe { wm::SetCursor(null_mut()) };
            tracing::info!(restored = !click && !toggle, "mouse camera captured");
            return menu_changed || click || toggle || cursor_in_client;
        }
    } else if capture.clip.is_some() {
        if cursor_in_client {
            // SAFETY: keep the pointer hidden over the captured client area.
            unsafe { wm::SetCursor(null_mut()) };
            return true;
        }
        if moves {
            if let Some(clip) = clip_to_client(window) {
                capture.clip = Some(clip);
            } else {
                release(&mut capture);
            }
        }
    }
    menu_changed
}

/// Observe a foreground mouse packet without taking it from the title's procedure.
pub(in crate::modules) fn receive(window: HWND, wparam: WPARAM, lparam: LPARAM) {
    if wparam & 0xff != RIM_INPUT as usize || settings_menu_open() {
        return;
    }
    let mut capture = lock(&CAPTURE);
    if capture.window != window as usize || capture.clip.is_none() {
        return;
    }
    let mut packet = RAWINPUT::default();
    let mut buffer_size = size_of::<RAWINPUT>() as u32;
    // SAFETY: the window system provides the packet handle; the buffer is aligned and sized.
    let copied = unsafe {
        GetRawInputData(
            lparam as _,
            RID_INPUT,
            (&raw mut packet).cast(),
            &mut buffer_size,
            HEADER_SIZE,
        )
    };
    if copied == u32::MAX
        || copied < HEADER_SIZE + size_of::<RAWMOUSE>() as u32
        || packet.header.dwType != RIM_TYPEMOUSE
    {
        return;
    }
    // SAFETY: plain query of the foreground window. A packet can be queued before focus changes.
    if unsafe { GetForegroundWindow() } == window {
        // SAFETY: the packet header identifies the initialized union member as a mouse.
        let mouse = unsafe { packet.data.mouse };
        if mouse.usFlags & MOUSE_MOVE_ABSOLUTE != 0 || (mouse.lLastX == 0 && mouse.lLastY == 0) {
            return;
        }
        capture.look.add(mouse.lLastX, mouse.lLastY);
        #[cfg(feature = "diagnostics")]
        {
            static REPORTED: std::sync::Once = std::sync::Once::new();
            REPORTED.call_once(|| {
                tracing::info!("received relative mouse movement in the title window")
            });
        }
    }
}

pub(super) fn pad_sample() -> (PadState, u8) {
    let mut capture = lock(&CAPTURE);
    if capture.clip.is_none() {
        return (PadState::default(), 0);
    }
    if settings_menu_open() {
        capture.look = Look::default();
        // A click held through dismissal must be released before it can fire.
        capture.suppress_left = true;
        return (PadState::default(), 0);
    }
    // SAFETY: query focus and physical buttons, without altering their state.
    let down = |button| unsafe { GetAsyncKeyState(i32::from(button)) } < 0;
    if unsafe { GetForegroundWindow() } as usize != capture.window {
        return (PadState::default(), 0);
    }
    let left = down(VK_LBUTTON);
    if !left {
        capture.suppress_left = false;
    }
    let (right_x, right_y) =
        capture
            .look
            .stick(super::now(), victory_gpu::frames_begun(), *SENSITIVITY);
    #[cfg(feature = "diagnostics")]
    if right_x != 0.0 || right_y != 0.0 {
        static REPORTED: std::sync::Once = std::sync::Once::new();
        REPORTED.call_once(|| {
            tracing::info!("captured mouse movement reached the virtual right stick")
        });
    }
    let mut buttons = u8::from(left && !capture.suppress_left) << VK_LBUTTON;
    for button in [VK_RBUTTON, VK_MBUTTON, VK_XBUTTON1, VK_XBUTTON2] {
        buttons |= u8::from(down(button)) << button;
    }
    (PadState { right_x, right_y, ..PadState::default() }, buttons)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mouse_camera_clamps_inverts_y_and_returns_to_neutral() {
        let mut look = Look::default();
        look.add(50, 50);
        assert_eq!(look.stick(0, 4, 1.0), (1.0, -1.0));
        let (x, y) = look.stick(8_000, 5, 1.0);
        assert!(x > 0.5 && x < 1.0);
        assert_eq!(y, -x);
        assert_eq!(look.stick(400_000, 6, 1.0), (0.0, 0.0));
        look.add(-5, -5);
        let (x, y) = look.stick(408_000, 6, 2.0);
        assert!((x + 0.55).abs() < f32::EPSILON);
        assert_eq!(y, -x);
    }

    #[test]
    fn a_short_mouse_movement_survives_the_polls_before_a_slow_frame() {
        let mut look = Look::default();
        look.add(5, 0);
        let pulse = look.stick(0, 4, 1.0);
        for now in (8_000..=80_000).step_by(8_000) {
            assert_eq!(look.stick(now, 4, 1.0), pulse);
        }
        let (x, _) = look.stick(88_000, 5, 1.0);
        assert!(x > 0.2 && x < pulse.0);
        assert_eq!(look.stick(400_000, 5, 1.0), (0.0, 0.0));
    }
}
