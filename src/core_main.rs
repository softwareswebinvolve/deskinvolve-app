#[cfg(target_os = "windows")]
use crate::client::translate;
#[cfg(not(debug_assertions))]
#[cfg(not(any(target_os = "android", target_os = "ios")))]
use crate::platform::breakdown_callback;
#[cfg(not(debug_assertions))]
#[cfg(not(any(target_os = "android", target_os = "ios")))]
use base::platform::register_breakdown_handler;
use hbb_common::{config, log};
#[cfg(windows)]
use tauri_winrt_notification::{Duration, Sound, Toast};

#[macro_export]
macro_rules! my_println{
    ($($arg:tt)*) => {
        #[cfg(not(windows))]
        println!("{}", format_args!($($arg)*));
        #[cfg(windows)]
        crate::platform::message_box(
            &format!("{}", format_args!($($arg)*))
        );
    };
}

pub enum CoreMainAction {
    StartUi(Vec<String>),
    ExitFailure(hbb_common::anyhow::Error),
}

/// shared by flutter and sciter main function
///
/// [Note]
/// If it returns [`None`], then the process will terminate, and flutter gui will not be started.
/// If it returns [`Some`], the action determines whether to start the UI or report failure.
#[cfg(not(any(target_os = "android", target_os = "ios")))]
pub fn core_main() -> Option<CoreMainAction> {
    crate::other_servers::remember_own_path();
    // Before global_init: with drm its is_x11() can read Config (allow-drm-capture), and Config
    // loads from a path named after the custom client's app name. global_init's first two steps
    // run first, for the custom client: its signature check uses libsodium, and the probe child
    // must not get past its dispatch. global_init repeats both.
    #[cfg(all(target_os = "linux", feature = "drm"))]
    {
        crate::common::init_sodium();
        crate::platform::linux::dispatch_wayland_display_probe();
    }
    if !crate::common::global_init() {
        return None;
    }
    {
        let args: Vec<String> = std::env::args().skip(1).collect();
        if !crate::policy::command_line_allowed(&args) {
            // The arguments themselves may hold something private, so they are not repeated.
            eprintln!("{} does not have this command.", crate::get_app_name());
            return None;
        }
    }
    #[cfg(windows)]
    if !crate::platform::windows::bootstrap() {
        // return None to terminate the process
        return None;
    }
    let mut args = Vec::new();
    let mut flutter_args = Vec::new();
    let mut i = 0;
    let mut _is_elevate = false;
    let mut _is_run_as_system = false;
    let mut _is_flutter_invoke_new_connection = false;
    let mut no_server = false;
    let mut arg_exe = Default::default();
    for arg in std::env::args() {
        if i == 0 {
            arg_exe = arg;
        } else if i > 0 {
            #[cfg(feature = "flutter")]
            if arg == "--connect" {
                _is_flutter_invoke_new_connection = true;
            }
            if arg == "--elevate" {
                _is_elevate = true;
            } else if arg == "--run-as-system" {
                _is_run_as_system = true;
            } else if arg == "--no-server" {
                no_server = true;
            } else {
                args.push(arg);
            }
        }
        i += 1;
    }
    #[cfg(any(target_os = "linux", target_os = "windows"))]
    if args.is_empty() {
        #[cfg(target_os = "linux")]
        let should_check_start_tray = crate::check_process("--server", false);
        // We can use `crate::check_process("--server", false)` on Windows.
        // Because `--server` process is the System user's process. We can't get the arguments in `check_process()`.
        // We can assume that self service running means the server is also running on Windows.
        #[cfg(target_os = "windows")]
        let should_check_start_tray = crate::platform::is_self_service_running()
            && crate::platform::is_cur_exe_the_installed();
        if should_check_start_tray && !crate::check_process("--tray", true) {
            #[cfg(target_os = "linux")]
            hbb_common::allow_err!(crate::platform::check_autostart_config());
            hbb_common::allow_err!(crate::run_me(vec!["--tray"]));
        }
    }
    #[cfg(not(debug_assertions))]
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    register_breakdown_handler(breakdown_callback);
    #[cfg(target_os = "linux")]
    #[cfg(feature = "flutter")]
    {
        let (k, v) = ("LIBGL_ALWAYS_SOFTWARE", "1");
        if config::option2bool(
            "allow-always-software-render",
            &config::Config::get_option("allow-always-software-render"),
        ) {
            std::env::set_var(k, v);
        } else {
            std::env::remove_var(k);
        }
    }
    #[cfg(windows)]
    if args.contains(&"--connect".to_string()) || args.contains(&"--view-camera".to_string()) {
        base::platform::windows::start_cpu_performance_monitor();
    }
    #[cfg(feature = "flutter")]
    if _is_flutter_invoke_new_connection {
        let start = || {
            hbb_common::init_log(false, "");
            start_main_window(no_server);
        };
        return connect_from_here(std::env::args(), start).map(CoreMainAction::StartUi);
    }
    let click_setup = cfg!(windows) && args.is_empty() && crate::common::is_setup(&arg_exe);
    if click_setup && !config::is_disable_installation() {
        args.push("--install".to_owned());
        flutter_args.push("--install".to_string());
    }
    if args.contains(&"--noinstall".to_string()) {
        args.clear();
    }
    // The portable wrapper injects `--install` when its name ends with `install.exe`,
    // including `no-install.exe`. Drop the argument instead of exiting so disabled
    // clients can continue running as portable applications.
    if config::is_disable_installation() {
        args.retain(|arg| arg != "--install");
        flutter_args.retain(|arg| arg != "--install");
    }
    if args.len() > 0 {
        if args[0] == "--version" {
            println!("{}", crate::VERSION);
            return None;
        } else if args[0] == "--build-date" {
            println!("{}", crate::BUILD_DATE);
            return None;
        }
    }
    let mut log_name = "".to_owned();
    // Keep portable-service logs under a stable directory name.
    let has_portable_service_shmem_arg = args
        .iter()
        .any(|arg| arg.starts_with("--portable-service-shmem-name="));
    if has_portable_service_shmem_arg {
        log_name = "portable-service".to_owned();
    } else if args.len() > 0 && args[0].starts_with("--") {
        let name = args[0].replace("--", "");
        if !name.is_empty() {
            log_name = name;
        }
    }
    hbb_common::init_log(false, &log_name);

    // linux uni (url) go here.
    #[cfg(all(target_os = "linux", feature = "flutter"))]
    if args.len() > 0 && args[0].starts_with(&crate::get_uri_prefix()) {
        return try_send_by_dbus(args[0].clone()).map(CoreMainAction::StartUi);
    }

    #[cfg(windows)]
    if !crate::platform::is_installed() && (_is_elevate || _is_run_as_system) {
        crate::platform::elevate_or_run_as_system(click_setup, _is_elevate, _is_run_as_system);
        return None;
    }
    if opens_main_window(&args) {
        start_main_window(no_server);
    } else {
        #[cfg(any(target_os = "linux", target_os = "macos"))]
        // Root CLI management commands must talk to the user `--server` main IPC.
        // Example: `sudo rustdesk --option custom-rendezvous-server` should query the
        // user's IPC instead of root's `/tmp/<app>-0/ipc`; `connect()` still limits this
        // routing to empty-postfix main IPC only.
        let _user_main_ipc_scope = if crate::platform::is_installed()
            && is_root()
            && is_user_main_ipc_scope_cli_command(&args)
        {
            Some(crate::ipc::UserMainIpcScope::new())
        } else {
            None
        };

        #[cfg(windows)]
        {
            use crate::platform;
            if args[0] == "--uninstall" {
                if let Err(err) = platform::uninstall_me(true) {
                    log::error!("Failed to uninstall: {}", err);
                }
                return None;
            } else if args[0] == "--forget-permanent-access" {
                // The msi asks for this before it removes the program.
                platform::forget_permanent_access();
                return None;
            } else if args[0] == "--after-install" {
                if let Err(err) = platform::run_after_install() {
                    log::error!("Failed to after-install: {}", err);
                }
                return None;
            } else if args[0] == "--before-uninstall" {
                if let Err(err) = platform::run_before_uninstall() {
                    log::error!("Failed to before-uninstall: {}", err);
                }
                return None;
            } else if args[0] == "--silent-install" {
                if config::is_disable_installation() {
                    return None;
                }
                let (printer_override, debug) = parse_silent_install_args(&args);
                let options = platform::get_silent_install_options(printer_override);
                let res = platform::install_me(options, "".to_owned(), true, debug);
                let text = match res {
                    Ok(_) => translate("Installation Successful!".to_string()),
                    Err(err) => {
                        println!("Failed with error: {err}");
                        translate("Installation failed!".to_string())
                    }
                };
                Toast::new(Toast::POWERSHELL_APP_ID)
                    .title(&config::APP_NAME.read().unwrap())
                    .text1(&text)
                    .sound(Some(Sound::Default))
                    .duration(Duration::Short)
                    .show()
                    .ok();
                return None;
            } else if args[0] == "--uninstall-cert" {
                #[cfg(windows)]
                hbb_common::allow_err!(crate::platform::windows::uninstall_cert());
                return None;
            } else if args[0] == "--install-idd" {
                #[cfg(windows)]
                if crate::virtual_display_manager::is_virtual_display_supported() {
                    hbb_common::allow_err!(
                        crate::virtual_display_manager::rustdesk_idd::install_update_driver()
                    );
                }
                return None;
            } else if args[0] == "--portable-service" {
                crate::platform::elevate_or_run_as_system(
                    click_setup,
                    _is_elevate,
                    _is_run_as_system,
                );
                return None;
            } else if args[0] == "--uninstall-amyuni-idd" {
                #[cfg(windows)]
                hbb_common::allow_err!(
                    crate::virtual_display_manager::amyuni_idd::uninstall_driver()
                );
                return None;
            } else if args[0] == "--install-remote-printer" {
                #[cfg(windows)]
                if crate::platform::is_win_10_or_greater() {
                    match remote_printer::install_update_printer(&crate::get_app_name()) {
                        Ok(_) => {
                            log::info!("Remote printer installed/updated successfully");
                        }
                        Err(e) => {
                            log::error!("Failed to install/update the remote printer: {}", e);
                        }
                    }
                } else {
                    log::error!("Win10 or greater required!");
                }
                return None;
            } else if args[0] == "--uninstall-remote-printer" {
                #[cfg(windows)]
                if crate::platform::is_win_10_or_greater() {
                    remote_printer::uninstall_printer(&crate::get_app_name());
                    log::info!("Remote printer uninstalled");
                }
                return None;
            }
        }
        if args[0] == "--remove" {
            if args.len() == 2 {
                // sleep a while so that process of removed exe exit
                std::thread::sleep(std::time::Duration::from_secs(1));
                std::fs::remove_file(&args[1]).ok();
                return None;
            }
        } else if args[0] == "--tray" {
            hbb_common::config::Config::set_is_copy(true);
            if !crate::check_process("--tray", true) {
                crate::tray::start_tray();
            }
            return None;
        } else if args[0] == "--install-service" {
            log::info!("start --install-service");
            crate::platform::install_service();
            return None;
        } else if args[0] == "--uninstall-service" {
            log::info!("start --uninstall-service");
            crate::platform::uninstall_service(false, true);
            return None;
        } else if args[0] == "--service" {
            log::info!("start --service");
            crate::start_os_service();
            return None;
        } else if args[0] == "--server" {
            log::info!("start --server with user {}", crate::username());
            #[cfg(target_os = "linux")]
            {
                hbb_common::allow_err!(crate::platform::check_autostart_config());
                std::process::Command::new("pkill")
                    .arg("-f")
                    .arg(&format!("{} --tray", crate::get_app_name().to_lowercase()))
                    .status()
                    .ok();
                hbb_common::allow_err!(crate::run_me(vec!["--tray"]));
            }
            #[cfg(windows)]
            crate::privacy_mode::restore_reg_connectivity(true, false);
            #[cfg(any(target_os = "linux", target_os = "windows"))]
            {
                crate::start_server(true, false);
            }
            #[cfg(target_os = "macos")]
            {
                let handler = std::thread::spawn(move || crate::start_server(true, false));
                crate::tray::start_tray();
                // prevent server exit when encountering errors from tray
                hbb_common::allow_err!(handler.join());
            }
            return None;
        } else if args[0] == "--import-config" {
            if args.len() == 2 {
                let filepath;
                let path = std::path::Path::new(&args[1]);
                if !path.is_absolute() {
                    let mut cur = std::env::current_dir().unwrap();
                    cur.push(path);
                    filepath = cur.to_str().unwrap().to_string();
                } else {
                    filepath = path.to_str().unwrap().to_string();
                }
                import_config(&filepath);
            }
            return None;
        } else if args[0] == "--get-id" {
            println!("{}", crate::ipc::get_id());
            return None;
        } else if args[0] == "--check-hwcodec-config" {
            #[cfg(feature = "hwcodec")]
            crate::ipc::hwcodec_process();
            return None;
        } else if args[0] == "--terminal-helper" {
            // Terminal helper process - runs as user to create ConPTY
            // This is needed because ConPTY has compatibility issues with CreateProcessAsUserW
            #[cfg(target_os = "windows")]
            {
                let helper_args: Vec<String> = args[1..].to_vec();
                if let Err(e) = crate::server::terminal_helper::run_terminal_helper(&helper_args) {
                    log::error!("Terminal helper failed: {}", e);
                }
            }
            return None;
        } else if args[0] == "--cm" {
            // call connection manager to establish connections
            // meanwhile, return true to call flutter window to show control panel
            hbb_common::config::Config::set_is_copy(true);
            crate::ui_interface::start_option_status_sync();
        } else if args[0] == "--whiteboard" {
            #[cfg(not(any(target_os = "android", target_os = "ios")))]
            {
                crate::whiteboard::run();
            }
            return None;
        } else if args[0] == "-gtk-sudo" {
            // rustdesk service kill `rustdesk --` processes
            #[cfg(target_os = "linux")]
            if args.len() > 2 {
                crate::platform::gtk_sudo::exec();
            }
            return None;
        }
    }
    //_async_logger_holder.map(|x| x.flush());
    #[cfg(feature = "flutter")]
    return Some(CoreMainAction::StartUi(flutter_args));
    #[cfg(not(feature = "flutter"))]
    return Some(CoreMainAction::StartUi(args));
}

/// Without a command, or with a link: then the window asks before it connects.
fn opens_main_window(args: &[String]) -> bool {
    args.first().map_or(true, |first| {
        crate::common::is_empty_uni_link(first) || crate::policy::link_computer_id(first).is_some()
    })
}

/// What every main window needs behind it, however it was opened.
fn start_main_window(no_server: bool) {
    #[cfg(windows)]
    hbb_common::config::PeerConfig::preload_peers();
    std::thread::spawn(hbb_common::config::PeerConfig::forget_passwords);
    std::thread::spawn(move || crate::start_server(false, no_server));
}

/// `--connect`: a window that is open already takes it, or this process opens one.
#[cfg(feature = "flutter")]
fn connect_from_here(
    args: impl Iterator<Item = String>,
    start: impl FnOnce(),
) -> Option<Vec<String>> {
    let ui_args = core_main_invoke_new_connection(args)?;
    start();
    Some(ui_args)
}

fn import_config(path: &str) {
    use hbb_common::{config::*, get_exe_time, get_modified_time};
    let path2 = path.replace(".toml", "2.toml");
    let path2 = std::path::Path::new(&path2);
    let path = std::path::Path::new(path);
    log::info!("import config from {:?} and {:?}", path, path2);
    let config: Config = load_path(path.into());
    let config2: Config2 = load_path(path2.into());
    // Permanent access never comes from the settings of a user, which can hold an old copy: a new
    // install starts without it, and an update keeps what the service itself has.
    let (config, config2) = without_foreign_access(
        (config, config2),
        &load_path(Config::file()),
        &load_path(Config2::file()),
    );
    if config.is_empty() {
        log::info!("Empty source config, skipped");
        return;
    }
    if get_modified_time(&path) > get_modified_time(&Config::file())
        && get_modified_time(&path) < get_exe_time()
    {
        if store_path(Config::file(), config).is_err() {
            log::info!("config written");
        }
    }
    if get_modified_time(&path2) > get_modified_time(&Config2::file()) {
        if store_path(Config2::file(), config2).is_err() {
            log::info!("config2 written");
        }
    }
}

fn without_foreign_access(
    imported: (config::Config, config::Config2),
    own: &config::Config,
    own2: &config::Config2,
) -> (config::Config, config::Config2) {
    (
        imported.0.with_permanent_password_of(own),
        imported.1.with_trusted_devices_of(own2),
    )
}

#[cfg(test)]
mod import_tests {
    use super::*;
    use hbb_common::toml;

    #[test]
    fn a_link_opens_the_main_window_with_its_server() {
        let opens = |line: &str| {
            opens_main_window(&line.split_whitespace().map(str::to_owned).collect::<Vec<_>>())
        };
        assert!(opens(""));
        assert!(opens("deskinvolve://123456789"));
        assert!(opens("deskinvolve://connect/123456789"));
        for other in ["--server", "--cm", "--tray", "--install", "deskinvolve://123456789?password=x"] {
            assert!(!opens(other), "{other}");
        }
    }

    #[cfg(all(feature = "flutter", target_os = "macos"))]
    #[test]
    fn connect_starts_the_server_only_with_an_own_window() {
        use hbb_common::tokio;
        let _alone = crate::click_clock::ONE_AT_A_TIME
            .lock()
            .unwrap_or_else(|e| e.into_inner());
        crate::trusted_devices::tests::initialize_config();
        let line = || ["app", "--connect", "123456789"].map(str::to_owned).into_iter();
        let mut started = 0;
        assert!(connect_from_here(line(), || started += 1).is_some());
        assert_eq!(started, 1, "nobody has a window yet");

        let runtime = tokio::runtime::Runtime::new().unwrap();
        let mut window = runtime.block_on(crate::ipc::new_listener("_url")).unwrap();
        let taken = runtime.spawn(async move {
            let stream = window.next().await.unwrap().unwrap();
            crate::ipc::Connection::new(stream).next().await.unwrap()
        });
        assert!(connect_from_here(line(), || started += 1).is_none());
        assert_eq!(started, 1, "the other window has its own");
        // The tests have their own name for the app.
        let link = format!("{}connect/123456789", crate::get_uri_prefix());
        assert!(matches!(
            runtime.block_on(taken).unwrap(),
            Some(crate::ipc::Data::UrlLink(taken)) if taken == link
        ));
    }

    /// A link can hold a password that somebody has added to it.
    #[test]
    fn no_link_is_logged() {
        let sources = [
            include_str!("platform/delegate.rs"),
            include_str!("platform/windows.rs"),
            include_str!("common.rs"),
            include_str!("server.rs"),
            include_str!("../flutter/lib/main.dart"),
            include_str!("../flutter/lib/common.dart"),
        ];
        for line in sources.iter().flat_map(|source| source.lines()) {
            let logs = ["log::", "print!(", "println!(", "print(", "debugPrint", "NSLog"]
                .iter()
                .any(|log| line.contains(log));
            for private in ["theurl", "url)", "{url}", "data_zero", "$args", "initialLink", "links error: $"] {
                assert!(!(logs && line.contains(private)), "{line}");
            }
        }
    }

    /// What the windows tell each other can hold a password or a token.
    #[test]
    fn no_message_between_windows_is_logged_with_its_content() {
        let sources = [
            include_str!("../flutter/lib/desktop/pages/desktop_home_page.dart"),
            include_str!("../flutter/lib/desktop/pages/remote_tab_page.dart"),
            include_str!("../flutter/lib/desktop/pages/file_manager_tab_page.dart"),
            include_str!("../flutter/lib/desktop/pages/view_camera_tab_page.dart"),
            include_str!("../flutter/lib/desktop/pages/terminal_tab_page.dart"),
            include_str!("../flutter/lib/desktop/pages/port_forward_tab_page.dart"),
        ];
        for source in sources {
            assert!(source.contains("call.arguments"), "still the right file");
            // Inside a text, so on its way to a log.
            for private in ["${call.arguments", "$args", "$call\"", "$call "] {
                assert!(!source.contains(private), "{private}");
            }
        }
    }

    #[test]
    fn permanent_access_is_never_imported_from_a_user() {
        let settings = |id: &str, password: &str| -> config::Config {
            toml::from_str(&format!(
                "id = '{id}'\npassword = '{password}'\nsalt = 'salt-{id}'"
            ))
            .unwrap()
        };
        let devices = |v2: &str| -> config::Config2 {
            toml::from_str(&format!("trusted_devices = 'x{v2}'\ntrusted_devices_v2 = '{v2}'")).unwrap()
        };
        let text = |c: &(config::Config, config::Config2)| {
            toml::to_string(&c.0).unwrap() + &toml::to_string(&c.1).unwrap()
        };
        let user = || (settings("user", "old-secret"), devices("old-device"));

        let fresh = without_foreign_access(user(), &Default::default(), &Default::default());
        assert_eq!(fresh.0.id, "user", "the ID may stay");
        for gone in ["old-secret", "salt-user", "old-device"] {
            assert!(!text(&fresh).contains(gone), "{gone}");
        }

        let own = (settings("service", "own-secret"), devices("own-device"));
        let update = text(&without_foreign_access(user(), &own.0, &own.1));
        assert!(update.contains("own-secret") && update.contains("own-device"));
        assert!(update.contains("salt-service"));
        assert!(!update.contains("old-secret") && !update.contains("old-device"));
    }
}

/// invoke a new connection
///
/// [Note]
/// this is for invoke new connection from dbus.
/// If it returns [`None`], then the process will terminate, and flutter gui will not be started.
/// If it returns [`Some`], then the process will continue, and flutter gui will be started.
#[cfg(feature = "flutter")]
fn core_main_invoke_new_connection(mut args: impl Iterator<Item = String>) -> Option<Vec<String>> {
    let mut authority = None;
    let mut id = None;
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--connect" => {
                authority = Some((&arg.to_string()[2..]).to_owned());
                id = args.next();
            }
            _ => {}
        }
    }
    let mut uni_links = Default::default();
    if let Some(authority) = authority {
        if let Some(id) = id {
            // Checked again by the window that receives it, which asks before connecting.
            uni_links = format!("{}{}/{}", crate::get_uri_prefix(), authority, id);
        }
    }
    if uni_links.is_empty() {
        return None;
    }

    #[cfg(target_os = "linux")]
    return try_send_by_dbus(uni_links);

    #[cfg(windows)]
    {
        use winapi::um::winuser::WM_USER;
        let res = crate::platform::send_message_to_hnwd(
            &crate::platform::FLUTTER_RUNNER_WIN32_WINDOW_CLASS,
            &crate::get_app_name(),
            (WM_USER + 2) as _, // referred from unilinks desktop pub
            uni_links.as_str(),
            false,
        );
        return if res { None } else { Some(Vec::new()) };
    }
    #[cfg(target_os = "macos")]
    {
        return if let Err(_) = crate::ipc::send_url_scheme(uni_links) {
            Some(Vec::new())
        } else {
            None
        };
    }
}

#[cfg(all(target_os = "linux", feature = "flutter"))]
fn try_send_by_dbus(uni_links: String) -> Option<Vec<String>> {
    use crate::dbus::invoke_new_connection;

    match invoke_new_connection(uni_links) {
        Ok(()) => {
            return None;
        }
        Err(err) => {
            log::error!("{}", err.as_ref());
            // return Some to invoke this url by self
            return Some(Vec::new());
        }
    }
}

#[cfg(not(any(target_os = "android", target_os = "ios")))]
fn is_root() -> bool {
    #[cfg(windows)]
    {
        return crate::platform::is_elevated(None).unwrap_or_default()
            || crate::platform::is_root();
    }
    #[allow(unreachable_code)]
    crate::platform::is_root()
}

#[cfg(any(target_os = "linux", target_os = "macos"))]
fn is_user_main_ipc_scope_cli_command(args: &[String]) -> bool {
    matches!(
        args.first().map(String::as_str),
        Some("--get-id")
    )
}

#[cfg(windows)]
fn parse_silent_install_args(args: &[String]) -> (Option<bool>, bool) {
    let mut printer_override = None;
    let mut debug = false;

    for arg in args.iter().skip(1) {
        match arg.as_str() {
            "printer=1" => printer_override = Some(true),
            "printer=0" => printer_override = Some(false),
            "debug" => debug = true,
            _ => {}
        }
    }

    (printer_override, debug)
}
