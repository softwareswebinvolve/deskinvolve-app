//! "Get help from Webinvolve": after one click, this computer appears in the team's waiting
//! list until the person cancels, closes the app or someone takes the request.
//!
//! It only asks for help. It opens nothing on this computer: Accept (or the password read out by
//! the person) is still needed for a session.
//!
//! Sent: the ID, the app version, the system's name and, if typed in, a name. Never a password.

use hbb_common::{
    bail,
    brand::{IS_SUPPORT, WEBSITE},
    config::Config,
    lazy_static, log, ResultType,
};
use reqwest::blocking::{Client, Response};
use serde_derive::{Deserialize, Serialize};
use std::{
    sync::{
        mpsc::{channel, RecvTimeoutError, Sender},
        Mutex,
    },
    time::Duration,
};

/// How often to look whether someone took the request: quickly while the person watches, then
/// slower. The server allows 60 calls in 5 minutes and forgets a request after 10 minutes.
const HEARTBEAT: Duration = Duration::from_secs(10);
const LATER: Duration = Duration::from_secs(30);
const QUICK_BEATS: u32 = 60;
/// After "too many calls" (429).
const PAUSE: Duration = Duration::from_secs(60);
/// Someone took the request but no question appeared.
const CONNECT_LIMIT: Duration = Duration::from_secs(120);
/// After a failed heartbeat, for example while the network is away.
const RETRY: Duration = Duration::from_secs(10);
const CONNECT_TIMEOUT: Duration = Duration::from_secs(5);
const TIMEOUT: Duration = Duration::from_secs(10);
const MAX_ANSWER: u64 = 4096;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum State {
    Idle,
    /// "We're letting the team know"
    Sending,
    /// "Waiting for Webinvolve"
    Waiting,
    /// Someone from the team took the request.
    Connecting,
    /// They took it, but did not connect in time.
    Missed,
    /// Nobody took it in time, or the team closed it.
    Ended,
    /// The site cannot be reached: the ID and password are the way to get help.
    Offline,
    /// Too many requests: call instead.
    Busy,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Ask<'a> {
    device_id: &'a str,
    app_version: String,
    os: String,
    #[serde(skip_serializing_if = "String::is_empty")]
    name: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Asked {
    request_id: String,
    cancel_token: String,
}

#[derive(Deserialize)]
struct Beat {
    status: String,
}

enum Failure {
    /// The server's answer, for example 404 or 429.
    Status(u16),
    Network,
}

struct Running {
    number: u64,
    state: State,
    stop: Option<Sender<Sender<()>>>,
}

lazy_static::lazy_static! {
    static ref RUNNING: Mutex<Running> = Mutex::new(Running { number: 0, state: State::Idle, stop: None });
}

pub fn state() -> State {
    RUNNING.lock().unwrap().state
}

/// Our website, always over https. Debug builds can use a copy on this computer instead, so that
/// tests never reach the real waiting list; release builds do not contain that code.
fn website() -> (String, bool) {
    #[cfg(debug_assertions)]
    if let Ok(port) = std::env::var("DESKINVOLVE_LOCAL_WEBSITE_PORT") {
        let port: u16 = port.parse().unwrap_or(0);
        return (format!("http://127.0.0.1:{port}"), false);
    }
    (WEBSITE.to_owned(), true)
}

/// Called by the button and by nothing else.
pub fn start(name: &str) {
    if !IS_SUPPORT {
        return;
    }
    let name = clean(name);
    let mut running = RUNNING.lock().unwrap();
    if running.stop.is_some() {
        return;
    }
    let (stop, stopped) = channel::<Sender<()>>();
    running.number += 1;
    running.state = State::Sending;
    running.stop = Some(stop);
    let number = running.number;
    drop(running);
    std::thread::spawn(move || {
        let set = |state| {
            let mut running = RUNNING.lock().unwrap();
            if running.number == number {
                running.state = state;
            }
        };
        let (website, https_only) = website();
        let (end, done) = Api::new(&website, https_only).map_or((State::Offline, None), |api| {
            let stopped = |wait| {
                match stopped.recv_timeout(wait) {
                    Err(RecvTimeoutError::Timeout) => None,
                    Ok(done) => Some(Some(done)),
                    Err(RecvTimeoutError::Disconnected) => Some(None),
                }
            };
            let (end, done) = ask_and_wait(&api, &Config::get_id(), name, &set, stopped);
            if end != State::Connecting {
                return (end, done);
            }
            set(end);
            match stopped(CONNECT_LIMIT) {
                Some(done) => (State::Idle, done),
                None => (State::Missed, None),
            }
        });
        let mut running = RUNNING.lock().unwrap();
        if running.number == number {
            running.state = end;
            running.stop = None;
        }
        drop(running);
        if let Some(done) = done {
            done.send(()).ok();
        }
    });
}

/// Takes this computer off the list. Waits up to `limit`, so closing the app stays quick.
pub fn cancel(limit: Duration) {
    let stop = {
        let mut running = RUNNING.lock().unwrap();
        running.number += 1; // the old thread can no longer change what is shown
        running.state = State::Idle;
        running.stop.take()
    };
    if let Some(stop) = stop {
        let (done, wait) = channel();
        if stop.send(done).is_ok() {
            wait.recv_timeout(limit).ok();
        }
    }
}

/// Returns the last state and, if it was cancelled, who is waiting for that.
fn ask_and_wait(
    api: &Api,
    id: &str,
    name: String,
    set: &dyn Fn(State),
    stopped: impl Fn(Duration) -> Option<Option<Sender<()>>>,
) -> (State, Option<Sender<()>>) {
    let asked = match api.ask(id, name) {
        Ok(asked) => asked,
        Err(Failure::Status(429)) => return (State::Busy, None),
        Err(_) => return (State::Offline, None),
    };
    set(State::Waiting);
    let mut wait = HEARTBEAT;
    let mut beats = 0;
    loop {
        beats += 1;
        let next = if beats < QUICK_BEATS { HEARTBEAT } else { LATER };
        if let Some(done) = stopped(wait) {
            api.cancel(&asked);
            return (State::Idle, done);
        }
        wait = match api.heartbeat(&asked) {
            Ok(beat) if beat.status == "handled" => return (State::Connecting, None),
            Ok(_) => next,
            Err(Failure::Status(401)) | Err(Failure::Status(404)) => return (State::Ended, None),
            Err(Failure::Status(429)) => PAUSE,
            Err(Failure::Status(_)) => LATER,
            Err(Failure::Network) => RETRY,
        };
    }
}

/// Only what the server accepts: up to 60 letters, numbers and a few signs.
fn clean(text: &str) -> String {
    let text: String = text
        .chars()
        // The second part keeps Hindi names whole: some of their signs are not letters.
        .filter(|c| {
            c.is_alphanumeric() || ('\u{900}'..='\u{963}').contains(c) || " .,'&()_-".contains(*c)
        })
        .take(60)
        .collect();
    text.trim().to_owned()
}

struct Api {
    base: String,
    clients: Vec<Client>,
}

impl Api {
    /// Certificates are always checked. The second client uses the system's own TLS, for
    /// computers whose network needs a certificate installed by their company.
    fn new(base: &str, https_only: bool) -> ResultType<Self> {
        let builder = || {
            Client::builder()
                .https_only(https_only)
                .redirect(reqwest::redirect::Policy::none())
                .connect_timeout(CONNECT_TIMEOUT)
                .timeout(TIMEOUT)
        };
        let clients: Vec<_> = vec![
            builder().use_rustls_tls().build(),
            builder().use_native_tls().build(),
        ]
        .into_iter()
        .filter_map(|x| x.ok())
        .collect();
        if clients.is_empty() {
            bail!("no TLS available");
        }
        Ok(Self {
            base: format!("{base}/api/v1/help-requests"),
            clients,
        })
    }

    fn post(&self, path: &str, token: &str, body: Option<&Ask>) -> Result<Response, Failure> {
        for client in &self.clients {
            let mut request = client.post(format!("{}{path}", self.base));
            if !token.is_empty() {
                request = request.bearer_auth(token);
            }
            if let Some(body) = body {
                request = request.json(body);
            }
            match request.send() {
                Ok(answer) if answer.status().is_success() => return Ok(answer),
                Ok(answer) => return Err(Failure::Status(answer.status().as_u16())),
                // Not the whole error: it contains the address with the request's number.
                Err(err) => log::info!("help request: no answer (timeout: {})", err.is_timeout()),
            }
        }
        Err(Failure::Network)
    }

    fn ask(&self, id: &str, name: String) -> Result<Asked, Failure> {
        let Some(id) = crate::policy::computer_id(id) else {
            return Err(Failure::Network);
        };
        let ask = Ask {
            device_id: &id,
            app_version: crate::our_update::full_version(),
            os: clean(&hbb_common::whoami::distro()),
            name,
        };
        let asked: Asked = read(self.post("", "", Some(&ask))?)?;
        let plain = |s: &str| s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_');
        if !plain(&asked.request_id) || !plain(&asked.cancel_token) {
            return Err(Failure::Network);
        }
        Ok(asked)
    }

    fn heartbeat(&self, asked: &Asked) -> Result<Beat, Failure> {
        read(self.post(&format!("/{}/heartbeat", asked.request_id), &asked.cancel_token, None)?)
    }

    fn cancel(&self, asked: &Asked) {
        self.post(&format!("/{}/cancel", asked.request_id), &asked.cancel_token, None)
            .ok();
    }
}

fn read<T: serde::de::DeserializeOwned>(answer: Response) -> Result<T, Failure> {
    use std::io::Read;
    serde_json::from_reader(answer.take(MAX_ANSWER)).map_err(|_| Failure::Network)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{
        io::{Read, Write},
        net::TcpListener,
        sync::Arc,
    };

    /// Answers one request after another and returns what it received.
    fn server(answers: Vec<(&'static str, &'static str)>) -> (String, Arc<Mutex<Vec<String>>>) {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let base = format!("http://{}", listener.local_addr().unwrap());
        let seen = Arc::new(Mutex::new(Vec::new()));
        let seen2 = seen.clone();
        std::thread::spawn(move || {
            for (status, body) in answers {
                let (mut socket, _) = listener.accept().unwrap();
                let mut got = Vec::new();
                let mut buf = [0; 4096];
                loop {
                    let n = socket.read(&mut buf).unwrap();
                    got.extend_from_slice(&buf[..n]);
                    let text = String::from_utf8_lossy(&got).to_string();
                    let Some((head, rest)) = text.split_once("\r\n\r\n") else {
                        continue;
                    };
                    let len = head
                        .lines()
                        .find_map(|l| l.to_lowercase().strip_prefix("content-length: ").map(|x| x.parse::<usize>().unwrap()))
                        .unwrap_or(0);
                    if n == 0 || rest.len() >= len {
                        seen2.lock().unwrap().push(text);
                        break;
                    }
                }
                write!(
                    socket,
                    "HTTP/1.1 {status}\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
                    body.len()
                )
                .unwrap();
            }
        });
        (base, seen)
    }

    const CREATED: (&str, &str) = (
        "201 Created",
        r#"{"requestId":"r-1","cancelToken":"tok_1","expiresAt":"2030-01-01T00:00:00Z"}"#,
    );
    const HANDLED: (&str, &str) = ("200 OK", r#"{"status":"handled","expiresAt":"x"}"#);

    #[test]
    fn asks_with_the_agreed_fields_only_and_ends_when_taken() {
        let (base, seen) = server(vec![CREATED, HANDLED]);
        let api = Api::new(&base, false).unwrap();
        let states = Mutex::new(vec![]);
        let set = |s| states.lock().unwrap().push(s);
        let (end, _) = ask_and_wait(&api, "123 456 789", "Asha".into(), &set, |_| None);
        assert_eq!(end, State::Connecting);
        assert_eq!(*states.lock().unwrap(), vec![State::Waiting]);
        let seen = seen.lock().unwrap();
        let (head, body) = seen[0].split_once("\r\n\r\n").unwrap();
        assert!(head.starts_with("POST /api/v1/help-requests HTTP/1.1"));
        let head = head.to_lowercase();
        assert!(!head.contains("origin:") && !head.contains("sec-fetch-site:"));
        let body: serde_json::Value = serde_json::from_str(body).unwrap();
        let mut keys: Vec<_> = body.as_object().unwrap().keys().cloned().collect();
        keys.sort();
        assert_eq!(keys, ["appVersion", "deviceId", "name", "os"]);
        assert_eq!(body["deviceId"], "123456789");
        assert!(seen[1].starts_with("POST /api/v1/help-requests/r-1/heartbeat"));
        assert!(seen[1].to_lowercase().contains("authorization: bearer tok_1"));
    }

    #[test]
    fn looks_every_ten_seconds_then_slower_and_obeys_too_many_calls() {
        const WAITING: (&str, &str) = ("200 OK", r#"{"status":"waiting","expiresAt":"x"}"#);
        let mut answers = vec![CREATED, ("429 Too Many Requests", "{}")];
        answers.extend(vec![WAITING; QUICK_BEATS as usize]);
        answers.push(HANDLED);
        let (base, _) = server(answers);
        let api = Api::new(&base, false).unwrap();
        let waits = Mutex::new(vec![]);
        ask_and_wait(&api, "123456789", "".into(), &|_| {}, |wait| {
            waits.lock().unwrap().push(wait);
            None
        });
        let waits = waits.into_inner().unwrap();
        assert_eq!(waits[..3], [HEARTBEAT, PAUSE, HEARTBEAT]);
        assert_eq!(waits.last(), Some(&LATER));
        // The server's limit for one request.
        assert!(300 / HEARTBEAT.as_secs() < 60);
    }

    #[test]
    fn cancelling_tells_the_server() {
        let (base, seen) = server(vec![CREATED, ("200 OK", r#"{"status":"cancelled"}"#)]);
        let api = Api::new(&base, false).unwrap();
        let (end, _) = ask_and_wait(&api, "123456789", "".into(), &|_| {}, |_| Some(None));
        assert_eq!(end, State::Idle);
        let seen = seen.lock().unwrap();
        assert!(!seen[0].contains("\"name\""), "an empty name is not sent");
        assert!(seen[1].starts_with("POST /api/v1/help-requests/r-1/cancel"));
    }

    #[test]
    fn redirects_are_not_followed() {
        let (base, seen) = server(vec![("302 Found\r\nLocation: http://127.0.0.1:9/", "")]);
        let api = Api::new(&base, false).unwrap();
        let (end, _) = ask_and_wait(&api, "123456789", "".into(), &|_| {}, |_| None);
        assert_eq!(end, State::Offline);
        assert_eq!(seen.lock().unwrap().len(), 1);
    }

    #[test]
    fn plain_reasons_for_busy_ended_and_offline() {
        let (base, _) = server(vec![("429 Too Many Requests", "{}")]);
        let api = Api::new(&base, false).unwrap();
        let end = ask_and_wait(&api, "123456789", "".into(), &|_| {}, |_| None).0;
        assert_eq!(end, State::Busy);
        let (base, _) = server(vec![CREATED, ("404 Not Found", "{}")]);
        let api = Api::new(&base, false).unwrap();
        let end = ask_and_wait(&api, "123456789", "".into(), &|_| {}, |_| None).0;
        assert_eq!(end, State::Ended);
        // Plain http is refused by the client the app really uses.
        let api = Api::new("http://127.0.0.1:9", true).unwrap();
        let end = ask_and_wait(&api, "123456789", "".into(), &|_| {}, |_| None).0;
        assert_eq!(end, State::Offline);
        assert!(WEBSITE.starts_with("https://"));
    }

    #[test]
    fn names_are_cleaned() {
        assert_eq!(clean("  Asha <b>\n"), "Asha b");
        assert_eq!(clean("कृष्णा"), "कृष्णा");
        assert_eq!(clean(&"x".repeat(100)).len(), 60);
    }
}
