//! One computer either gets help or gives help, never both at once. Otherwise somebody who controls
//! this computer could go on from here to the next one.
//!
//! [`RoleLock`] lives next to the list of sessions, behind the same mutex (`AUTHED_CONNS`), in the
//! one process that lets callers in. The window that wants to connect to another computer asks that
//! process first and then says every second that it still does ([`Lease`]).

use std::{
    collections::{HashMap, HashSet},
    time::{Duration, Instant},
};

/// Neither side starts so soon after a session of the other: clicks and keys may still be on their
/// way.
pub const QUIET: Duration = Duration::from_secs(5);
/// A helper who says nothing for this long has gone.
const FREED: Duration = Duration::from_secs(5);
/// A helper whose server says nothing for this long ends its own sessions. Shorter than [`FREED`],
/// so that they are over before anybody is let in here.
pub const GIVE_UP: Duration = Duration::from_secs(3);

/// Why nobody may connect now.
#[derive(Clone, Copy, Debug, PartialEq, serde_derive::Serialize, serde_derive::Deserialize)]
pub enum No {
    /// Somebody is connected to this computer, or a question about it is on the screen.
    GettingHelp,
    /// This computer is connected to another one.
    GivingHelp,
    /// The other side ended a moment ago.
    Wait,
    /// This server has only just started.
    Starting,
    /// Another window or process of this app runs beside this server and may let callers in.
    SecondApp,
}

pub struct RoleLock {
    /// Another server may have run until just before this one, and its helper does not know yet.
    started: Instant,
    /// Connections to this computer with a question on the screen or a correct password. Sessions
    /// stay in here until they end.
    getting: HashSet<i32>,
    got_until: Option<Instant>,
    /// Windows that connect to other computers, by the number each has made up for itself, and when
    /// they last said so.
    giving: HashMap<u64, Instant>,
}

impl RoleLock {
    pub fn new(now: Instant) -> Self {
        Self {
            started: now,
            getting: Default::default(),
            got_until: None,
            giving: Default::default(),
        }
    }

    /// Another server may have run in the meantime. What this one knows stays true.
    pub fn restart(&mut self, now: Instant) {
        self.started = now;
        self.giving.clear();
    }

    fn just_started(&self, now: Instant) -> bool {
        now.saturating_duration_since(self.started) < QUIET
    }

    fn drop_silent(&mut self, now: Instant) {
        self.giving
            .retain(|_, said| now.saturating_duration_since(*said) < FREED);
    }

    /// Before a question about connection `id` is shown, and before it becomes a session.
    pub fn get(&mut self, id: i32, now: Instant) -> Result<(), No> {
        if self.getting.contains(&id) {
            return Ok(());
        }
        if self.is_giving(now) {
            return Err(No::GivingHelp);
        }
        if self.just_started(now) {
            return Err(No::Starting);
        }
        self.getting.insert(id);
        Ok(())
    }

    /// Connection `id` has gone. Also for one that never got this far.
    pub fn got(&mut self, id: i32, now: Instant) {
        if self.getting.remove(&id) && self.getting.is_empty() {
            self.got_until = Some(now);
        }
    }

    /// Window `lease` wants to connect to another computer, or still does.
    pub fn give(&mut self, lease: u64, now: Instant) -> Result<(), No> {
        self.drop_silent(now);
        if !self.giving.contains_key(&lease) {
            if !self.getting.is_empty() {
                return Err(No::GettingHelp);
            }
            let quiet = self
                .got_until
                .map_or(true, |end| now.saturating_duration_since(end) >= QUIET);
            if self.just_started(now) {
                return Err(No::Starting);
            }
            if !quiet {
                return Err(No::Wait);
            }
        }
        self.giving.insert(lease, now);
        Ok(())
    }

    /// Window `lease` has no session with another computer any more.
    pub fn gave(&mut self, lease: u64) {
        self.giving.remove(&lease);
    }

    pub fn is_giving(&mut self, now: Instant) -> bool {
        self.drop_silent(now);
        !self.giving.is_empty()
    }
}

/// The helper's side: how long its sessions may go on.
#[derive(Default)]
pub struct Lease {
    /// When the request was *sent* that the server last said yes to. The server counts from when it
    /// arrived, which is later, so this side always ends first. `None` after a no.
    asked: Option<Instant>,
}

impl Lease {
    pub fn begin(asked: Instant) -> Self {
        Self { asked: Some(asked) }
    }

    /// The answer to a renewal that was sent at `asked`. A yes cannot undo a no, nor bring back a
    /// lease that ran out before it came: its sessions are ending already.
    pub fn renewed(&mut self, asked: Instant, yes: bool, now: Instant) {
        if !yes || !self.holds(now) {
            self.asked = None;
        } else {
            self.asked = self.asked.max(Some(asked));
        }
    }

    pub fn holds(&self, now: Instant) -> bool {
        self.asked.map_or(false, |asked| {
            now.saturating_duration_since(asked) < GIVE_UP
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::{Arc, Barrier, Mutex};

    fn clock() -> impl Fn(u64) -> Instant {
        let start = Instant::now();
        move |ms| start + Duration::from_millis(ms)
    }

    #[test]
    fn rule_5_nobody_gives_help_during_a_question_or_session_or_shortly_after() {
        let at = clock();
        let mut lock = RoleLock::new(at(0));
        assert!(lock.get(1, at(10_000)).is_ok());
        assert!(lock.get(2, at(10_000)).is_ok());
        assert_eq!(lock.give(7, at(11_000)), Err(No::GettingHelp));
        lock.got(1, at(12_000));
        assert_eq!(
            lock.give(7, at(30_000)),
            Err(No::GettingHelp),
            "one is left"
        );
        lock.got(2, at(40_000));
        assert_eq!(lock.give(7, at(44_999)), Err(No::Wait));
        // One that never came as far as a question changes nothing.
        lock.got(3, at(44_999));
        assert_eq!(lock.give(7, at(45_000)), Ok(()));
    }

    #[test]
    fn rule_6_nobody_is_let_in_while_help_is_given() {
        let at = clock();
        let mut lock = RoleLock::new(at(0));
        assert_eq!(lock.give(7, at(10_000)), Ok(()));
        assert_eq!(lock.give(8, at(10_000)), Ok(()), "a second window");
        for s in 11..60 {
            assert_eq!(lock.give(7, at(s * 1_000)), Ok(()));
            assert!(lock.get(1, at(s * 1_000 + 500)).is_err());
        }
        // The second window fell silent long ago, the first one says that it is done.
        lock.gave(7);
        assert!(lock.get(1, at(60_000)).is_ok());
    }

    #[test]
    fn rule_7_both_started_together_never_both() {
        let at = clock();
        let (mut gave, mut got) = (0, 0);
        for round in 0..1_000 {
            let lock = Arc::new(Mutex::new(RoleLock::new(at(0))));
            let start = Arc::new(Barrier::new(2));
            let now = at(10_000);
            let other = {
                let (lock, start) = (lock.clone(), start.clone());
                std::thread::spawn(move || {
                    start.wait();
                    lock.lock().unwrap().give(7, now).is_ok()
                })
            };
            start.wait();
            let get = lock.lock().unwrap().get(1, now).is_ok();
            let give = other.join().unwrap();
            assert!(give != get, "round {round}: give {give}, get {get}");
            gave += give as u32;
            got += get as u32;
        }
        assert_eq!(gave + got, 1_000);
    }

    #[test]
    fn rule_9_a_lost_lease_ends_here_before_it_ends_there() {
        let at = clock();
        let mut lock = RoleLock::new(at(0));
        let mut lease = Lease::default();
        assert!(!lease.holds(at(10_000)), "never asked");
        assert!(lock.give(7, at(10_400)).is_ok());
        lease.renewed(at(10_000), true, at(10_000));
        assert!(!lease.holds(at(10_000)), "a renewal begins nothing");
        lease = Lease::begin(at(10_000));
        // No answer from now on, whatever the reason.
        assert!(lease.holds(at(12_999)));
        assert!(!lease.holds(at(13_000)));
        assert!(lock.get(1, at(15_399)).is_err());
        assert!(lock.get(1, at(15_400)).is_ok());
        // The helper comes back too late.
        assert_eq!(lock.give(7, at(15_500)), Err(No::GettingHelp));

        // An answer that was overtaken does not lengthen or shorten it.
        lease = Lease::begin(at(20_000));
        lease.renewed(at(19_000), true, at(20_500));
        assert!(lease.holds(at(22_999)));
        lease.renewed(at(21_000), true, at(21_100));
        assert!(lease.holds(at(23_999)));
        // A yes that comes too late, and one after a no.
        lease.renewed(at(23_900), true, at(24_000));
        assert!(!lease.holds(at(24_000)));
        lease = Lease::begin(at(30_000));
        lease.renewed(at(30_100), false, at(30_200));
        lease.renewed(at(30_200), true, at(30_300));
        assert!(!lease.holds(at(30_300)));
    }

    #[test]
    fn rule_9_a_new_server_starts_with_nobody() {
        let at = clock();
        let mut lock = RoleLock::new(at(0));
        assert!(lock.get(1, at(4_999)).is_err());
        assert_eq!(lock.give(7, at(4_999)), Err(No::Starting));
        assert!(lock.get(1, at(5_000)).is_ok());
    }
}
