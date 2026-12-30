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
        // `Instant` stands still while the computer sleeps, and on Linux `CLOCK_MONOTONIC` too.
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

/// Instead of a time: an old server beside this one has been in the way for so long that only a
/// restart of the computer helps. Counts as a click just now.
pub const OLD_SERVER: i64 = i64::MIN / 4;

/// The answer to `ipc::Data::ClickTime`: milliseconds since the last click, or `OLD_SERVER`. Another
/// server process that still runs may click at any time.
///
/// While the elevated process still has a press of the caller to carry out, that press can hit a
/// window at any moment, so it counts as "just now".
pub fn since_last_click() -> i64 {
    // First of all: `presses_done` notes the time before it takes the press off.
    #[cfg(windows)]
    if crate::server::portable_service::client::press_waiting() {
        return 0;
    }
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    if crate::other_servers::too_long() {
        return OLD_SERVER;
    }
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

/// Other tests in the same process click too.
#[cfg(test)]
pub fn forget_clicks() {
    LAST_CLICK.store(0, Ordering::SeqCst);
}

/// For every test that looks at the last click, starts a copy of the program, listens like the
/// server, or uses the passwords, the main settings or the list of connections: the whole process
/// shares them, and a copy can look like another server.
///
/// Held until the thread of the test ends, and not only its body: a runtime ends after the body, and
/// until then it can keep the app's listener open. On Windows the next test could not open its own,
/// and on a Mac the old one can delete the socket of the new one.
#[cfg(test)]
pub fn alone() {
    use std::{
        cell::RefCell,
        sync::{Mutex, MutexGuard},
    };
    static ONE_AT_A_TIME: Mutex<()> = Mutex::new(());
    thread_local! {
        static HELD: RefCell<Option<MutexGuard<'static, ()>>> = const { RefCell::new(None) };
    }
    HELD.with(|held| {
        // With `--test-threads=1` all tests share one thread.
        held.borrow_mut()
            .get_or_insert_with(|| ONE_AT_A_TIME.lock().unwrap_or_else(|e| e.into_inner()));
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_older_click_changes_nothing() {
        alone();
        let before = now_ms();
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
