//! Tells the person when a newer DeskInvolve is out. Nothing is downloaded or installed here:
//! the button opens our own download page.
//!
//! `https://desk.webinvolve.com/updates/<app>.json` holds
//! `{"update": "<base64 of a JSON text>", "signature": "<base64>"}`. The text is
//! `{"app": "DeskInvolveSupport", "version": "1.2.3", "expires": <unix seconds>}` and the
//! signature is Ed25519 over `deskinvolve-update-v1\n` followed by that text. The secret half of
//! the key stays offline; the public half (`brand::UPDATE_KEY`) is compiled in.
//!
//! Refused: a wrong signature, the other app's file, an expired file, a version that is not newer
//! than this app, and a version older than the newest one this computer has already seen.

use hbb_common::{
    bail,
    brand::{APP_NAME, UPDATE_KEY, WEBSITE},
    config::LocalConfig,
    lazy_static, log,
    sodiumoxide::crypto::sign,
    ResultType,
};
use serde_derive::Deserialize;
use std::{sync::Mutex, time::Duration};

/// DeskInvolve's own version. `crate::VERSION` stays upstream's, because both sides of a
/// connection use it to agree on features.
pub const RELEASE: &str = "1.0.0";
pub const DOWNLOAD_PAGE: &str = "https://desk.webinvolve.com";
const PREFIX: &[u8] = b"deskinvolve-update-v1\n";
const NEWEST_SEEN: &str = "newest-release-seen";
const MAX_FILE: u64 = 16 * 1024;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Update {
    pub version: String,
}

#[derive(Deserialize)]
struct Envelope {
    update: String,
    signature: String,
}

#[derive(Deserialize)]
struct Signed {
    app: String,
    version: String,
    expires: i64,
}

lazy_static::lazy_static! {
    static ref AVAILABLE: Mutex<Option<Update>> = Mutex::new(None);
}

/// "1.0.0-1.5.5": ours, then the RustDesk version it is based on.
pub fn full_version() -> String {
    format!("{RELEASE}-{}", crate::VERSION)
}

pub fn available() -> Option<Update> {
    AVAILABLE.lock().unwrap().clone()
}

pub fn check_in_background() {
    std::thread::spawn(|| {
        let update = match check() {
            Ok(update) => update,
            Err(err) => {
                log::info!("No update information: {err}");
                return;
            }
        };
        *AVAILABLE.lock().unwrap() = update.clone();
        #[cfg(feature = "flutter")]
        if let Some(update) = update {
            let event = serde_json::json!({
                "name": "check_software_update_finish",
                "url": DOWNLOAD_PAGE,
                "version": update.version,
            });
            crate::flutter::push_global_event(crate::flutter::APP_TYPE_MAIN, event.to_string());
        }
    });
}

fn check() -> ResultType<Option<Update>> {
    use std::io::Read;
    let answer = reqwest::blocking::Client::builder()
        .https_only(true)
        .redirect(reqwest::redirect::Policy::none())
        .connect_timeout(Duration::from_secs(5))
        .timeout(Duration::from_secs(10))
        .build()?
        .get(format!("{WEBSITE}/updates/{APP_NAME}.json"))
        .send()?;
    if !answer.status().is_success() {
        bail!("status {}", answer.status());
    }
    let mut text = String::new();
    answer.take(MAX_FILE).read_to_string(&mut text)?;
    let seen = LocalConfig::get_option(NEWEST_SEEN);
    let version = verify(&text, UPDATE_KEY, &seen, hbb_common::get_time() / 1000)?;
    if parse(&version) > parse(&seen) {
        LocalConfig::set_option(NEWEST_SEEN.to_owned(), version.clone());
    }
    Ok((parse(&version) > parse(RELEASE)).then(|| Update { version }))
}

/// The version in a valid update file.
fn verify(text: &str, key: &str, newest_seen: &str, now: i64) -> ResultType<String> {
    let envelope: Envelope = serde_json::from_str(text)?;
    let update = crate::decode64(&envelope.update)?;
    let signature = sign::Signature::from_bytes(&crate::decode64(&envelope.signature)?)
        .map_err(|_| hbb_common::anyhow::anyhow!("malformed signature"))?;
    let Some(key) = sign::PublicKey::from_slice(&crate::decode64(key)?) else {
        bail!("malformed key");
    };
    if !sign::verify_detached(&signature, &[PREFIX, &update].concat(), &key) {
        bail!("wrong signature");
    }
    let signed: Signed = serde_json::from_slice(&update)?;
    if signed.app != APP_NAME {
        bail!("this file is for another app");
    }
    if signed.expires <= now {
        bail!("this file has expired");
    }
    let Some(version) = parse(&signed.version) else {
        bail!("malformed version");
    };
    if Some(version) < parse(newest_seen) || Some(version) < parse(RELEASE) {
        bail!("older than what this computer already knows");
    }
    Ok(signed.version)
}

fn parse(version: &str) -> Option<[u32; 3]> {
    let parts: Vec<u32> = version
        .split('.')
        .map(|x| x.parse().ok().filter(|_| x.bytes().all(|b| b.is_ascii_digit())))
        .collect::<Option<_>>()?;
    match parts[..] {
        [a, b, c] => Some([a, b, c]),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const NOW: i64 = 1_800_000_000;

    /// Signed with the test key, whose public half is `brand::UPDATE_KEY` in test builds.
    fn file(app: &str, version: &str, expires: i64, prefix: &[u8]) -> String {
        let seed = sign::Seed::from_slice(b"DESKINVOLVE-DUMMY-UPDATE-SEED-01").unwrap();
        let (_, secret) = sign::keypair_from_seed(&seed);
        let update =
            serde_json::json!({"app": app, "version": version, "expires": expires}).to_string();
        let signature = sign::sign_detached(&[prefix, update.as_bytes()].concat(), &secret);
        serde_json::json!({
            "update": crate::encode64(&update),
            "signature": crate::encode64(signature.to_bytes()),
        })
        .to_string()
    }

    fn check(text: &str, seen: &str) -> ResultType<String> {
        verify(text, UPDATE_KEY, seen, NOW)
    }

    #[test]
    fn accepts_our_signed_file() {
        let good = file(APP_NAME, "1.2.0", NOW + 1, PREFIX);
        assert_eq!(check(&good, "").unwrap(), "1.2.0");
        assert_eq!(check(&good, "1.2.0").unwrap(), "1.2.0");
    }

    #[test]
    fn refuses_downgrades_and_replays() {
        assert!(check(&file(APP_NAME, "0.9.9", NOW + 1, PREFIX), "").is_err());
        assert!(check(&file(APP_NAME, "1.2.0", NOW + 1, PREFIX), "1.10.0").is_err());
        assert!(check(&file(APP_NAME, "1.2.0", NOW, PREFIX), "").is_err());
    }

    #[test]
    fn refuses_foreign_files() {
        assert!(check(&file("RustDesk", "9.0.0", NOW + 1, PREFIX), "").is_err());
        assert!(check(&file(APP_NAME, "9.0.0", NOW + 1, b""), "").is_err());
        assert!(check(&file(APP_NAME, "9.0", NOW + 1, PREFIX), "").is_err());
        let good = file(APP_NAME, "9.0.0", NOW + 1, PREFIX);
        let other = crate::encode64([7u8; 32]);
        assert!(verify(&good, &other, "", NOW).is_err());
        let changed = good.replacen("\"update\":\"ey", "\"update\":\"eY", 1);
        assert_ne!(changed, good);
        assert!(check(&changed, "").is_err());
        assert!(check("{}", "").is_err());
    }

    #[test]
    fn the_page_is_ours() {
        assert_eq!(DOWNLOAD_PAGE, WEBSITE);
    }
}
