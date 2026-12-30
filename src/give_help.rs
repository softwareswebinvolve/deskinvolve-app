//! The helper's half of `role_lock`: asks this computer's own server before every connection to
//! another computer, and goes on asking while one runs. Without a clear yes there is none.

use crate::role_lock::{Lease, No, GIVE_UP};
use hbb_common::{bail, log, tokio, ResultType};
use std::{
    future::Future,
    sync::Mutex,
    time::{Duration, Instant},
};

const GETTING_HELP: &str =
    "Somebody is connected to this computer, or wants to be. End that first, then connect.";
const WAIT: &str = "Please wait a few seconds, then press Connect again.";
const STARTING: &str =
    "DeskInvolve is still starting. Please wait a few seconds, then press Connect again.";
const SECOND_APP: &str =
    "DeskInvolve is open twice on this computer. Close the other window first, then connect.";
pub const OLD_APP_RUNS: &str =
    "The old DeskInvolveSupport app is still running on this computer. Quit or uninstall it, then try again.";
pub const NOT_CHECKED: &str =
    "DeskInvolve cannot check this computer right now. Restart it, then try again.";
pub const LOST: &str =
    "A part of DeskInvolve on this computer stopped for a moment. Please connect again.";

const AWAY: &str = "Another person is using this computer now. Connect again when you are back.";

const RENEW_EVERY: Duration = Duration::from_secs(1);
/// In milliseconds, for each half of a question. Several fit into [`GIVE_UP`], so one slow answer
/// does not end a session.
const RENEW_LIMIT: u64 = GIVE_UP.as_millis() as u64 / 5;

/// Whether an error is one of ours. Then nothing tries again by itself: the press on Connect could
/// have come from somebody who controlled this computer, and must not work after they have gone.
pub fn refused(err: &str) -> bool {
    [
        GETTING_HELP,
        WAIT,
        STARTING,
        SECOND_APP,
        OLD_APP_RUNS,
        NOT_CHECKED,
        LOST,
        AWAY,
    ]
    .contains(&err)
}

#[derive(Default)]
struct Helper {
    lease: Lease,
    /// Made up anew whenever a lease begins, so that a late goodbye cannot end the next one.
    number: u64,
    /// Counts the leases, so that a session of a lost one does not live on with the next one.
    run: u64,
    sessions: usize,
    renewing: bool,
    /// The last lease ended because somebody else signed in.
    away: bool,
}

lazy_static::lazy_static! {
    static ref HELPER: Mutex<Helper> = Default::default();
    /// Held for a whole question and answer: beginning and ending cannot overtake each other.
    static ref TALK: tokio::sync::Mutex<()> = Default::default();
}

/// Whether the person who opened this window sits at the screen, and not another one who signed in
/// meanwhile. A locked screen changes nothing.
///
/// Known limits: on Windows only one person counts, also when one sits at the computer and another
/// one works in a Remote Desktop session at the same time. On a Mac somebody who is signed in
/// through Screen Sharing as another user than the one at the screen never counts.
fn person_is_here() -> bool {
    #[cfg(test)]
    return tests::PERSON_IS_HERE.load(std::sync::atomic::Ordering::SeqCst);
    #[cfg(all(not(test), target_os = "macos"))]
    return crate::platform::macos::is_session_in_front();
    #[cfg(all(not(test), windows))]
    return crate::platform::get_current_process_session_id()
        == Some(crate::platform::get_current_session_id(true));
    #[cfg(all(not(test), not(any(windows, target_os = "macos"))))]
    true
}

/// Whether this window is connected to another computer now.
pub fn gives() -> bool {
    let helper = HELPER.lock().unwrap();
    helper.sessions > 0 && helper.lease.holds(Instant::now())
}

/// Why nobody can connect to another computer now, or empty. For the button in our window; every
/// connection asks for itself with [`begin`].
#[cfg(not(any(target_os = "android", target_os = "ios")))]
#[tokio::main(flavor = "current_thread")]
pub async fn why_not() -> String {
    match begin().await {
        Ok(_) => String::new(),
        Err(err) => err.to_string(),
    }
}

/// For the person whose session ended.
pub fn why_lost() -> &'static str {
    if HELPER.lock().unwrap().away {
        AWAY
    } else {
        LOST
    }
}

/// Permission to connect to another computer. Every session holds one until it ends.
pub struct Giving {
    run: u64,
}

impl Clone for Giving {
    fn clone(&self) -> Self {
        HELPER.lock().unwrap().sessions += 1;
        Self { run: self.run }
    }
}

impl Drop for Giving {
    fn drop(&mut self) {
        HELPER.lock().unwrap().sessions -= 1;
    }
}

impl Giving {
    pub fn holds(&self) -> bool {
        #[cfg(test)]
        if self.run == tests::ALWAYS {
            return true;
        }
        let helper = HELPER.lock().unwrap();
        helper.run == self.run && helper.lease.holds(Instant::now())
    }

    /// Returns when the session has to end.
    pub async fn lost(&self) {
        while self.holds() {
            tokio::time::sleep(Duration::from_millis(100)).await;
        }
    }

    /// Runs `session`, which should end by itself when the permission is [`lost`](Self::lost). One
    /// that hangs is dropped a second later, before anybody is let in here. `None` then.
    pub async fn cut_off<T>(&self, session: impl Future<Output = T>) -> Option<T> {
        tokio::select! {
            result = session => Some(result),
            _ = async {
                self.lost().await;
                tokio::time::sleep(Duration::from_secs(1)).await;
            } => None,
        }
    }
}

/// A covered window must not slow down the picture of the other computer.
fn stay_responsive(_on: bool) {
    #[cfg(target_os = "macos")]
    crate::platform::macos::stay_responsive(crate::platform::macos::Busy::GivingHelp, _on);
}

/// Before anything else that connects to another computer.
pub async fn begin() -> ResultType<Giving> {
    let _talk = TALK.lock().await;
    if !person_is_here() {
        bail!(AWAY);
    }
    // It could let somebody in while this computer gives help.
    //
    // Known limit: only looked for here. An old app that is started while a session runs is not
    // noticed before the next connection.
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    if let Some(why) = crate::other_servers::old_app().refusal() {
        bail!(why);
    }
    let number = {
        let mut helper = HELPER.lock().unwrap();
        if helper.sessions == 0 || !helper.lease.holds(Instant::now()) {
            helper.number = hbb_common::rand::random();
        }
        helper.number
    };
    let asked = Instant::now();
    match ask(number, 1_000).await {
        Ok(Ok(())) => {}
        Ok(Err(No::GettingHelp)) => bail!(GETTING_HELP),
        Ok(Err(No::GivingHelp | No::Wait)) => bail!(WAIT),
        Ok(Err(No::Starting)) => bail!(STARTING),
        Ok(Err(No::SecondApp)) => bail!(SECOND_APP),
        Err(err) => {
            log::error!("Not connected, our own server does not answer: {err}");
            bring_back_server();
            bail!(WAIT)
        }
    }
    let mut helper = HELPER.lock().unwrap();
    let now = Instant::now();
    if helper.lease.holds(now) {
        helper.lease.renewed(asked, true, now);
    } else {
        helper.lease = Lease::begin(asked);
        helper.run += 1;
        helper.away = false;
    }
    if !helper.lease.holds(Instant::now()) {
        bail!(WAIT);
    }
    helper.sessions += 1;
    if !helper.renewing {
        helper.renewing = true;
        stay_responsive(true);
        std::thread::spawn(renew);
    }
    Ok(Giving { run: helper.run })
}

#[tokio::main(flavor = "current_thread")]
async fn renew() {
    let mut away = 0;
    loop {
        tokio::time::sleep(RENEW_EVERY).await;
        // Asks the system, so not under a lock. One wrong answer must not end a session.
        away = if person_is_here() { 0 } else { away + 1 };
        let _talk = TALK.lock().await;
        let (number, over) = {
            let mut helper = HELPER.lock().unwrap();
            let over = helper.sessions == 0;
            if over {
                helper.renewing = false;
                stay_responsive(false);
                helper.lease = Default::default();
            } else if helper.lease.holds(Instant::now()) && away >= 2 {
                log::info!("Connections to other computers end: another person signed in");
                helper.lease = Default::default();
                helper.away = true;
            }
            (helper.number, over)
        };
        if over {
            goodbye(number).await;
            return;
        }
        // Sessions that are ending: a server must not hear that they go on.
        if !HELPER.lock().unwrap().lease.holds(Instant::now()) {
            continue;
        }
        let asked = Instant::now();
        match ask(number, RENEW_LIMIT).await {
            Ok(answer) => {
                if let Err(no) = answer {
                    log::warn!("Connections to other computers end: {no:?}");
                }
                let mut helper = HELPER.lock().unwrap();
                helper.lease.renewed(asked, answer.is_ok(), Instant::now());
            }
            Err(err) => log::warn!("Our own server does not answer: {err}"),
        }
    }
}

/// The answer to exactly this question, or an error. Always on a new connection: an old one could
/// lead to a server that another one has replaced.
#[cfg(not(any(target_os = "android", target_os = "ios")))]
async fn ask(number: u64, limit: u64) -> ResultType<Result<(), No>> {
    use crate::ipc::Data;
    let mut conn = crate::ipc::connect(limit, "").await?;
    conn.send(&Data::GiveHelp(number, None)).await?;
    match conn.next_timeout(limit).await? {
        Some(Data::GiveHelp(n, Some(answer))) if n == number => Ok(answer),
        _ => bail!("not an answer"),
    }
}

#[cfg(not(any(target_os = "android", target_os = "ios")))]
async fn goodbye(number: u64) {
    // If it does not arrive, the server frees the role by itself.
    if let Ok(mut conn) = crate::ipc::connect(1_000, "").await {
        conn.send(&crate::ipc::Data::GaveHelp(number)).await.ok();
    }
}

/// Our phones have no such server, and our apps do not run there.
#[cfg(any(target_os = "android", target_os = "ios"))]
async fn ask(_: u64, _: u64) -> ResultType<Result<(), No>> {
    bail!("no server")
}

#[cfg(any(target_os = "android", target_os = "ios"))]
async fn goodbye(_: u64) {}

/// For the next press on Connect. This one stays refused.
#[cfg(not(any(target_os = "android", target_os = "ios")))]
fn bring_back_server() {
    #[cfg(test)]
    tests::BROUGHT_BACK.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
    #[cfg(not(test))]
    {
        lazy_static::lazy_static! {
            static ref LAST: Mutex<Option<Instant>> = Default::default();
        }
        {
            let mut last = LAST.lock().unwrap();
            if last.map_or(false, |last| last.elapsed() < Duration::from_secs(5)) {
                return;
            }
            *last = Some(Instant::now());
        }
        std::thread::spawn(crate::server::bring_back);
    }
}

#[cfg(any(target_os = "android", target_os = "ios"))]
fn bring_back_server() {}

#[cfg(all(test, not(any(target_os = "android", target_os = "ios"))))]
pub mod tests {
    use super::*;
    use crate::ipc::Data;
    use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};

    pub static BROUGHT_BACK: AtomicUsize = AtomicUsize::new(0);
    /// How often `Client::start` went on with a permission.
    pub static STARTED: AtomicUsize = AtomicUsize::new(0);
    /// How many video decoders were made for other computers' screens.
    pub static DECODERS: AtomicUsize = AtomicUsize::new(0);
    pub static PERSON_IS_HERE: AtomicBool = AtomicBool::new(true);

    /// As after a yes of the server just now.
    pub fn held() -> Giving {
        let mut helper = HELPER.lock().unwrap();
        helper.lease = Lease::begin(Instant::now());
        helper.sessions += 1;
        Giving { run: helper.run }
    }

    pub const ALWAYS: u64 = u64::MAX - 1;

    /// For tests of something else.
    pub fn always() -> Giving {
        HELPER.lock().unwrap().sessions += 1;
        Giving { run: ALWAYS }
    }

    pub fn lost() -> Giving {
        HELPER.lock().unwrap().sessions += 1;
        Giving { run: u64::MAX }
    }

    /// Without this a mistake here would only hang.
    async fn ends(giving: &Giving) {
        let lost = tokio::time::timeout(Duration::from_secs(6), giving.lost());
        lost.await.expect("the session goes on");
    }

    /// A server that can be killed, with everything that it was doing.
    pub struct Server(Option<tokio::runtime::Runtime>);

    impl Server {
        fn start(run: impl Future<Output = ()> + Send + 'static) -> Self {
            let runtime = tokio::runtime::Builder::new_multi_thread()
                .worker_threads(1)
                .enable_all()
                .build()
                .unwrap();
            runtime.spawn(run);
            Self(Some(runtime))
        }

        /// The one of the app.
        pub async fn real() -> Self {
            let server = Self::start(async {
                let incoming = crate::ipc::new_listener("").await.unwrap();
                crate::ipc::start_with_listener("", incoming).await;
            });
            server.listens().await
        }

        /// Hears everything and says `answer`.
        async fn that_says(answer: fn(u64) -> Option<Data>) -> Self {
            let server = Self::start(async move {
                let mut incoming = crate::ipc::new_listener("").await.unwrap();
                while let Some(Ok(stream)) = incoming.next().await {
                    let mut stream = crate::ipc::Connection::new(stream);
                    tokio::spawn(async move {
                        while let Ok(Some(data)) = stream.next().await {
                            if let Data::GiveHelp(n, _) = data {
                                if let Some(answer) = answer(n) {
                                    stream.send(&answer).await.ok();
                                }
                            }
                        }
                    });
                }
            });
            server.listens().await
        }

        async fn listens(self) -> Self {
            for _ in 0..100 {
                if crate::ipc::connect(200, "").await.is_ok() {
                    return self;
                }
                tokio::time::sleep(Duration::from_millis(20)).await;
            }
            panic!("it does not listen");
        }
    }

    impl Drop for Server {
        fn drop(&mut self) {
            // All of it, or it would delete the socket of the next one.
            let runtime = self.0.take().unwrap();
            tokio::task::block_in_place(|| runtime.shutdown_timeout(Duration::from_secs(2)));
        }
    }

    async fn is_refused(why: &str) {
        let start = Instant::now();
        let err = begin().await.err().expect(why).to_string();
        assert!(!crate::client::check_if_retry(
            "error",
            "Connection Error",
            &err,
            true
        ));
        assert!(
            start.elapsed() < Duration::from_secs(2),
            "{why}: {:?}",
            start.elapsed()
        );
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn rule_8_without_a_clear_yes_there_is_no_connection() {
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        crate::server::reset_role_lock();
        let before = BROUGHT_BACK.load(Ordering::SeqCst);
        is_refused("nobody listens").await;
        assert_eq!(
            BROUGHT_BACK.load(Ordering::SeqCst),
            before + 1,
            "ours is started"
        );

        let server = Server::that_says(|_| None).await;
        is_refused("it hangs").await;
        drop(server.listens().await);
        let server = Server::that_says(|n| Some(Data::GiveHelp(n + 1, Some(Ok(()))))).await;
        is_refused("the answer to something else").await;
        drop(server.listens().await);
        let server = Server::that_says(|n| Some(Data::GiveHelp(n, None))).await;
        is_refused("no answer in it").await;
        drop(server.listens().await);
        is_refused("it was killed").await;

        let server = Server::real().await;
        drop(begin().await.unwrap());
        #[cfg(not(windows))]
        {
            std::fs::remove_file(hbb_common::config::Config::ipc_path("")).unwrap();
            is_refused("its socket was deleted").await;
            // Our own process listens again beside the old listener.
            let _again = Server::real().await;
            drop(begin().await.unwrap());
        }
        drop(server);
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn rule_9_a_lost_server_ends_the_sessions_in_time() {
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        crate::server::reset_role_lock();
        let server = Server::real().await;
        let giving = begin().await.unwrap();
        // It is asked again and again, so the session can last.
        tokio::time::sleep(Duration::from_millis(4_500)).await;
        assert!(giving.holds());
        assert!(crate::server::gives_help());
        assert_eq!(giving.cut_off(async { 7 }).await, Some(7));

        drop(server);
        let killed = Instant::now();
        // One that takes notice, and one that hangs.
        let hangs = giving.clone();
        let hangs = tokio::spawn(async move {
            let cut = hangs
                .cut_off(tokio::time::sleep(Duration::from_secs(9)))
                .await;
            assert!(cut.is_none());
            killed.elapsed()
        });
        ends(&giving).await;
        let lost = killed.elapsed();
        assert!(lost < Duration::from_millis(3_200), "{lost:?}");
        let cut = hangs.await.unwrap();
        assert!(cut < Duration::from_millis(4_300), "{cut:?}");

        // The next lease does not bring the lost one back.
        crate::server::reset_role_lock();
        let server = Server::real().await;
        // Nor does it take the role again at the new server.
        tokio::time::sleep(Duration::from_millis(1_300)).await;
        assert!(!crate::server::gives_help());
        let next = begin().await.unwrap();
        assert!(next.holds() && !giving.holds());
        drop((giving, next));
        for _ in 0..100 {
            if !crate::server::gives_help() {
                break;
            }
            tokio::time::sleep(Duration::from_millis(20)).await;
        }
        assert!(!crate::server::gives_help(), "the role is free again");
        drop(server);
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn rule_9_a_no_ends_the_sessions_at_once() {
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        crate::server::reset_role_lock();
        let server = Server::real().await;
        let giving = begin().await.unwrap();
        // Like a new server in the place of the old one.
        crate::server::new_role_lock();
        let start = Instant::now();
        ends(&giving).await;
        assert!(
            start.elapsed() < Duration::from_millis(1_500),
            "{:?}",
            start.elapsed()
        );
        is_refused("a new server says no for five seconds").await;
        drop((giving, server));
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn rule_11_another_person_at_the_screen_ends_the_sessions() {
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        crate::server::reset_role_lock();
        let server = Server::real().await;
        let giving = begin().await.unwrap();
        // One wrong answer changes nothing: more than one round, less than two.
        tokio::time::sleep(Duration::from_millis(500)).await;
        PERSON_IS_HERE.store(false, Ordering::SeqCst);
        tokio::time::sleep(Duration::from_millis(1_000)).await;
        PERSON_IS_HERE.store(true, Ordering::SeqCst);
        tokio::time::sleep(Duration::from_millis(1_500)).await;
        assert!(giving.holds());
        PERSON_IS_HERE.store(false, Ordering::SeqCst);
        let start = Instant::now();
        ends(&giving).await;
        assert!(
            start.elapsed() < Duration::from_millis(2_500),
            "{:?}",
            start.elapsed()
        );
        assert_eq!(why_lost(), AWAY);
        // Not by coming back, only by a new press.
        PERSON_IS_HERE.store(true, Ordering::SeqCst);
        tokio::time::sleep(Duration::from_millis(1_500)).await;
        assert!(!giving.holds());
        PERSON_IS_HERE.store(false, Ordering::SeqCst);
        assert_eq!(begin().await.err().unwrap().to_string(), AWAY);
        PERSON_IS_HERE.store(true, Ordering::SeqCst);
        let next = begin().await.unwrap();
        assert!(next.holds() && !giving.holds());
        assert_eq!(why_lost(), LOST);
        drop((giving, next, server));
    }

    #[tokio::test(flavor = "multi_thread")]
    async fn not_beside_the_old_app_and_the_button_hears_why() {
        use crate::other_servers::OldApp;
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        crate::server::reset_role_lock();
        let server = Server::real().await;
        let ask = || async { tokio::task::spawn_blocking(why_not).await.unwrap() };
        let old_app = |is| *crate::other_servers::tests::OLD_APP_IS.lock().unwrap() = is;
        for is in [OldApp::Runs, OldApp::Unknown] {
            old_app(Some(is));
            let why = is.refusal().unwrap();
            assert_eq!(begin().await.err().unwrap().to_string(), why);
            assert_eq!(ask().await, why);
            assert!(refused(why) && !crate::server::gives_help());
        }
        old_app(Some(OldApp::Gone));
        assert_eq!(ask().await, "");
        // The question itself keeps nothing: a connection that follows, or none.
        let giving = begin().await.unwrap();
        assert!(giving.holds() && gives());
        drop(giving);
        assert!(!gives());
        old_app(None);
        drop(server);
    }
}
