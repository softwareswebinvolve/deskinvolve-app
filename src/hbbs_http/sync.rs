//! Upstream reports every computer to an API server here (heartbeat, system information) and
//! takes settings and disconnect orders from its answers. DeskInvolve has none of that, so what
//! is left are the two functions the rest of the code asks.

#[cfg(not(target_os = "ios"))]
use hbb_common::tokio::sync::broadcast;

#[cfg(not(target_os = "ios"))]
lazy_static::lazy_static! {
    // Never sends: it only lives so that receivers wait instead of ending.
    static ref SENDER: broadcast::Sender<Vec<i32>> = broadcast::channel(1).0;
}

#[cfg(not(target_os = "ios"))]
pub fn signal_receiver() -> broadcast::Receiver<Vec<i32>> {
    SENDER.subscribe()
}

#[allow(unused)]
#[cfg(not(target_os = "ios"))]
pub fn is_pro() -> bool {
    false
}
