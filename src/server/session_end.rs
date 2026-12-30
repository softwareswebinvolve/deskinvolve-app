//! Tells a connection that the person here ends it, past everything that waits in its own queues.
//! Its loop can hang in a send for as long as the caller reads nothing.

use hbb_common::{
    bail,
    tokio::{self, sync::watch},
    ResultType,
};
use std::{collections::HashMap, future::Future, sync::Mutex, time::Duration};

/// How it ends. The same as when the loop finds the message in its queue.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct End {
    /// The caller is told that it was on purpose, so their app does not try again.
    pub tell: bool,
    /// The screen is locked, if the caller had asked for that.
    pub lock: bool,
    /// The person used the window, so an unread chat does not keep it open.
    pub seen: bool,
}

/// "Disconnect" and the X.
pub const DISCONNECT: End = End {
    tell: true,
    lock: true,
    seen: true,
};
/// The window was closed by the system, so the caller may come back.
#[cfg(target_os = "linux")]
pub const WINDOW_CLOSED: End = End {
    tell: false,
    lock: true,
    seen: true,
};
pub const WINDOW_LOST: End = End {
    tell: false,
    lock: false,
    seen: false,
};
/// Access as a whole was ended here.
pub const ACCESS_ENDED: End = End {
    tell: true,
    lock: true,
    seen: false,
};
/// "Turn off".
pub const TURNED_OFF: End = End {
    tell: true,
    lock: false,
    seen: false,
};

/// For the send that is under way when it ends.
const FINISH: Duration = Duration::from_secs(1);

lazy_static::lazy_static! {
    static ref CONNS: Mutex<HashMap<i32, watch::Sender<Option<End>>>> = Default::default();
}

/// The first reason counts. Never waits.
pub fn end(conn_id: i32, how: End) {
    if let Some(conn) = CONNS.lock().unwrap().get(&conn_id) {
        conn.send_if_modified(|end| {
            let first = end.is_none();
            end.get_or_insert(how);
            first
        });
    }
}

/// The connection's side of it.
pub struct EndSignal {
    conn_id: i32,
    end: watch::Receiver<Option<End>>,
    /// A message was cut off, so nothing more can be sent.
    cut_off: bool,
}

impl EndSignal {
    pub fn new(conn_id: i32) -> Self {
        let (sender, end) = watch::channel(None);
        CONNS.lock().unwrap().insert(conn_id, sender);
        Self {
            conn_id,
            end,
            cut_off: false,
        }
    }

    pub fn get(&self) -> Option<End> {
        *self.end.borrow()
    }

    pub fn cut_off(&self) -> bool {
        self.cut_off
    }

    pub async fn wait(&mut self) {
        let gone = self.end.wait_for(|end| end.is_some()).await.is_err();
        if gone {
            std::future::pending::<()>().await;
        }
    }

    /// Sends something to the caller, unless the person here has ended the connection. What is
    /// under way then gets a moment, so that a slow caller can still be told why it ends.
    pub async fn or<T>(&mut self, send: impl Future<Output = ResultType<T>>) -> ResultType<T> {
        if self.get().is_none() {
            tokio::pin!(send);
            tokio::select! {
                biased;
                _ = self.wait() => {}
                sent = &mut send => return sent,
            }
            if let Ok(sent) = tokio::time::timeout(FINISH, send).await {
                return sent;
            }
            self.cut_off = true;
        }
        bail!("ended here")
    }
}

impl Drop for EndSignal {
    fn drop(&mut self) {
        CONNS.lock().unwrap().remove(&self.conn_id);
    }
}
