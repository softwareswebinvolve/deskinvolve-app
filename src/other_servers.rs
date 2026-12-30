//! Other processes of this app that can carry out a caller's clicks. Normally there is none when a
//! server starts, and then its start says nothing about callers. But a second one can start while
//! the first still has a caller, for example when the first one's socket was deleted.

use crate::give_help::{NOT_CHECKED, OLD_APP_RUNS};
use hbb_common::sysinfo::{ProcessStatus, System};
use std::{
    path::{Path, PathBuf},
    sync::Mutex,
    time::{Duration, Instant},
};

/// An old process that is just ending gets this long.
const ENDING: i64 = 1_000;

/// Presses are refused for so long because of an old server that only a restart helps.
const TOO_LONG: i64 = 30_000;

lazy_static::lazy_static! {
    /// As it was at the start: the app can be moved while it is open.
    static ref OWN_PATH: PathBuf = {
        let path = std::env::current_exe().unwrap_or_default();
        path.canonicalize().unwrap_or(path)
    };
}

/// At the start of every process of the app.
pub fn remember_own_path() {
    lazy_static::initialize(&OWN_PATH);
}

/// What runs beside this process, or `None` when that cannot be found out.
pub fn find() -> Option<Vec<u32>> {
    // A server of the installed service does not count windows: they talk to it.
    let windows_serve = !crate::is_server();
    beside(|own_paths, path, process| {
        may_serve(
            own_paths,
            path,
            process.name(),
            process.cmd(),
            windows_serve,
        )
    })
}

/// The separate app for getting help, version 1.0.0. It lets callers in and knows nothing of our
/// role lock and our question who made a click.
const OLD_APP: &str = "deskinvolvesupport";

/// How long it counts after it was last seen. A caller can press a button through the old app, and
/// it ends before we look: as long as `AFTER_CALLER` for the clicks of our own callers.
const OLD_APP_COUNTS: Duration = Duration::from_secs(5);

lazy_static::lazy_static! {
    static ref OLD_APP_SEEN: Mutex<Seen> = Default::default();
}

/// What was found last, unless it was [`OldApp::Gone`].
#[derive(Default)]
struct Seen(Option<(OldApp, Instant)>);

impl Seen {
    fn with(&mut self, found: OldApp, now: Instant) -> OldApp {
        if found != OldApp::Gone {
            self.0 = Some((found, now));
        }
        match self.0 {
            Some((seen, at)) if now.saturating_duration_since(at) < OLD_APP_COUNTS => seen,
            _ => OldApp::Gone,
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum OldApp {
    Gone,
    Runs,
    /// The search failed. Treated like [`OldApp::Runs`]: this decides about guards.
    Unknown,
}

impl OldApp {
    fn after(found: Option<Vec<u32>>) -> Self {
        match found {
            Some(found) if found.is_empty() => Self::Gone,
            Some(_) => Self::Runs,
            None => Self::Unknown,
        }
    }

    /// For the person here. Our screens know these sentences (`words.dart`).
    pub fn refusal(self) -> Option<&'static str> {
        match self {
            Self::Gone => None,
            Self::Runs => Some(OLD_APP_RUNS),
            Self::Unknown => Some(NOT_CHECKED),
        }
    }
}

/// Looks anew every time, because what is refused or allowed hangs on it.
///
/// Only what belongs to this person or this screen counts, as in [`beside`]. The old app of
/// somebody else who is signed in at the same time shows and controls their screen, not this one,
/// and the person here could not even quit it. A Mac also hides who runs the old service, which
/// lets nobody in by itself: the part that does runs as the person at the screen.
///
/// Known limit: an old program under another name is not found.
pub fn old_app() -> OldApp {
    let found = look_for_old_app();
    OLD_APP_SEEN.lock().unwrap().with(found, Instant::now())
}

fn look_for_old_app() -> OldApp {
    #[cfg(test)]
    if let Some(told) = *tests::OLD_APP_IS.lock().unwrap() {
        return told;
    }
    OldApp::after(beside(|_, path, process| is_old_app(path, process.name())))
}

/// By its program, because the system can hide the arguments. A downloaded file may have a version
/// or "(1)" in its name, and a Mac may cut the name at 16 letters when it hides the path.
fn is_old_app(path: &Path, name: &str) -> bool {
    match path.file_name() {
        Some(file) => file
            .to_string_lossy()
            .to_ascii_lowercase()
            .starts_with(OLD_APP),
        None => {
            let name = name.to_ascii_lowercase();
            name.starts_with(OLD_APP) || (name.len() >= 15 && OLD_APP.starts_with(&name))
        }
    }
}

/// The processes of this person and this screen that `wanted` picks, without this one.
fn beside(
    wanted: impl Fn(&[PathBuf], &Path, &hbb_common::sysinfo::Process) -> bool,
) -> Option<Vec<u32>> {
    let mut sys = System::new();
    sys.refresh_processes();
    let me = std::process::id();
    // This process is always there, so without it the list is not to be trusted.
    let own = sys
        .processes()
        .values()
        .find(|process| process.pid().as_u32() == me)?;
    if cfg!(target_os = "macos") && own.user_id().is_none() {
        return None;
    }
    let real = |path: &Path| path.canonicalize().unwrap_or_else(|_| path.to_owned());
    // The system tells the new place of an app that was moved.
    let own_paths = [OWN_PATH.clone(), real(own.exe())];
    let found = sys.processes().values().filter(|process| {
        if process.pid().as_u32() == me || process.status() == ProcessStatus::Zombie {
            return false;
        }
        // Each signed-in person has a server for their own screen. A Mac hides who runs a process
        // of someone else, and its arguments.
        if cfg!(target_os = "macos") && elsewhere(own.user_id(), process.user_id(), true) {
            return false;
        }
        // Windows tells the session of every process.
        if cfg!(windows) && elsewhere(own.session_id(), process.session_id(), false) {
            return false;
        }
        wanted(&own_paths, &real(process.exe()), process)
    });
    Some(found.map(|process| process.pid().as_u32()).collect())
}

/// Belongs to another person or another session, whose clicks do not reach this screen.
fn elsewhere<T: PartialEq>(own: Option<T>, other: Option<T>, when_unknown: bool) -> bool {
    match (own, other) {
        (Some(own), Some(other)) => own != other,
        _ => when_unknown,
    }
}

/// Our own program as `--server`, or as a window that can be the server as well. `cmd` is empty when
/// the system does not show it to us.
fn may_serve(
    own: &[PathBuf],
    path: &Path,
    name: &str,
    cmd: &[String],
    windows_serve: bool,
) -> bool {
    let name = path
        .file_name()
        .map_or_else(|| name.into(), |name| name.to_string_lossy());
    let own_name = |own: &PathBuf| {
        own.file_name().map_or(false, |own| {
            name.eq_ignore_ascii_case(&own.to_string_lossy())
        })
    };
    if !own.iter().any(own_name) {
        return false;
    }
    // The downloaded Windows file has the same name as the program that it starts.
    let same = own.iter().any(|own| own == path) || path.as_os_str().is_empty();
    match cmd.get(1).map(|arg| arg.as_str()) {
        Some("--server") => true,
        Some("--elevate" | "--run-as-system" | "--noinstall") => same && windows_serve,
        Some(arg) if arg.starts_with("--") => false,
        // Hidden from us, so it can be anything.
        None if cmd.is_empty() => same,
        _ => same && windows_serve,
    }
}

/// What a server process found out about the others since its own start.
#[derive(Default)]
struct Others {
    started: Option<i64>,
    /// Enough is known to answer.
    settled: bool,
    /// Processes and when they were last there, and `None` for a search that failed.
    seen: Vec<(Option<u32>, i64)>,
}

impl Others {
    fn start(&mut self, now: i64) {
        *self = Self {
            started: Some(now),
            ..Default::default()
        };
    }

    /// Returns whether to go on looking.
    fn searched(&mut self, now: i64, found: Option<Vec<u32>>) -> bool {
        let ending = now - self.started.unwrap_or(now) < ENDING;
        match found {
            Some(found) if found.is_empty() => {
                self.settled = true;
                return false;
            }
            _ if ending => return true,
            Some(found) => {
                for pid in found {
                    self.seen.retain(|(seen, _)| *seen != Some(pid));
                    self.seen.push((Some(pid), now));
                }
            }
            // One search that fails after others is no reason to stop looking.
            None => {
                let again = !self.seen.is_empty();
                self.seen.iter_mut().for_each(|(_, last)| *last = now);
                if !again {
                    self.seen.push((None, now));
                }
                self.settled = true;
                return again;
            }
        }
        self.settled = true;
        true
    }

    /// When one of them could last have carried out a click.
    fn last(&self, now: i64) -> Option<i64> {
        if self.started.is_some() && !self.settled {
            return Some(now);
        }
        self.seen.iter().map(|(_, last)| *last).max()
    }

    fn is_there(&self, now: i64) -> bool {
        let there = |(pid, last): &(Option<u32>, i64)| pid.is_some() && now - last <= 2_000;
        self.seen.iter().any(there)
    }

    /// One of them has been in the way for too long, and still is.
    fn too_long(&self, now: i64) -> bool {
        self.started.map_or(false, |start| now - start > TOO_LONG)
            && self
                .seen
                .iter()
                .any(|(pid, last)| pid.is_some() && now - last <= 5_000)
    }
}

lazy_static::lazy_static! {
    static ref OTHERS: Mutex<Others> = Default::default();
}

/// At the start of a server process. Goes on as long as another one lives.
pub fn watch() {
    OTHERS.lock().unwrap().start(crate::click_clock::now_ms());
    std::thread::spawn(|| loop {
        let found = find();
        let settled = {
            let mut others = OTHERS.lock().unwrap();
            if !others.searched(crate::click_clock::now_ms(), found) {
                return;
            }
            others.settled
        };
        std::thread::sleep(Duration::from_millis(if settled { 1_000 } else { 100 }));
    });
}

pub fn settled() -> bool {
    let others = OTHERS.lock().unwrap();
    others.started.is_none() || others.settled
}

/// Whether one of them runs now.
pub fn is_there() -> bool {
    let now = crate::click_clock::now_ms();
    OTHERS.lock().unwrap().is_there(now)
}

pub fn last() -> Option<i64> {
    let now = crate::click_clock::now_ms();
    OTHERS.lock().unwrap().last(now)
}

pub fn too_long() -> bool {
    let now = crate::click_clock::now_ms();
    OTHERS.lock().unwrap().too_long(now)
}

/// The same for a window that finds no server but an old process: since when each was there.
#[derive(Default)]
pub struct Blocking(Vec<(u32, i64)>);

impl Blocking {
    /// Returns whether one of `found` has been there for too long.
    pub fn found(&mut self, now: i64, found: &[u32]) -> bool {
        self.0.retain(|(pid, _)| found.contains(pid));
        for pid in found {
            if !self.0.iter().any(|(known, _)| known == pid) {
                self.0.push((*pid, now));
            }
        }
        self.0.iter().any(|(_, since)| now - since > TOO_LONG)
    }
}

#[cfg(test)]
pub mod tests {
    use super::*;

    fn started() -> Others {
        let mut others = Others::default();
        others.start(10_000);
        assert_eq!(others.last(10_020), Some(10_020), "not known yet");
        others
    }

    #[test]
    fn a_normal_start_is_no_click() {
        let mut others = started();
        assert!(!others.searched(10_050, Some(vec![])));
        assert!(others.settled);
        assert_eq!(others.last(10_051), None);
    }

    #[test]
    fn an_old_process_that_is_just_ending_is_waited_for() {
        let mut others = started();
        assert!(others.searched(10_050, Some(vec![7])));
        assert!(others.searched(10_600, Some(vec![7])));
        assert!(!others.settled, "the window waits for the answer");
        assert!(!others.searched(10_900, Some(vec![])));
        assert_eq!(others.last(10_901), None);
    }

    #[test]
    fn a_second_server_counts_as_long_as_it_lives() {
        let mut others = started();
        assert!(others.searched(10_050, Some(vec![7])));
        for now in [11_000, 12_000, 60_000] {
            assert!(others.searched(now, Some(vec![7])));
            assert!(others.settled);
            assert_eq!(others.last(now + 900), Some(now));
            assert_eq!(others.too_long(now + 900), now == 60_000);
        }
        assert!(!others.searched(61_000, Some(vec![])));
        assert_eq!(others.last(61_000), Some(60_000), "then 5 seconds more");
        assert!(!others.too_long(65_001));
    }

    #[test]
    fn a_search_that_fails_counts_as_a_click_once() {
        let mut others = started();
        assert!(others.searched(10_050, None), "tried again");
        assert!(!others.searched(11_000, None));
        assert_eq!(others.last(90_000), Some(11_000));
        // It worked before, so the other one may still be there.
        let mut others = started();
        assert!(others.searched(11_000, Some(vec![7])));
        assert!(others.searched(12_000, None));
        assert_eq!(others.last(12_500), Some(12_000));
        assert!(!others.searched(13_000, Some(vec![])));
    }

    #[test]
    fn a_window_without_a_server_knows_how_long_an_old_process_is_there() {
        let mut blocking = Blocking::default();
        assert!(!blocking.found(1_000, &[7]));
        assert!(!blocking.found(31_000, &[7, 8]));
        assert!(blocking.found(31_001, &[7, 8]));
        assert!(!blocking.found(31_002, &[8]), "only the newer one is left");
        assert!(!blocking.found(90_000, &[7]), "gone in between");
    }

    #[test]
    fn processes_of_other_people_and_sessions_do_not_count() {
        // Mac: the user, hidden for a process of someone else.
        assert!(!elsewhere(Some(501), Some(501), true));
        assert!(elsewhere(Some(501), Some(502), true));
        assert!(elsewhere(Some(501), None, true));
        // Windows: the session.
        assert!(!elsewhere(Some(1), Some(1), false));
        assert!(elsewhere(Some(1), Some(2), false));
        assert!(elsewhere(Some(1), Some(0), false), "the service itself");
        assert!(!elsewhere(Some(1), None, false));
    }

    /// `launchd` belongs to root, like a process of another person: nothing but its path is shown.
    #[test]
    #[cfg(target_os = "macos")]
    fn a_mac_hides_the_details_of_other_people() {
        let mut sys = System::new();
        sys.refresh_processes();
        let process = sys.process(1usize.into()).unwrap();
        if !crate::platform::is_root() {
            assert!(process.user_id().is_none() && process.cmd().is_empty());
            let own = sys.process((std::process::id() as usize).into()).unwrap();
            assert!(elsewhere(own.user_id(), process.user_id(), true));
        }
    }

    #[test]
    fn which_processes_may_serve() {
        // Moved while it was open.
        let own = ["/a/Support".into(), "/moved/Support".into()];
        let serves = |path: &str, cmd: &[&str], windows_serve| {
            let cmd: Vec<_> = cmd.iter().map(|arg| arg.to_string()).collect();
            let name = path.rsplit('/').next().filter(|name| !name.is_empty());
            let name = name.unwrap_or("Support");
            may_serve(&own, Path::new(path), name, &cmd, windows_serve)
        };
        for windows_serve in [true, false] {
            assert!(serves("/a/Support", &["x", "--server"], windows_serve));
            assert!(serves(
                "/installed/support",
                &["x", "--server"],
                windows_serve
            ));
            assert!(serves("", &[], windows_serve), "hidden from us");
            for arg in ["--tray", "--service", "--cm", "--install", "--no-server"] {
                assert!(!serves("/a/Support", &["x", arg], windows_serve));
            }
            assert!(!serves("/downloads/Support", &["x"], windows_serve));
            assert_eq!(
                serves("/moved/Support", &["x"], windows_serve),
                windows_serve
            );
            assert!(!serves("/a/Other", &["x", "--server"], windows_serve));
        }
        for window in [&["x"][..], &["x", "--elevate"], &["x", "--run-as-system"]] {
            assert!(serves("/a/Support", window, true));
            assert!(
                !serves("/a/Support", window, false),
                "the installed service"
            );
        }
    }

    /// What is found without looking. So the other tests do not depend on what else runs on this
    /// computer. `None` looks.
    pub(super) static OLD_APP_IS: Mutex<Option<OldApp>> = Mutex::new(Some(OldApp::Gone));

    /// Forgets as well what was seen before. Set it back to [`OldApp::Gone`] at the end.
    pub fn old_app_is(is: OldApp) {
        *OLD_APP_IS.lock().unwrap() = Some(is);
        *OLD_APP_SEEN.lock().unwrap() = Seen::default();
    }

    #[test]
    fn the_old_app_counts_for_a_while_after_it_has_ended() {
        let start = Instant::now();
        let at = |ms| start + Duration::from_millis(ms);
        let mut seen = Seen::default();
        assert_eq!(seen.with(OldApp::Gone, at(0)), OldApp::Gone);
        for is in [OldApp::Runs, OldApp::Unknown] {
            let mut seen = Seen::default();
            assert_eq!(seen.with(is, at(0)), is);
            // Seen again, so the time starts anew.
            assert_eq!(seen.with(is, at(1_000)), is);
            assert_eq!(seen.with(OldApp::Gone, at(5_900)), is);
            assert_eq!(seen.with(OldApp::Gone, at(6_100)), OldApp::Gone);
            assert_eq!(seen.with(OldApp::Gone, at(6_200)), OldApp::Gone);
        }
        // The latest one explains it.
        let mut seen = Seen::default();
        seen.with(OldApp::Unknown, at(0));
        assert_eq!(seen.with(OldApp::Runs, at(10)), OldApp::Runs);
        assert_eq!(seen.with(OldApp::Gone, at(20)), OldApp::Runs);
    }

    #[test]
    fn the_old_app_is_known_by_its_program() {
        for old in [
            "/Applications/DeskInvolveSupport.app/Contents/MacOS/DeskInvolveSupport",
            "/x/deskinvolvesupport.exe",
            "/x/DeskInvolveSupport-1.0.0 (1).exe",
        ] {
            assert!(is_old_app(Path::new(old), "?"), "{old}");
        }
        for hidden in ["DeskInvolveSupport.exe", "DeskInvolveSuppo"] {
            assert!(is_old_app(Path::new(""), hidden), "{hidden}");
        }
        for other in [
            "/Applications/DeskInvolve.app/Contents/MacOS/DeskInvolve",
            "/x/DeskInvolveSupport/readme.exe",
            "/x/DeskInvolve.exe",
        ] {
            assert!(
                !is_old_app(Path::new(other), "DeskInvolveSupport"),
                "{other}"
            );
        }
        assert!(!is_old_app(Path::new(""), "DeskInvolve"));
        assert!(!is_old_app(Path::new(""), ""));
    }

    #[test]
    fn a_search_that_fails_is_not_a_no() {
        assert_eq!(OldApp::after(Some(vec![])), OldApp::Gone);
        assert_eq!(OldApp::after(Some(vec![7])), OldApp::Runs);
        assert_eq!(OldApp::after(None), OldApp::Unknown);
        assert_eq!(OldApp::Gone.refusal(), None);
        assert!(OldApp::Runs.refusal() != OldApp::Unknown.refusal());
        assert!(OldApp::Unknown.refusal().is_some());
    }

    /// With a real process of that name.
    #[test]
    fn a_running_old_app_is_found_until_it_has_ended() {
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        struct Back;
        impl Drop for Back {
            fn drop(&mut self) {
                old_app_is(OldApp::Gone);
            }
        }
        let _back = Back;
        old_app_is(OldApp::Gone);
        *OLD_APP_IS.lock().unwrap() = None;
        if old_app() != OldApp::Gone {
            println!("SKIPPED, NOT TESTED: the real DeskInvolveSupport runs on this computer");
            return;
        }
        let folder = std::env::temp_dir().join(format!("old-app-{}", std::process::id()));
        std::fs::create_dir_all(&folder).unwrap();
        let program = folder.join(if cfg!(windows) {
            "DeskInvolveSupport.exe"
        } else {
            "DeskInvolveSupport"
        });
        // The same file under another name. A Mac may report the first name of a link, and a copy
        // costs nothing there. A link fails when the temporary folder is on another disk.
        let own = std::env::current_exe().unwrap();
        if cfg!(target_os = "macos") || std::fs::hard_link(&own, &program).is_err() {
            std::fs::copy(&own, &program).unwrap();
        }
        let mut child = std::process::Command::new(&program)
            .arg("stays_when_started_by_the_next_test")
            .env(STAY, "1")
            .stdout(std::process::Stdio::null())
            .spawn()
            .unwrap();
        std::thread::sleep(Duration::from_millis(300));
        let start = std::time::Instant::now();
        let found = old_app();
        println!("the search took {:?}", start.elapsed());
        crate::click_clock::forget_clicks();
        let pressed = crate::ui_interface::person_pressed("test");
        child.kill().unwrap();
        child.wait().unwrap();
        std::fs::remove_dir_all(&folder).ok();
        assert_eq!(found, OldApp::Runs);
        assert!(!pressed);
        assert_eq!(look_for_old_app(), OldApp::Gone);
        assert_eq!(old_app(), OldApp::Runs, "seen a moment ago");
    }

    const STAY: &str = "DESKINVOLVE_TEST_STAY";

    #[test]
    fn stays_when_started_by_the_next_test() {
        if std::env::var(STAY).is_ok() {
            std::thread::sleep(Duration::from_secs(20));
        }
    }

    /// With real processes, as the server does it.
    #[test]
    fn a_real_start_alone_and_beside_another_process() {
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        let wait = || {
            let start = std::time::Instant::now();
            while !settled() {
                std::thread::sleep(Duration::from_millis(5));
            }
            start.elapsed().as_millis()
        };
        let second = || {
            std::process::Command::new(std::env::current_exe().unwrap())
                .arg("stays_when_started_by_the_next_test")
                .env(STAY, "1")
                .stdout(std::process::Stdio::null())
                .spawn()
                .unwrap()
        };
        watch();
        assert!(wait() < 900);
        assert_eq!(last(), None, "alone");

        // It ends while we wait.
        let mut child = second();
        std::thread::sleep(Duration::from_millis(300));
        let pid = child.id();
        assert_eq!(find(), Some(vec![pid]));
        watch();
        std::thread::sleep(Duration::from_millis(300));
        assert!(!settled());
        child.kill().unwrap();
        child.wait().unwrap();
        assert!(wait() < 900);
        assert_eq!(last(), None, "it was just ending");

        // It lives on.
        let mut child = second();
        std::thread::sleep(Duration::from_millis(300));
        watch();
        assert!(wait() >= 900);
        std::thread::sleep(Duration::from_millis(1_500));
        let ago = crate::click_clock::since_last_click();
        // It can let callers in, and does not ask us.
        crate::server::reset_role_lock();
        assert_eq!(
            crate::server::give_help(1),
            Err(crate::role_lock::No::SecondApp)
        );
        child.kill().unwrap();
        child.wait().unwrap();
        assert!(ago < 1_500, "{ago}");
        std::thread::sleep(Duration::from_millis(2_500));
        assert!(crate::click_clock::since_last_click() > ago);
        assert_eq!(find(), Some(vec![]));
        assert_eq!(
            crate::server::give_help(1),
            Err(crate::role_lock::No::Wait),
            "it could have let somebody in just before"
        );
        std::thread::sleep(Duration::from_millis(3_000));
        assert_eq!(crate::server::give_help(1), Ok(()));
        crate::server::gave_help(1);
        // Nothing of this for the other tests.
        *OTHERS.lock().unwrap() = Others::default();
    }

    /// Our socket was deleted, and a second process took its place before we listen again.
    #[test]
    #[cfg(not(windows))]
    fn a_server_that_listens_again_looks_for_others_again() {
        use crate::{role_lock::No, server::give_help};
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        // The listeners here never end, so they get names that no other test uses.
        let name = |new: String| {
            std::mem::replace(&mut *hbb_common::config::APP_NAME.write().unwrap(), new)
        };
        let before = name("ListensAgain1".into());
        crate::server::reset_role_lock();
        watch();
        while !settled() {
            std::thread::sleep(Duration::from_millis(5));
        }
        let mut second = std::process::Command::new(std::env::current_exe().unwrap())
            .arg("stays_when_started_by_the_next_test")
            .env(STAY, "1")
            .stdout(std::process::Stdio::null())
            .spawn()
            .unwrap();
        assert_eq!(give_help(1), Ok(()), "nobody has looked again");
        std::thread::spawn(crate::server::listen_again);
        std::thread::sleep(Duration::from_millis(500));
        assert_eq!(give_help(1), Err(No::Starting));
        for _ in 0..8 {
            std::thread::sleep(Duration::from_secs(1));
            assert!(give_help(1).is_err());
        }
        assert_eq!(give_help(1), Err(No::SecondApp));
        second.kill().unwrap();
        second.wait().unwrap();
        *OTHERS.lock().unwrap() = Others::default();

        // Whoever comes only when the listener is ready waits as long as with a new server.
        name("ListensAgain2".into());
        crate::server::reset_role_lock();
        std::thread::spawn(|| crate::ipc::start(""));
        std::thread::sleep(Duration::from_millis(500));
        assert_eq!(give_help(1), Err(No::Starting));
        name(before);
        crate::server::reset_role_lock();
    }
}
