//! What DeskInvolve may do. These answers cannot be changed by a file, a setting, the exe's name or
//! the command line. Which direction is possible at the moment is decided by [`reachable`] and by
//! `role_lock`.

use hbb_common::{
    bail,
    brand::SERVER,
    config::RELAY_PORT,
    socket_client::check_port,
    tokio,
    ResultType,
};
use base::message_proto::{login_request, LoginRequest};
use std::{
    sync::Mutex,
    time::{Duration, Instant},
};

pub const NOT_A_COMPUTER_ID: &str =
    "Please enter the ID shown in DeskInvolve on the other computer. It is a number.";

pub const NAME_NOT_ALLOWED: &str =
    "Please use your own name in DeskInvolve. Names that look like a company or this app are not accepted.";
/// Longest name shown for a caller.
const MAX_NAME: usize = 40;
/// Most accents and vowel signs on one letter.
const MAX_MARKS: usize = 4;

/// Shown to a caller who wanted something that needs an answer here.
pub const NOBODY_ACCEPTED: &str = "Nobody at the other computer accepted.";
/// Shown to a caller while the other computer itself is connected to one.
pub const NOT_NOW: &str =
    "The other computer cannot be reached right now. Please try again in a few seconds.";
/// How long the question for the camera, a terminal or a tunnel stays open.
pub const ACCEPT_LIMIT: Duration = Duration::from_secs(60);

/// How long "Get help" counts as open after its screen last said so. It says so every second, so
/// this covers a busy computer; and a program that was quit, killed or hangs is noticed without its
/// help, with its sessions over within ten seconds.
const OPEN_LEASE: Duration = Duration::from_secs(8);
/// How long "Get help" stays closed after a session: clicks and keys of the caller may still be on
/// their way.
const QUIET_AFTER_SESSION: Duration = Duration::from_secs(5);

/// Whether "Get help" is open. In memory only: after a restart of the service or the computer it
/// counts as closed.
#[derive(Default)]
struct Lease {
    /// When the "Get help" screen last said that it is open. `None` after it said that it is not.
    said: Option<Instant>,
    asked: Option<Instant>,
    /// It got new time without saying anything. Only once, until it speaks again.
    renewed: bool,
}

impl Lease {
    /// While the computer slept, the window could not say that it is open. Something asks here
    /// every second, so a long pause was sleep, or this process itself was held up: the window gets
    /// its full time again if it counted as open before. On Windows the clock runs on during sleep.
    fn is_open(&mut self, now: Instant) -> bool {
        let open_at = |said: Option<Instant>, at: Instant| {
            said.map_or(false, |said| at.saturating_duration_since(said) < OPEN_LEASE)
        };
        if let Some(before) = self.asked.replace(now) {
            let held_up = now.saturating_duration_since(before) > OPEN_LEASE / 2;
            if held_up && !self.renewed && open_at(self.said, before) {
                self.said = Some(now);
                self.renewed = true;
            }
        }
        open_at(self.said, now)
    }
}

lazy_static::lazy_static! {
    static ref LEASE: Mutex<Lease> = Default::default();
    /// How many connections from windows last said that they are open.
    static ref OPEN_WINDOWS: Mutex<usize> = Default::default();
    /// When the last session on this computer ended.
    static ref LAST_SESSION_END: Mutex<Option<Instant>> = Default::default();
}

/// The "Get help" screen says every second whether it is open. During a session and shortly after
/// it cannot open: a caller must not be able to open the door for the next one. Decided under the
/// lock that also lets callers in, so no session can start in between.
#[cfg(not(target_os = "ios"))]
pub fn app_window(open: bool) {
    let conns = crate::server::AUTHED_CONNS.lock().unwrap();
    app_window_at(open, !conns.is_empty(), Instant::now());
}

fn app_window_at(open: bool, in_session: bool, now: Instant) {
    let quiet = LAST_SESSION_END.lock().unwrap().map_or(true, |end| {
        now.saturating_duration_since(end) >= QUIET_AFTER_SESSION
    });
    let mut lease = LEASE.lock().unwrap();
    // One that is open stays open during its own session.
    let may_open = lease.is_open(now) || (!in_session && quiet);
    lease.said = (open && may_open).then_some(now);
    lease.renewed = false;
}

/// A connection to this server, perhaps from a window with "Get help". When it ends, the window was
/// quit without a last word: nobody is there any more, unless another window is open.
#[cfg(not(target_os = "ios"))]
#[derive(Default)]
pub struct WindowConnection {
    open: bool,
    /// When the old Support app was looked for and not found.
    without_old_app: Option<Instant>,
}

#[cfg(not(target_os = "ios"))]
impl WindowConnection {
    pub fn said(&mut self, open: bool) {
        let open = open && !self.beside_old_app(Instant::now());
        // Held until the end, so that the end of an old window cannot overtake this.
        let mut windows = OPEN_WINDOWS.lock().unwrap();
        *windows = *windows + open as usize - self.open as usize;
        self.open = open;
        app_window(open);
    }

    /// "Get help" does not open beside the old Support app: Accept would be refused, and the person
    /// should learn that before somebody waits. It opens by itself once the old app is gone,
    /// because the window says every second that it is open. The screen says why (`old-app`).
    ///
    /// Known limit: an old app that is started during a session does not end that session.
    fn beside_old_app(&mut self, now: Instant) -> bool {
        if !crate::server::AUTHED_CONNS.lock().unwrap().is_empty() {
            return false;
        }
        let known = |at: Instant| now.saturating_duration_since(at) < LOOK_FOR_OLD_APP;
        if self.without_old_app.map_or(false, known) {
            return false;
        }
        let runs = old_app_runs();
        self.without_old_app = (!runs).then_some(now);
        runs
    }
}

/// How often it is looked for while "Get help" is open. A login looks as well.
#[cfg(not(target_os = "ios"))]
const LOOK_FOR_OLD_APP: Duration = Duration::from_secs(3);

/// Also when that cannot be found out.
fn old_app_runs() -> bool {
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    return crate::other_servers::old_app().refusal().is_some();
    #[cfg(any(target_os = "android", target_os = "ios"))]
    false
}

#[cfg(not(target_os = "ios"))]
impl Drop for WindowConnection {
    fn drop(&mut self) {
        if !self.open {
            return;
        }
        let mut windows = OPEN_WINDOWS.lock().unwrap();
        *windows -= 1;
        if *windows == 0 {
            app_window(false);
        }
    }
}

/// Called under the lock of `AUTHED_CONNS` when the last session has gone from it.
pub fn last_session_ended() {
    *LAST_SESSION_END.lock().unwrap() = Some(Instant::now());
}

/// Whether the person here is on "Get help". Without it only the permanent password lets anyone
/// in: no question is shown and the one-time password does not work.
pub fn help_is_open() -> bool {
    window_is_open(Instant::now())
}

/// Whether somebody may come in by a question or the one-time password at this moment. For a login:
/// looks for the old Support app, but not more than once a second, however many callers knock.
pub async fn help_takes_callers() -> bool {
    const SHARED: Duration = Duration::from_secs(1);
    lazy_static::lazy_static! {
        /// When it was looked for, and whether it ran.
        static ref LOOKED: tokio::sync::Mutex<Option<(Instant, bool)>> = Default::default();
    }
    if !help_is_open() {
        return false;
    }
    let mut looked = LOOKED.lock().await;
    let runs = match *looked {
        Some((at, runs)) if at.elapsed() < SHARED => runs,
        _ => {
            // Without an answer nobody comes in.
            let runs = tokio::task::spawn_blocking(old_app_runs).await.unwrap_or(true);
            *looked = Some((Instant::now(), runs));
            runs
        }
    };
    !runs
}

fn window_is_open(now: Instant) -> bool {
    LEASE.lock().unwrap().is_open(now)
}

/// Whether anyone may connect to this computer now. Our screens tell people to close the app when
/// a call feels wrong, so closing it has to end sessions and keep everyone out, also when the
/// installed service runs on. Permanent access is the one exception, and the screens say so.
pub fn reachable() -> bool {
    reachable_at(Instant::now())
}

/// Whether a permanent password in the settings counts in this process. On Windows permanent
/// access belongs to the installed service, which runs as SYSTEM and has its own settings. A
/// password in the settings of a user is an old copy: the portable app must not open the computer
/// with it.
pub fn permanent_access_works_here() -> bool {
    #[cfg(test)]
    return tests::PERMANENT_ACCESS_WORKS_HERE.load(std::sync::atomic::Ordering::SeqCst);
    #[cfg(all(windows, not(test)))]
    {
        lazy_static::lazy_static! {
            static ref IS_SYSTEM: bool = crate::platform::is_root();
        }
        return *IS_SYSTEM;
    }
    #[cfg(all(not(windows), not(test)))]
    true
}

/// Which settings decide about permanent access on this computer.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum PermanentAccessIn {
    ThisProcess,
    /// Those of the installed service, which this process cannot read or change. It answers only
    /// because the service does not run, so it must not say "off".
    TheService,
    /// Nothing is installed, so there is no permanent access.
    Nothing,
}

impl PermanentAccessIn {
    fn find(works_here: bool, installed: impl FnOnce() -> bool) -> Self {
        if works_here {
            Self::ThisProcess
        } else if installed() {
            Self::TheService
        } else {
            Self::Nothing
        }
    }

    pub fn now() -> Self {
        Self::find(permanent_access_works_here(), || {
            #[cfg(test)]
            return tests::INSTALLED.load(std::sync::atomic::Ordering::SeqCst);
            #[cfg(all(windows, not(test)))]
            return crate::platform::is_installed();
            #[cfg(all(not(windows), not(test)))]
            false
        })
    }

    /// Whether it is on; `None` when only the service knows.
    pub fn is_on(self, has_password: impl FnOnce() -> bool) -> Option<bool> {
        match self {
            Self::ThisProcess => Some(has_password()),
            Self::TheService => None,
            Self::Nothing => Some(false),
        }
    }

    pub fn can_turn(self, on: bool) -> bool {
        match self {
            Self::ThisProcess => true,
            Self::TheService => false,
            Self::Nothing => !on,
        }
    }
}

fn has_permanent_access() -> bool {
    permanent_access_works_here() && hbb_common::config::Config::has_local_permanent_password()
}

fn reachable_at(now: Instant) -> bool {
    use hbb_common::config::Config;
    !config_is_on("stop-service")
        // Never with an invented ID and keys, see `Config::is_unreadable`.
        && !Config::is_unreadable()
        && (window_is_open(now) || has_permanent_access())
}

/// What the screens get instead of a connection state while the settings cannot be read. The ID is
/// invented then, so they show neither it nor "check your internet".
const SETTINGS_UNREADABLE: i64 = -2;

pub fn online_state() -> i64 {
    use hbb_common::config;
    if config::Config::is_unreadable() {
        SETTINGS_UNREADABLE
    } else {
        config::get_online_state()
    }
}

fn config_is_on(option: &str) -> bool {
    hbb_common::config::Config::get_option(option) == "Y"
}

/// Permissions of the controlled side that nothing can switch on. Remote printing does not exist
/// in this app. Also not:
/// * privacy mode and blocked input would take away the person's view of the session and the
///   Disconnect button;
/// * outside Windows, "audio" is the microphone.
pub fn never_allowed(option: &str) -> bool {
    use base::config::keys;
    if option == keys::OPTION_ENABLE_REMOTE_PRINTER {
        return true;
    }
    option == keys::OPTION_ENABLE_PRIVACY_MODE
        || option == keys::OPTION_ENABLE_BLOCK_INPUT
        || (option == keys::OPTION_ENABLE_AUDIO && !cfg!(windows))
}

/// The camera, a terminal and a tunnel into the network always need a new Accept from the person
/// here, also with the one-time password and with permanent access.
pub fn needs_accept(login: &LoginRequest) -> bool {
    use login_request::Union::*;
    matches!(
        login.union,
        Some(ViewCamera(_)) | Some(Terminal(_)) | Some(PortForward(_))
    )
}

/// What a caller says about themselves, made safe to show: one line, no invisible or
/// direction-changing characters, at most [`MAX_NAME`] letters. `None` when it pretends to be
/// Webinvolve or this app, also with look-alike letters.
pub fn caller_name(name: &str) -> Option<String> {
    if pretends_to_be_us(name) {
        return None;
    }
    let shown: String = name
        .chars()
        .map(|c| if c.is_whitespace() { ' ' } else { c })
        .filter(|c| !invisible(*c))
        .collect();
    // Piled-up accents would cover the lines around the name. Hindi needs up to three.
    let mut marks = 0;
    let shown: String = shown
        .chars()
        .filter(|c| {
            let mark = unicode_normalization::char::is_combining_mark(*c);
            marks = if mark { marks + 1 } else { 0 };
            marks <= MAX_MARKS
        })
        .collect();
    let shown = shown.split(' ').filter(|x| !x.is_empty()).collect::<Vec<_>>();
    let shown = shown.join(" ");
    if shown.chars().count() <= MAX_NAME {
        return Some(shown);
    }
    let cut: String = shown.chars().take(MAX_NAME - 1).collect();
    Some(format!("{}…", cut.trim_end()))
}

/// What a caller says about themselves, made safe to show before anyone has accepted: plain text
/// only. False when it may not be shown at all.
pub fn clean_caller(login: &mut LoginRequest) -> bool {
    // The ID is not proven either, so it may only look like one.
    let Some(name) = caller_name(&login.my_name).filter(|_| plausible_id(&login.my_id)) else {
        return false;
    };
    login.my_name = name;
    // A picture could show our logo, make us fetch an address, or attack the decoder.
    login.avatar.clear();
    true
}

/// A caller's own ID: nothing proves it, so it may at least not carry a message.
pub fn plausible_id(id: &str) -> bool {
    id.len() <= 64
        && id
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"-_.@:/".contains(&b))
        && !pretends_to_be_us(id)
}

/// Controls, zero-width and bidirectional characters, variation selectors, private use, tags.
/// The joiners U+200C and U+200D go too: Indian names stay readable without them.
fn invisible(c: char) -> bool {
    c.is_control()
        || matches!(c as u32,
            0xAD | 0x34F | 0x61C | 0x115F..=0x1160 | 0x17B4..=0x17B5 | 0x180B..=0x180F
            | 0x200B..=0x200F | 0x2028..=0x202E | 0x2060..=0x206F | 0x3164 | 0xE000..=0xF8FF
            | 0xFE00..=0xFE0F | 0xFEFF | 0xFFA0 | 0xFFF0..=0xFFFF | 0xE0000..=0x10FFFF)
}

fn pretends_to_be_us(name: &str) -> bool {
    use unicode_normalization::{char::is_combining_mark, UnicodeNormalization};
    // NFKD turns full-width, bold, circled and accented letters into plain ones.
    let plain: String = name
        .nfkd()
        .flat_map(|c| c.to_lowercase())
        .filter(|c| !invisible(*c))
        .collect();
    let latin: String = plain
        .chars()
        .filter(|c| !is_combining_mark(*c))
        .map(look_alike)
        .filter(|c| c.is_ascii_alphanumeric())
        .collect::<String>()
        .replace("vv", "w");
    // Hindi spellings, without the signs people write differently.
    let hindi: String = plain
        .chars()
        .filter(|c| c.is_alphabetic() && !is_combining_mark(*c))
        .collect();
    ["webinvolve", "deskinvolve", "rustdesk"].iter().any(|us| {
        latin.contains(&us.chars().map(look_alike).collect::<String>())
    }) || ["वबनवलव", "वबइनवलव", "डसकनवलव", "डसकइनवलव", "रसटडसक"]
        .iter()
        .any(|us| hindi.contains(us))
}

/// Letters and digits that look the same become one letter. Lower case only.
fn look_alike(c: char) -> char {
    match c {
        '1' | 'l' | 'i' | '|' | '!' | 'ı' | 'і' | 'ӏ' | 'ι' | 'ɪ' | 'ł' | 'ǀ' | 'ⅼ' | 'ⅰ' => 'i',
        '0' | 'о' | 'ο' | 'ᴏ' | 'օ' | 'ø' | 'ဝ' | '०' => 'o',
        '3' | 'е' | 'ε' | 'є' | 'ᴇ' | 'ҽ' | 'ɛ' | 'ә' | 'ə' => 'e',
        '5' | '$' | 'ѕ' | 'ꜱ' => 's',
        '8' | 'ь' | 'в' | 'β' | 'ʙ' | 'б' | 'ƅ' => 'b',
        '7' | 'т' | 'τ' | 'ᴛ' | '+' => 't',
        '4' | '@' | 'а' | 'α' | 'ᴀ' => 'a',
        'ѡ' | 'ԝ' | 'ω' | 'ᴡ' | 'ш' | 'ɯ' => 'w',
        'п' | 'и' | 'η' | 'ɴ' | 'ո' | 'н' => 'n',
        'ν' | 'ѵ' | 'ᴠ' | 'υ' => 'v',
        'ԁ' | 'ᴅ' | 'đ' | 'ɗ' => 'd',
        'к' | 'κ' | 'ᴋ' => 'k',
        'г' | 'ʀ' => 'r',
        'ս' | 'ᴜ' | 'μ' => 'u',
        c => c,
    }
}

/// The relay to use, always our own. The other computer names one too, and must not be able to
/// send this one to an address of its choice. An empty name means ours.
pub fn own_relay(named: &str) -> ResultType<String> {
    let ours = check_port(SERVER, RELAY_PORT);
    if !named.is_empty() && !check_port(named, RELAY_PORT).eq_ignore_ascii_case(&ours) {
        bail!("The other computer named a relay that is not ours");
    }
    Ok(ours)
}

/// The digits of a computer's ID, or `None` for anything else. Spaces are fine because the ID
/// is shown in groups.
pub fn computer_id(text: &str) -> Option<String> {
    let id: String = text.chars().filter(|c| *c != ' ').collect();
    let ok = (6..=12).contains(&id.len()) && id.bytes().all(|b| b.is_ascii_digit());
    ok.then(|| id)
}

/// The ID in a `deskinvolve://` link: `deskinvolve://123456789` or
/// `deskinvolve://connect/123456789`. Anything more (a password, a server, an option) makes the
/// whole link invalid.
pub fn link_computer_id(link: &str) -> Option<String> {
    let rest = link.strip_prefix("deskinvolve://")?;
    let rest = rest.strip_prefix("connect/").unwrap_or(rest);
    let rest = rest.strip_suffix('/').unwrap_or(rest);
    if rest.contains(' ') {
        return None;
    }
    computer_id(rest)
}

/// `--connect` is not here, see [`command_line_allowed`].
const COMMANDS: &[&str] = &[
    // To install, remove and start the app, and to ask for its version.
    "--version",
    "--build-date",
    "--noinstall",
    "--install",
    "--silent-install",
    "--after-install",
    "--before-uninstall",
    "--uninstall",
    "--remove",
    "--check-hwcodec-config",
    "-gtk-sudo",
    // The parts that let this computer be controlled.
    "--server",
    "--service",
    "--install-service",
    "--uninstall-service",
    "--import-config",
    "--forget-permanent-access",
    "--tray",
    "--cm",
    "--whiteboard",
    "--terminal-helper",
    "--portable-service",
    "--get-id",
    "--elevate",
    "--run-as-system",
    "--no-server",
];

/// Decides about a whole command line (without the program's own name). From outside, one thing can
/// be opened: a question whether to connect to an ID. Upstream's `--password`,
/// `--config`, `--option`, `--set-id`, `--assign`, `--deploy` and `--update` are in no list:
/// they would allow shared passwords, another server or upstream's updater.
pub fn command_line_allowed(args: &[String]) -> bool {
    // `core_main` looks for this one anywhere in the line.
    if let Some(at) = args.iter().position(|arg| arg == "--connect") {
        // The portable app puts its own argument first.
        let alone = at == 0 || (at == 1 && args[0] == "--noinstall");
        return alone && args.len() == at + 2 && computer_id(&args[at + 1]).is_some();
    }
    let Some(first) = args.first() else {
        return true;
    };
    if link_computer_id(first).is_some() {
        return args.len() == 1;
    }
    COMMANDS.contains(&first.as_str()) || first.starts_with("--portable-service-shmem-name=")
}

#[cfg(test)]
pub mod tests {
    use super::*;
    use std::sync::atomic::{AtomicBool, Ordering};

    pub static PERMANENT_ACCESS_WORKS_HERE: AtomicBool = AtomicBool::new(true);
    pub static INSTALLED: AtomicBool = AtomicBool::new(false);

    /// Opens "Get help" whatever happened in the test before.
    pub fn open_help() {
        *LAST_SESSION_END.lock().unwrap() = None;
        *LEASE.lock().unwrap() = Lease {
            said: Some(Instant::now()),
            ..Default::default()
        };
    }

    #[test]
    fn rule_4_get_help_cannot_open_during_a_session_or_shortly_after() {
        crate::click_clock::alone();
        let start = Instant::now();
        let at = |ms| start + Duration::from_millis(ms);
        let closed = || {
            *LEASE.lock().unwrap() = Default::default();
            *LAST_SESSION_END.lock().unwrap() = None;
        };
        closed();
        app_window_at(true, true, at(0));
        assert!(!window_is_open(at(0)), "during a session");
        *LAST_SESSION_END.lock().unwrap() = Some(at(1_000));
        for ms in [1_000, 3_000, 5_999] {
            app_window_at(true, false, at(ms));
            assert!(!window_is_open(at(ms)), "{ms} ms");
        }
        app_window_at(true, false, at(6_000));
        assert!(window_is_open(at(6_000)));
        // Open before the session: it stays open during it and after it.
        for s in 7..30 {
            app_window_at(true, s < 20, at(s * 1_000));
            assert!(window_is_open(at(s * 1_000)));
            if s == 20 {
                *LAST_SESSION_END.lock().unwrap() = Some(at(20_000));
            }
        }
        // Closed during a session, or silent for too long: it does not come back.
        app_window_at(false, true, at(30_000));
        app_window_at(true, true, at(30_001));
        assert!(!window_is_open(at(30_001)));
        closed();
        app_window_at(true, false, at(40_000));
        for s in 41..48 {
            assert!(window_is_open(at(s * 1_000)));
        }
        app_window_at(true, true, at(48_000));
        assert!(!window_is_open(at(48_000)));
        closed();
    }

    /// With the real server side, as after Quit of the window beside an installed service.
    #[tokio::test(flavor = "multi_thread")]
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    async fn get_help_opens_by_itself_once_the_old_app_is_gone() {
        use crate::other_servers::{tests::old_app_is, OldApp};
        crate::click_clock::alone();
        *LEASE.lock().unwrap() = Default::default();
        *LAST_SESSION_END.lock().unwrap() = None;
        let mut window = WindowConnection::default();
        // What an earlier login was told no longer counts.
        let later = || tokio::time::sleep(Duration::from_millis(1_050));
        later().await;
        for is in [OldApp::Runs, OldApp::Unknown] {
            old_app_is(is);
            window.said(true);
            assert!(!help_is_open() && !help_takes_callers().await, "{is:?}");
        }
        old_app_is(OldApp::Gone);
        window.said(true);
        assert!(help_is_open() && help_takes_callers().await);
        // It starts while nobody is connected. A login sees it after a second, the window soon.
        old_app_is(OldApp::Runs);
        assert!(help_takes_callers().await, "not looked for at every login");
        later().await;
        assert!(!help_takes_callers().await);
        window.said(true);
        assert!(help_is_open(), "not looked for every second");
        let now = Instant::now();
        assert!(!window.beside_old_app(now + LOOK_FOR_OLD_APP / 2));
        assert!(window.beside_old_app(now + LOOK_FOR_OLD_APP));
        window.said(true);
        assert!(!help_is_open());
        old_app_is(OldApp::Gone);
        later().await;
        drop(window);
    }

    #[tokio::test(flavor = "multi_thread")]
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    async fn rule_2_a_window_that_was_quit_is_closed_at_once() {
        use crate::ipc::{connect, new_listener, start_with_listener, Data};
        crate::click_clock::alone();
        crate::trusted_devices::tests::initialize_config();
        *LEASE.lock().unwrap() = Default::default();
        *LAST_SESSION_END.lock().unwrap() = None;
        let incoming = new_listener("").await.unwrap();
        let server = tokio::spawn(start_with_listener("", incoming));
        let becomes = |open| async move {
            let start = Instant::now();
            while help_is_open() != open {
                assert!(start.elapsed() < Duration::from_secs(1), "{open}");
                tokio::time::sleep(Duration::from_millis(10)).await;
            }
        };
        let stays_open = || async {
            tokio::time::sleep(Duration::from_millis(300)).await;
            assert!(help_is_open());
        };
        let mut old = connect(1_000, "").await.unwrap();
        old.send(&Data::AppWindow(true)).await.unwrap();
        becomes(true).await;
        // One that never said anything, like the tray.
        drop(connect(1_000, "").await.unwrap());
        stays_open().await;
        // The old one ends after the next one has opened.
        let mut new = connect(1_000, "").await.unwrap();
        for _ in 0..3 {
            new.send(&Data::AppWindow(true)).await.unwrap();
        }
        stays_open().await;
        drop(old);
        stays_open().await;
        drop(new);
        becomes(false).await;
        // Closed as usual before it was quit.
        let mut last = connect(1_000, "").await.unwrap();
        last.send(&Data::AppWindow(true)).await.unwrap();
        becomes(true).await;
        last.send(&Data::AppWindow(false)).await.unwrap();
        becomes(false).await;
        drop(last);
        tokio::time::sleep(Duration::from_millis(100)).await;
        assert_eq!(*OPEN_WINDOWS.lock().unwrap(), 0);
        server.abort();
    }

    #[test]
    fn only_the_service_knows_about_its_permanent_access() {
        let find = |works_here, installed| PermanentAccessIn::find(works_here, || installed);
        for installed in [false, true] {
            let here = find(true, installed);
            assert_eq!(here, PermanentAccessIn::ThisProcess);
            assert_eq!(here.is_on(|| true), Some(true));
            assert_eq!(here.is_on(|| false), Some(false));
            assert!(here.can_turn(true) && here.can_turn(false));
        }
        // Installed, but the service does not run and the window answers.
        let service = find(false, true);
        assert_eq!(service, PermanentAccessIn::TheService);
        assert_eq!(service.is_on(|| false), None);
        assert_eq!(service.is_on(|| true), None);
        assert!(!service.can_turn(true) && !service.can_turn(false));
        // The portable app on a computer without an installation.
        let nothing = find(false, false);
        assert_eq!(nothing, PermanentAccessIn::Nothing);
        assert_eq!(nothing.is_on(|| true), Some(false));
        assert!(!nothing.can_turn(true) && nothing.can_turn(false));
    }

    #[test]
    fn waking_up_gives_the_window_its_time_again() {
        crate::click_clock::alone();
        let start = Instant::now();
        let at = |s| start + Duration::from_secs(s);
        let open_since = |s| {
            *LEASE.lock().unwrap() = Lease {
                said: Some(at(s)),
                asked: Some(at(s)),
                renewed: false,
            }
        };
        let silent = |from, to| (from..to).for_each(|s| assert!(window_is_open(at(s)), "{s}"));
        *LAST_SESSION_END.lock().unwrap() = None;
        open_since(0);
        silent(3600, 3608);
        assert!(!window_is_open(at(3608)), "it has to speak again");
        // The screen speaks before anything else asks, during its own session.
        open_since(0);
        app_window_at(true, true, at(3600));
        silent(3601, 3608);
        assert!(!window_is_open(at(3608)));
        // It says "closed" first, and that is not forgotten.
        open_since(0);
        app_window_at(false, true, at(3600));
        assert!(!window_is_open(at(3600)));
        // Asked every second as usual: no extra time.
        open_since(0);
        silent(1, 8);
        assert!(!window_is_open(at(8)));
        assert!(!window_is_open(at(3600)));
        // A busy computer asks only every five seconds: a silent window still closes.
        open_since(0);
        assert!(window_is_open(at(5)) && window_is_open(at(10)));
        assert!(!window_is_open(at(15)));
        // It spoke again, so the next sleep counts as before.
        open_since(0);
        assert!(window_is_open(at(3600)));
        app_window_at(true, false, at(3601));
        assert!(window_is_open(at(7200)));
        assert!(!window_is_open(at(7208)));
        // Closed before the sleep, by the person or by silence: stays closed.
        open_since(0);
        app_window_at(false, false, at(1));
        assert!(!window_is_open(at(3600)));
        *LEASE.lock().unwrap() = Default::default();
    }

    /// The msi, the install scripts and the service start our own program with these.
    #[test]
    #[cfg(windows)]
    fn commands_of_the_installers_are_allowed() {
        let command = hbb_common::regex::Regex::new(
            r#"(?:ExeCommand="|\.exe\\*"? |exe(?:_path)?\}[\\"]* |[\\]"\{\}[\\]*" )(--[a-z][a-z_-]+)"#,
        )
        .unwrap();
        let mut seen = std::collections::BTreeSet::new();
        for source in [
            include_str!("platform/windows.rs"),
            include_str!("../res/msi/CustomActions/CustomActions.cpp"),
            include_str!("../res/msi/Package/Components/RustDesk.wxs"),
            include_str!("../res/msi/Package/Fragments/CustomActions.wxs"),
            include_str!("../res/msi/Package/Fragments/ShortcutProperties.wxs"),
        ] {
            seen.extend(command.captures_iter(source).map(|c| c[1].to_owned()));
        }
        // The runner answers this one itself, before anything of ours.
        assert!(seen.remove("--service-control"));
        // Recordings and the remote printer: the app has neither.
        for refused in ["--play", "--install-remote-printer"] {
            seen.remove(refused);
            assert!(!command_line_allowed(&args(refused)), "{refused}");
        }
        // They would change a real RustDesk on the same computer: we install none of these.
        for refused in ["--uninstall-cert", "--uninstall-amyuni-idd", "--uninstall-remote-printer"] {
            assert!(!seen.contains(refused), "{refused}");
            assert!(!command_line_allowed(&args(refused)), "{refused}");
        }
        for known in ["--forget-permanent-access", "--service", "--import-config", "--uninstall", "--tray"] {
            assert!(seen.contains(known), "{known} is not found any more: {seen:?}");
        }
        for command in &seen {
            assert!(command_line_allowed(&[command.clone()]), "{command}");
        }
    }

    fn args(line: &str) -> Vec<String> {
        line.split_whitespace().map(|x| x.to_owned()).collect()
    }

    #[test]
    fn a_caller_brings_plain_text_and_no_picture() {
        for avatar in [
            "http://192.0.2.1/a.png",
            "https://example.com/a.png",
            "data:image/png;base64,AAAA",
            "file:///etc/hosts",
        ] {
            let mut login = LoginRequest::new();
            login.my_id = "123456789".to_owned();
            login.my_name = "Ravi\u{202e} \n Kumar".to_owned();
            login.avatar = avatar.to_owned();
            assert!(clean_caller(&mut login));
            assert_eq!(login.my_name, "Ravi Kumar");
            assert!(login.avatar.is_empty());
        }
        let mut login = LoginRequest::new();
        login.my_name = "Ravi".to_owned();
        login.my_id = "<img src=http://192.0.2.1>".to_owned();
        assert!(!clean_caller(&mut login));
    }

    #[test]
    fn only_our_relay_is_used() {
        for ours in [
            "",
            "connect.webinvolve.com",
            "connect.webinvolve.com:21117",
            "Connect.Webinvolve.com:21117",
        ] {
            assert_eq!(own_relay(ours).unwrap(), "connect.webinvolve.com:21117");
        }
        for foreign in [
            "192.0.2.1",
            "192.0.2.1:21117",
            "[2001:db8::1]:21117",
            "relay.example.com:21117",
            "connect.webinvolve.com:22",
            "connect.webinvolve.com.example.com",
            "connect.webinvolve.com@example.com:21117",
            "ws://connect.webinvolve.com:21117",
            " ",
        ] {
            assert!(own_relay(foreign).is_err(), "{foreign}");
        }
    }

    #[test]
    fn only_numbers_are_computer_ids() {
        assert_eq!(computer_id("123 456 789").as_deref(), Some("123456789"));
        for bad in [
            "",
            "12345",
            "1234567890123",
            "abc123456",
            "123456789@evil.example",
            "123456789/r",
            "192.168.1.5",
            "evil.example:21118",
            "::1",
            "١٢٣٤٥٦٧٨٩",
            "123456789\n",
        ] {
            assert_eq!(computer_id(bad), None, "{bad:?}");
        }
    }

    #[test]
    fn links_carry_an_id_and_nothing_else() {
        for good in [
            "deskinvolve://123456789",
            "deskinvolve://connect/123456789",
            "deskinvolve://connect/123456789/",
        ] {
            assert_eq!(link_computer_id(good).as_deref(), Some("123456789"), "{good}");
        }
        for bad in [
            "deskinvolve://connect/123456789?password=x",
            "deskinvolve://connect/123456789@evil.example?key=x",
            "deskinvolve://config/abc",
            "deskinvolve://password/abc",
            "deskinvolve://file-transfer/123456789",
            "rustdesk://123456789",
            "deskinvolvesupport://123456789",
            "deskinvolve://",
        ] {
            assert_eq!(link_computer_id(bad), None, "{bad}");
        }
    }

    #[test]
    fn only_an_open_window_or_permanent_access_lets_anyone_in() {
        crate::click_clock::alone();
        use hbb_common::config::Config;
        Config::set_permanent_password("");
        // Started, but no window yet.
        app_window(false);
        assert!(!reachable());
        *LAST_SESSION_END.lock().unwrap() = None;
        app_window(true);
        assert!(reachable());
        // Closed by the person.
        app_window(false);
        assert!(!reachable());
        // Quit or killed: nothing is said any more.
        app_window(true);
        let now = Instant::now();
        for s in 1..8 {
            assert!(reachable_at(now + Duration::from_secs(s)));
        }
        assert!(!reachable_at(now + Duration::from_secs(8)));
        *LEASE.lock().unwrap() = Default::default();
        app_window(false);
        assert!(Config::set_permanent_password(
            &hbb_common::brand::generate_permanent_password()
        ));
        assert!(reachable());
        // An old copy in the settings of a user does not open the portable app.
        PERMANENT_ACCESS_WORKS_HERE.store(false, Ordering::SeqCst);
        assert!(!reachable());
        PERMANENT_ACCESS_WORKS_HERE.store(true, Ordering::SeqCst);
        Config::set_option("stop-service".into(), "Y".into());
        assert!(!reachable());
        Config::set_option("stop-service".into(), "".into());
        Config::set_permanent_password("");
    }

    #[test]
    fn rule_14_camera_terminal_and_tunnel_always_ask() {
        let login = |union| LoginRequest {
            union,
            ..Default::default()
        };
        for asks in [
            login_request::Union::ViewCamera(Default::default()),
            login_request::Union::Terminal(Default::default()),
            login_request::Union::PortForward(Default::default()),
        ] {
            assert!(needs_accept(&login(Some(asks))));
        }
        let files = login_request::Union::FileTransfer(Default::default());
        assert!(!needs_accept(&login(Some(files))));
        assert!(!needs_accept(&login(None)));
    }

    #[test]
    fn callers_cannot_call_themselves_webinvolve() {
        for bad in [
            "Webinvolve",
            "WEB INVOLVE support",
            "w.e.b-i_n_v_o_l_v_e",
            "Wеbinvоlvе",                 // Cyrillic е and о
            "Web1nv0lve",
            "VVebinvolve",
            "Ｗｅｂｉｎｖｏｌｖｅ",
            "𝐖𝐞𝐛𝐢𝐧𝐯𝐨𝐥𝐯𝐞",
            "Wébïnvölve",
            "Web\u{200B}involve",
            "\u{202E}evlovnibeW\u{202C} Webinvolve",
            "DeskInvolve",
            "Desk lnvolve",
            "RustDesk Admin",
            "वेबिनवॉल्व",
            "वेबइन्वॉल्व सपोर्ट",
        ] {
            assert_eq!(caller_name(bad), None, "{bad:?}");
        }
        for good in ["Asha", "Ravi Kumar", "कृष्णा देवी", "Иван", "O'Neil", "Webster", "山田"] {
            assert_eq!(caller_name(good).as_deref(), Some(good));
        }
    }

    #[test]
    fn names_are_one_short_visible_line() {
        assert_eq!(caller_name("  A\n\tsha\u{202E}x\u{0} ").as_deref(), Some("A shax"));
        assert_eq!(caller_name("\u{200B}\u{FEFF}").as_deref(), Some(""));
        let long = caller_name(&"x".repeat(500)).unwrap();
        assert_eq!(long, format!("{}…", "x".repeat(MAX_NAME - 1)));
        let exact = "x".repeat(MAX_NAME);
        assert_eq!(caller_name(&exact), Some(exact));
        let piled = format!("A{}sha", "\u{301}".repeat(30));
        let calm = format!("A{}sha", "\u{301}".repeat(MAX_MARKS));
        assert_eq!(caller_name(&piled), Some(calm));
        for hindi in ["श्रीमती लक्ष्मी नारायणन", "ज़ाकिर हुसैन", "कर्त्तव्य सिंह", "मुँहफट", "फ़िरोज़ाँ"] {
            assert_eq!(caller_name(hindi).as_deref(), Some(hindi));
        }
    }

    #[test]
    fn rule_14_nobody_gives_up_view_input_or_microphone() {
        use base::config::keys;
        for option in [
            keys::OPTION_ENABLE_PRIVACY_MODE,
            keys::OPTION_ENABLE_BLOCK_INPUT,
        ] {
            assert!(never_allowed(option), "{option}");
        }
        assert_eq!(never_allowed(keys::OPTION_ENABLE_AUDIO), !cfg!(windows));
        assert!(!never_allowed(keys::OPTION_ENABLE_KEYBOARD));
        assert!(never_allowed(keys::OPTION_ENABLE_REMOTE_PRINTER));
        assert!(!crate::is_support_remote_print("99.0.0"));
    }

    #[test]
    fn dangerous_commands_are_refused() {
        for line in [
            "--password secret",
            "--config host=evil.example,key=x",
            "--option custom-rendezvous-server evil.example",
            "--set-id 1",
            "--set-unlock-pin 1",
            "--assign --token x",
            "--deploy --token x",
            "--update",
            "--play 123456789",
            "--rdp 123456789",
            "--port-forward 123456789",
            "--terminal-admin 123456789",
            "--connect 123456789 --password x",
            "--connect 123456789 --switch_uuid x",
            "--connect evil.example:21118",
            "--connect",
            "--noinstall --connect evil.example:21118",
            "--noinstall --connect 123456789 --password x",
            "--noinstall --connect 123456789 --connect evil.example",
            "--noinstall --noinstall --connect 123456789",
            "--version --connect 123456789",
            "--tray --connect 123456789",
            "deskinvolve://123456789 --connect 987654321",
            "rustdesk://123456789",
        ] {
            assert!(!command_line_allowed(&args(line)), "{line}");
        }
        assert!(command_line_allowed(&[]));
        assert!(command_line_allowed(&args("--version")));
    }

    #[test]
    fn the_app_starts_both_sides() {
        for line in [
            "--server",
            "--service",
            "--install-service",
            "--cm",
            "--tray",
            "--connect 123456789",
            "--noinstall --connect 123456789",
            "deskinvolve://123456789",
        ] {
            assert!(command_line_allowed(&args(line)), "{line}");
        }
    }
}
