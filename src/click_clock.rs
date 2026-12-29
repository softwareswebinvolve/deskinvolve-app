//! When a caller last clicked or pressed a key on this computer. Counted on a clock that setting
//! the time does not change, that goes on during sleep, and that all processes share.

use std::{
    sync::atomic::{AtomicI64, Ordering},
    time::Duration,
};

static LAST_CLICK: AtomicI64 = AtomicI64::new(0);

/// Time since the computer was started, sleep included.
pub fn since_boot() -> Duration {
    #[cfg(windows)]
    {
        let ms = unsafe { windows::Win32::System::SystemInformation::GetTickCount64() };
        Duration::from_millis(ms)
    }
    #[cfg(not(windows))]
    {
        use hbb_common::libc;
        // `CLOCK_MONOTONIC` and `Instant` stand still while the computer sleeps.
        #[cfg(any(target_os = "macos", target_os = "ios"))]
        const CLOCK: libc::clockid_t = libc::CLOCK_MONOTONIC_RAW;
        #[cfg(not(any(target_os = "macos", target_os = "ios")))]
        const CLOCK: libc::clockid_t = libc::CLOCK_BOOTTIME;
        let mut now = libc::timespec {
            tv_sec: 0,
            tv_nsec: 0,
        };
        unsafe { libc::clock_gettime(CLOCK, &mut now) };
        Duration::new(now.tv_sec as u64, now.tv_nsec as u32)
    }
}

pub fn now_ms() -> i64 {
    since_boot().as_millis() as i64
}

/// A caller clicked or pressed a key just now, or a session has just ended.
pub fn clicked() {
    clicked_at(now_ms());
}

/// The same for a click that another process carried out, with its `now_ms()`.
pub fn clicked_at(ms: i64) {
    LAST_CLICK.fetch_max(ms, Ordering::SeqCst);
}

/// The answer to `ipc::Data::ClickTime`: milliseconds since the last click. Another server process
/// that still runs may click at any time.
pub fn since_last_click() -> i64 {
    let last = LAST_CLICK.load(Ordering::SeqCst);
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    let last = last.max(crate::other_servers::last().unwrap_or(0));
    now_ms().saturating_sub(last).max(0)
}

/// The same for the main window, which may ask right after the start: first waits until it is known
/// whether another server runs, about a second at most.
pub async fn since_last_click_when_known() -> i64 {
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    for _ in 0..75 {
        if crate::other_servers::settled() {
            break;
        }
        hbb_common::sleep(0.02).await;
    }
    since_last_click()
}

#[cfg(test)]
mod tests {
    use super::*;

    // One test, because the last click is shared by the whole process.
    #[test]
    fn an_older_click_changes_nothing() {
        let before = now_ms();
        clicked();
        let first = LAST_CLICK.load(Ordering::SeqCst);
        assert!(first >= before);
        clicked_at(before - 10_000);
        assert!(LAST_CLICK.load(Ordering::SeqCst) >= first);
        std::thread::sleep(Duration::from_millis(60));
        assert!(since_last_click() >= 50);
        clicked();
        assert!(since_last_click() < 50);
    }
}
