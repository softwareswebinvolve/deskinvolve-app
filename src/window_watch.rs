//! A session is only as visible as its connection window. The window says every second that it is
//! there (`_reportCmWindow` in flutter/lib/main.dart). A window process that was frozen cannot, and
//! then nobody here could press Disconnect, so the session ends.

use hbb_common::tokio::{sync::watch, time::sleep};
use std::{future::pending, time::Duration};

const TICK: Duration = Duration::from_secs(1);
/// Ticks without a sign of life. Enough for a busy computer.
const LIMIT: u32 = 10;

/// Returns when the window, once shown, has not said for 10 seconds that it is on the screen.
/// Until it is shown for the first time, `WINDOW_READY_TIMEOUT` applies instead.
pub async fn went_silent(shown: watch::Receiver<bool>) {
    went_silent_after(shown, TICK, running_time).await
}

/// Time since some fixed moment, sleep included. Setting the computer's clock does not change it.
fn running_time() -> Duration {
    // `Instant` stands still on a Mac while it sleeps, so waking up could not be noticed.
    #[cfg(target_os = "macos")]
    {
        use hbb_common::libc;
        let mut now = libc::timespec {
            tv_sec: 0,
            tv_nsec: 0,
        };
        unsafe { libc::clock_gettime(libc::CLOCK_MONOTONIC_RAW, &mut now) };
        Duration::new(now.tv_sec as u64, now.tv_nsec as u32)
    }
    #[cfg(not(target_os = "macos"))]
    {
        lazy_static::lazy_static! {
            static ref START: std::time::Instant = std::time::Instant::now();
        }
        START.elapsed()
    }
}

async fn went_silent_after(
    mut shown: watch::Receiver<bool>,
    tick: Duration,
    clock: impl Fn() -> Duration,
) {
    if shown.wait_for(|shown| *shown).await.is_err() {
        // The task that talks to the window has ended, and reports that itself.
        return pending().await;
    }
    let mut silent = 0;
    let mut before = clock();
    while silent < LIMIT {
        sleep(tick).await;
        // Ticks are counted, not time: while the computer slept, the window could not speak. After
        // that, or when this process itself was held up, it gets the full time again.
        let now = clock();
        let held_up = now.saturating_sub(before) > tick * 5;
        before = now;
        let alive = match shown.has_changed() {
            Ok(changed) => changed && *shown.borrow_and_update(),
            Err(_) => return pending().await,
        };
        silent = if alive || held_up { 0 } else { silent + 1 };
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use hbb_common::tokio::{self, time::timeout};
    use std::sync::atomic::{AtomicU64, Ordering};

    const FAST: Duration = Duration::from_millis(20);
    /// Twice the limit.
    const LONG: Duration = Duration::from_millis(20 * 2 * LIMIT as u64);

    /// A clock without surprises, whatever else this computer is doing.
    fn steady() -> impl Fn() -> Duration {
        let ticks = AtomicU64::new(0);
        move || {
            let n = ticks.fetch_add(1, Ordering::SeqCst) as u32;
            FAST * n
        }
    }

    #[tokio::test]
    async fn signs_of_life_keep_the_session() {
        let (tx, rx) = watch::channel(false);
        tx.send_replace(true);
        let window = async {
            loop {
                sleep(FAST * 3).await;
                tx.send_replace(true);
            }
        };
        tokio::select! {
            _ = went_silent_after(rx, FAST, steady()) => panic!("ended although the window is there"),
            _ = window => {}
            _ = sleep(LONG * 2) => {}
        }
    }

    #[tokio::test]
    async fn silence_ends_the_session() {
        let (tx, rx) = watch::channel(false);
        tx.send_replace(true);
        timeout(LONG * 5, went_silent_after(rx, FAST, steady()))
            .await
            .expect("a frozen window must end the session");
    }

    #[tokio::test]
    async fn a_window_that_says_it_is_hidden_does_not_count() {
        let (tx, rx) = watch::channel(false);
        tx.send_replace(true);
        let window = async {
            loop {
                sleep(FAST).await;
                tx.send_replace(false);
            }
        };
        tokio::select! {
            _ = went_silent_after(rx, FAST, steady()) => {}
            _ = window => {}
            _ = sleep(LONG * 5) => panic!("a hidden window must end the session"),
        }
    }

    #[tokio::test]
    async fn waking_up_gives_the_window_its_full_time_again() {
        let (tx, rx) = watch::channel(false);
        tx.send_replace(true);
        let asked = std::sync::Arc::new(AtomicU64::new(0));
        let count = asked.clone();
        // An hour of sleep just before the limit.
        let clock = move || {
            let n = count.fetch_add(1, Ordering::SeqCst);
            let slept = if n >= LIMIT as u64 { 3600 } else { 0 };
            FAST * n as u32 + Duration::from_secs(slept)
        };
        timeout(LONG * 5, went_silent_after(rx, FAST, clock))
            .await
            .expect("still ends when the window stays silent");
        // One look at the start, nine silent ticks, the wake, and ten ticks more.
        assert_eq!(asked.load(Ordering::SeqCst), 2 * LIMIT as u64 + 1);
    }

    #[test]
    fn the_clock_runs_forward() {
        let before = running_time();
        std::thread::sleep(FAST);
        let passed = running_time() - before;
        assert!(passed >= FAST && passed < Duration::from_secs(10), "{passed:?}");
    }

    #[tokio::test]
    async fn before_the_first_window_nothing_is_counted() {
        let (tx, rx) = watch::channel(false);
        assert!(timeout(LONG, went_silent_after(rx, FAST, steady()))
            .await
            .is_err());
        // Nor after the session itself is over.
        let (_, rx) = watch::channel(true);
        assert!(timeout(LONG, went_silent_after(rx, FAST, steady()))
            .await
            .is_err());
        drop(tx);
    }
}
