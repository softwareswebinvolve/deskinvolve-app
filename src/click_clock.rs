//! When a caller last clicked or pressed a key on this computer. Counted on a clock that setting
//! the time does not change, that goes on during sleep, and that all processes share.

use std::{
    sync::atomic::{AtomicI64, Ordering},
    time::Duration,
};

lazy_static::lazy_static! {
    /// What happened before this process began is unknown, so its start counts as a click.
    static ref LAST_CLICK: AtomicI64 = AtomicI64::new(now_ms());
}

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

/// At the start of the process that carries out callers' clicks.
pub fn start() {
    lazy_static::initialize(&LAST_CLICK);
}

/// A caller clicked or pressed a key just now, or a session has just ended.
pub fn clicked() {
    clicked_at(now_ms());
}

/// The same for a click that another process carried out, with its `now_ms()`.
pub fn clicked_at(ms: i64) {
    LAST_CLICK.fetch_max(ms, Ordering::SeqCst);
}

/// The answer to `ipc::Data::ClickTime`: milliseconds since the last click.
/// While the elevated process still has a press of the caller to carry out, that press can hit a
/// window at any moment, so it counts as "just now".
pub fn since_last_click() -> i64 {
    // Asked first: `presses_done` notes the time before it takes the press off.
    #[cfg(windows)]
    if crate::server::portable_service::client::press_waiting() {
        return 0;
    }
    let last = LAST_CLICK.load(Ordering::SeqCst);
    now_ms().saturating_sub(last).max(0)
}

/// For every test that looks at the last click: it is shared by the whole process.
#[cfg(test)]
pub static ONE_AT_A_TIME: std::sync::Mutex<()> = std::sync::Mutex::new(());

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_start_counts_as_a_click_and_older_ones_change_nothing() {
        let _alone = ONE_AT_A_TIME.lock().unwrap_or_else(|e| e.into_inner());
        let before = now_ms();
        start();
        let last = LAST_CLICK.load(Ordering::SeqCst);
        assert!(last > 0 && last <= now_ms());
        clicked();
        let first = LAST_CLICK.load(Ordering::SeqCst);
        assert!(first >= before);
        clicked_at(before - 10_000);
        assert!(LAST_CLICK.load(Ordering::SeqCst) >= first);
        std::thread::sleep(Duration::from_millis(60));
        // The clock of Windows moves in steps of about 16 ms.
        assert!(since_last_click() >= 40);
        clicked();
        assert!(since_last_click() < 50);
    }
}
