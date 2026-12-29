//! What each DeskInvolve app may do. The flavour is a constant from `hbb_common::brand`, so
//! these answers cannot be changed by a file, a setting, the exe's name or the command line.

use hbb_common::{
    bail,
    brand::{IS_SUPPORT, IS_TEAM},
    ResultType,
};

pub const NOT_A_COMPUTER_ID: &str =
    "Please enter the ID shown in DeskInvolve Support on the other computer. It is a number.";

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
