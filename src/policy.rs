//! What each DeskInvolve app may do. The flavour is a constant from `hbb_common::brand`, so
//! these answers cannot be changed by a file, a setting, the exe's name or the command line.

use hbb_common::{
    bail,
    brand::{IS_SUPPORT, IS_TEAM},
    ResultType,
};

pub const NOT_A_COMPUTER_ID: &str =
    "Please enter the ID shown in DeskInvolve Support on the other computer. It is a number.";

pub const NAME_NOT_ALLOWED: &str =
    "Please use your own name in DeskInvolve. Names that look like a company or this app are not accepted.";
/// Longest name shown for a caller.
const MAX_NAME: usize = 40;

/// Set while the Support window is closed.
pub const APP_CLOSED: &str = "app-closed";

/// Whether anyone may connect to this computer now. Our screens tell people to close the app when
/// a call feels wrong, so closing it has to end sessions and keep everyone out, also when the
/// installed service runs on. Permanent access is the one exception, and the screens say so.
pub fn reachable() -> bool {
    use hbb_common::config::Config;
    if config_is_on("stop-service") {
        return false;
    }
    !config_is_on(APP_CLOSED) || Config::has_local_permanent_password()
}

/// The installed service starts with the computer, before anyone opened the window. Until the
/// window says that it is open, nobody may connect.
pub fn service_started(installed_service: bool) {
    if installed_service {
        hbb_common::config::Config::set_option(APP_CLOSED.to_owned(), "Y".to_owned());
    }
}

fn config_is_on(option: &str) -> bool {
    hbb_common::config::Config::get_option(option) == "Y"
}

/// Permissions of the controlled side that nothing can switch on in Support:
/// * privacy mode and blocked input would take away the person's view of the session and the
///   Disconnect button;
/// * outside Windows, "audio" is the microphone.
pub fn never_allowed(option: &str) -> bool {
    use base::config::keys;
    IS_SUPPORT
        && (option == keys::OPTION_ENABLE_PRIVACY_MODE
            || option == keys::OPTION_ENABLE_BLOCK_INPUT
            || (option == keys::OPTION_ENABLE_AUDIO && !cfg!(windows)))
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
    let shown = shown.split(' ').filter(|x| !x.is_empty()).collect::<Vec<_>>();
    Some(shown.join(" ").chars().take(MAX_NAME).collect())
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

/// Used by everything that registers, listens or installs a service.
pub fn require_support(what: &str) -> ResultType<()> {
    if !IS_SUPPORT {
        bail!("DeskInvolve (Team) does not {what}");
    }
    Ok(())
}

/// Used by everything that controls another computer.
pub fn require_team(what: &str) -> ResultType<()> {
    if !IS_TEAM {
        bail!("DeskInvolve Support does not {what}");
    }
    Ok(())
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
/// whole link invalid. The Support app has no links at all.
pub fn link_computer_id(link: &str) -> Option<String> {
    if !IS_TEAM {
        return None;
    }
    let rest = link.strip_prefix("deskinvolve://")?;
    let rest = rest.strip_prefix("connect/").unwrap_or(rest);
    let rest = rest.strip_suffix('/').unwrap_or(rest);
    if rest.contains(' ') {
        return None;
    }
    computer_id(rest)
}

/// Needed to install, remove and start the apps, and to ask for their version.
const BOTH: &[&str] = &[
    "--version",
    "--build-date",
    "--noinstall",
    "--install",
    "--silent-install",
    "--after-install",
    "--before-uninstall",
    "--uninstall",
    "--uninstall-cert",
    "--remove",
    "--check-hwcodec-config",
    "-gtk-sudo",
];

/// The parts that let this computer be controlled.
const SUPPORT_ONLY: &[&str] = &[
    "--server",
    "--service",
    "--install-service",
    "--uninstall-service",
    "--import-config",
    "--tray",
    "--cm",
    "--whiteboard",
    "--terminal-helper",
    "--portable-service",
    "--install-idd",
    "--uninstall-amyuni-idd",
    "--install-remote-printer",
    "--uninstall-remote-printer",
    "--get-id",
    "--elevate",
    "--run-as-system",
    "--quick_support",
    "--no-server",
];

/// The Team app opens one thing from outside: a question whether to connect to an ID.
const TEAM_ONLY: &[&str] = &["--connect"];

/// Decides about a whole command line (without the program's own name). Upstream's `--password`,
/// `--config`, `--option`, `--set-id`, `--assign`, `--deploy` and `--update` are in no list:
/// they would allow shared passwords, another server or upstream's updater.
pub fn command_line_allowed(args: &[String]) -> bool {
    let Some(first) = args.first() else {
        return true;
    };
    if link_computer_id(first).is_some() {
        return args.len() == 1;
    }
    if first == "--connect" {
        return IS_TEAM && args.len() == 2 && computer_id(&args[1]).is_some();
    }
    let extra = if IS_SUPPORT { SUPPORT_ONLY } else { TEAM_ONLY };
    BOTH.contains(&first.as_str())
        || extra.contains(&first.as_str())
        || (IS_SUPPORT && first.starts_with("--portable-service-shmem-name="))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(line: &str) -> Vec<String> {
        line.split_whitespace().map(|x| x.to_owned()).collect()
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
            assert_eq!(link_computer_id(good).is_some(), IS_TEAM, "{good}");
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
    fn closing_the_app_keeps_everyone_out_except_with_permanent_access() {
        use hbb_common::config::Config;
        let set = |k: &str, v: &str| Config::set_option(k.to_owned(), v.to_owned());
        Config::set_permanent_password("");
        service_started(false);
        assert!(reachable());
        // After a restart of the computer, although the window was open before.
        service_started(true);
        assert!(!reachable());
        if IS_SUPPORT {
            assert!(Config::set_permanent_password(
                &hbb_common::brand::generate_permanent_password()
            ));
            assert!(reachable());
            set("stop-service", "Y");
            assert!(!reachable());
            set("stop-service", "");
            Config::set_permanent_password("");
        }
        set(APP_CLOSED, "");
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
        assert_eq!(caller_name(&"x".repeat(500)).unwrap().len(), MAX_NAME);
    }

    #[test]
    fn support_never_gives_up_view_input_or_microphone() {
        use base::config::keys;
        for option in [
            keys::OPTION_ENABLE_PRIVACY_MODE,
            keys::OPTION_ENABLE_BLOCK_INPUT,
        ] {
            assert_eq!(never_allowed(option), IS_SUPPORT, "{option}");
        }
        assert_eq!(
            never_allowed(keys::OPTION_ENABLE_AUDIO),
            IS_SUPPORT && !cfg!(windows)
        );
        assert!(!never_allowed(keys::OPTION_ENABLE_KEYBOARD));
    }

    #[test]
    fn dangerous_commands_are_refused_in_both_apps() {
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
            "rustdesk://123456789",
        ] {
            assert!(!command_line_allowed(&args(line)), "{line}");
        }
        assert!(command_line_allowed(&[]));
        assert!(command_line_allowed(&args("--version")));
    }

    #[test]
    fn each_app_starts_only_its_own_side() {
        for line in ["--server", "--service", "--install-service", "--cm", "--tray"] {
            assert_eq!(command_line_allowed(&args(line)), IS_SUPPORT, "{line}");
        }
        for line in ["--connect 123456789", "deskinvolve://123456789"] {
            assert_eq!(command_line_allowed(&args(line)), IS_TEAM, "{line}");
        }
        assert_eq!(require_support("listen").is_ok(), IS_SUPPORT);
        assert_eq!(require_team("connect").is_ok(), IS_TEAM);
    }
}
