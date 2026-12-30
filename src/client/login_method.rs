use super::LoginConfigHandler;

#[derive(Default, PartialEq, Eq)]
pub(super) enum LoginMethod {
    #[default]
    Automatic,
    RequestApproval,
}

impl LoginConfigHandler {
    pub(crate) fn set_login_method(&mut self, method: &str) -> bool {
        self.login_method = match method {
            "request-approval" => LoginMethod::RequestApproval,
            _ => return false,
        };
        true
    }

    pub(crate) fn skips_saved_password(&self) -> bool {
        self.login_method != LoginMethod::Automatic
    }

    pub(crate) fn get_login_method(&self) -> &'static str {
        match self.login_method {
            LoginMethod::Automatic => "",
            LoginMethod::RequestApproval => "request-approval",
        }
    }
}

#[cfg(all(test, feature = "flutter"))]
mod tests {
    use crate::{client, flutter::FlutterHandler, ui_session_interface::Session};
    use base::message_proto::{Hash, Message, PeerInfo};
    use hbb_common::{
        config::{Config, PeerConfig},
        protobuf::Message as _, rendezvous_proto::ConnType, tcp::FramedStream,
        tokio, Stream,
    };

    async fn connection() -> (Stream, Stream) {
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        let client = tokio::net::TcpStream::connect(addr).await.unwrap();
        let (socket, addr) = listener.accept().await.unwrap();
        (
            Stream::Tcp(FramedStream::from(client, listener.local_addr().unwrap())),
            Stream::Tcp(FramedStream::from(socket, addr)),
        )
    }

    async fn received_password(peer: &mut Stream) -> Vec<u8> {
        let bytes = peer.next_timeout(3000).await.unwrap().unwrap();
        Message::parse_from_bytes(&bytes)
            .unwrap()
            .login_request()
            .password
            .to_vec()
    }

    #[test]
    fn session_creation_initializes_login_method() {
        if hbb_common::brand::IS_SUPPORT {
            return; // the Support app creates no sessions, see `flutter::session_add`
        }
        let remote_id = hbb_common::config::LocalConfig::get_remote_id();
        for method in ["", "request-approval"] {
            let session_id = uuid::Uuid::new_v4();
            let result = crate::flutter_ffi::session_add_sync(
                session_id,
                format!("login-method-init-{}", session_id),
                false,
                false,
                false,
                false,
                false,
                false,
                String::new(),
                false,
                None,
                method.to_owned(),
            );
            let monitor_session_id = uuid::Uuid::new_v4();
            let monitor_result = crate::flutter_ffi::session_add_existed_sync(
                format!("login-method-init-{}", session_id),
                monitor_session_id,
                vec![0],
                false,
            );
            let methods = [session_id, monitor_session_id].map(|id| {
                crate::flutter_ffi::session_get_common_sync(
                    id,
                    "login_method".to_owned(),
                    String::new(),
                )
                .0
            });
            crate::flutter::sessions::remove_session_by_session_id(&monitor_session_id);
            let session = crate::flutter::sessions::remove_session_by_session_id(&session_id);
            hbb_common::config::LocalConfig::set_remote_id(&remote_id);
            assert!(result.0.is_empty(), "{}", result.0);
            assert!(monitor_result.0.is_empty(), "{}", monitor_result.0);
            assert_eq!(methods, [Some(method.to_owned()), Some(method.to_owned())]);
            let session = session.unwrap();
            let request = session
                .lc
                .read()
                .unwrap()
                .create_login_msg(String::new(), String::new(), vec![1; 32]);
            assert_eq!(
                request.login_request().password.is_empty(),
                method == "request-approval"
            );
        }
    }

    #[tokio::test]
    async fn configured_passwords_are_skipped_only_for_the_selected_connection() {
        if hbb_common::brand::IS_SUPPORT {
            return; // the Support app opens no connections, see `policy::require_team`
        }
        for conn_type in [
            ConnType::DEFAULT_CONN,
            ConnType::FILE_TRANSFER,
            ConnType::VIEW_CAMERA,
            ConnType::PORT_FORWARD,
            ConnType::RDP,
            ConnType::TERMINAL,
        ] {
            for skip in [false, true] {
                let session = Session::<FlutterHandler>::default();
                {
                    let mut lc = session.lc.write().unwrap();
                    lc.id = format!("skip-saved-password-test-{}", uuid::Uuid::new_v4());
                    lc.conn_type = conn_type;
                    lc.config.password = vec![1; 32];
                    lc.password = vec![2; 32];
                    lc.shared_password = Some("shared password".into());
                    let token = lc.get_conn_token();
                    if skip {
                        assert!(lc.set_login_method("request-approval"));
                    }
                    assert_eq!(lc.get_conn_token(), token);
                    let request = lc.create_login_msg(String::new(), String::new(), vec![4; 32]);
                    assert_eq!(request.login_request().password.is_empty(), skip);
                }
                let (mut stream, mut peer) = connection().await;
                assert!(
                    client::handle_hash(
                        session.lc.clone(),
                        "preset password",
                        Hash {
                            salt: "salt".into(),
                            challenge: "challenge".into(),
                            ..Default::default()
                        },
                        &session,
                        &mut Default::default(),
                        &mut stream,
                    )
                    .await
                );
                let password = received_password(&mut peer).await;
                assert_eq!(password.is_empty(), skip);
            }
        }
    }

    #[tokio::test]
    async fn no_windows_password_leaves_this_computer() {
        if hbb_common::brand::IS_SUPPORT {
            return; // the Support app opens no connections, see `policy::require_team`
        }
        let session = Session::<FlutterHandler>::default();
        {
            let mut lc = session.lc.write().unwrap();
            lc.conn_type = ConnType::TERMINAL;
            assert!(lc.set_login_method("request-approval"));
        }
        let (mut stream, mut peer) = connection().await;
        let mut trust = Default::default();
        assert!(
            client::handle_hash(
                session.lc.clone(),
                "preset password",
                Hash::default(),
                &session,
                &mut trust,
                &mut stream,
            )
            .await
        );
        peer.next_timeout(3000).await.unwrap().unwrap();
        client::handle_login_from_ui(
            session.lc.clone(),
            "administrator".into(),
            "os password".into(),
            String::new(),
            false,
            &mut trust,
            &mut stream,
        )
        .await
        .unwrap();
        let bytes = peer.next_timeout(3000).await.unwrap().unwrap();
        let message = Message::parse_from_bytes(&bytes).unwrap();
        let login = message.login_request();
        assert!(login.password.is_empty());
        assert!(login.os_login.username.is_empty() && login.os_login.password.is_empty());
        let sent = String::from_utf8_lossy(&bytes).to_string();
        assert!(!sent.contains("administrator") && !sent.contains("os password"));
    }

    #[tokio::test]
    async fn rule_12_passwords_are_neither_saved_nor_read() {
        // Other tests rename the app once, which moves the folder of the settings.
        crate::trusted_devices::tests::initialize_config();
        if hbb_common::brand::IS_SUPPORT {
            return; // the Support app opens no connections, see `policy::require_team`
        }
        let id = format!("rule-12-{}", uuid::Uuid::new_v4());
        let path = Config::path(format!("peers/{id}.toml"));
        let on_disk = || std::fs::read_to_string(&path).unwrap();
        // As an older version left it.
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(&path, "password = [115, 101, 99, 114, 101, 116]\n").unwrap();

        let session = Session::<FlutterHandler>::default();
        session.lc.write().unwrap().initialize(
            id.clone(),
            ConnType::DEFAULT_CONN,
            None,
            false,
            None,
            None,
            None,
            "",
        );
        let (mut stream, mut peer) = connection().await;
        let mut trust = Default::default();
        let hash = Hash::default();
        assert!(
            client::handle_hash(
                session.lc.clone(),
                "",
                hash,
                &session,
                &mut trust,
                &mut stream
            )
            .await
        );
        assert!(received_password(&mut peer).await.is_empty());

        // Typed, and "remember" from whoever may still ask for it.
        client::handle_login_from_ui(
            session.lc.clone(),
            String::new(),
            String::new(),
            "their password".into(),
            true,
            &mut trust,
            &mut stream,
        )
        .await
        .unwrap();
        assert!(!received_password(&mut peer).await.is_empty());
        let mut lc = session.lc.write().unwrap();
        lc.password_source = client::PasswordSource::PersonalAb(lc.password.clone());
        lc.handle_peer_info(&PeerInfo::default());
        assert!(!lc.password.is_empty(), "needed to connect again");
        assert!(lc.config.password.is_empty());
        assert!(on_disk().contains("password = []"), "{}", on_disk());
        assert!(PeerConfig::load(&id).password.is_empty());
        PeerConfig::remove(&id);
    }
}
