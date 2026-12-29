use librustdesk::*;

#[cfg(not(target_os = "macos"))]
fn main() {}

#[cfg(target_os = "macos")]
fn main() {
    hbb_common::init_log(false, "service");
    // Packaging looks for it, so that no older service gets into the app.
    hbb_common::log::info!("service built from {}", env!("DESKINVOLVE_COMMIT"));
    crate::start_os_service();
}
