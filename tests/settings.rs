use std::collections::HashMap;
use std::io::{BufRead, BufReader, Write};
use std::os::unix::net::UnixListener;
use std::sync::{Arc, Mutex};

use immurok_qt::ops;
use serde_json::json;

mod common;
use common::{KEYS, toggle_each_setting_and_restore};

fn settings_reply(state: &HashMap<&str, bool>) -> String {
    let fields: Vec<String> = KEYS
        .iter()
        .map(|(name, _)| format!("{name}={}", u8::from(state[name])))
        .collect();
    format!("OK:{}", fields.join(":"))
}

fn fake_daemon(path: &std::path::Path) {
    let listener = UnixListener::bind(path).unwrap();
    let state = Arc::new(Mutex::new(
        KEYS.iter()
            .map(|(name, _)| (*name, false))
            .collect::<HashMap<_, _>>(),
    ));
    std::thread::spawn(move || {
        for stream in listener.incoming() {
            let mut stream = stream.unwrap();
            let mut request = String::new();
            BufReader::new(&stream).read_line(&mut request).unwrap();
            let mut state = state.lock().unwrap();
            let reply = match request.trim().split(':').collect::<Vec<_>>()[..] {
                ["STATUS"] => "STATUS:0::0::0".to_string(),
                ["GET", "SETTINGS"] => settings_reply(&state),
                ["SET", wire, value] => match KEYS.iter().find(|(_, w)| *w == wire) {
                    Some((name, _)) => {
                        state.insert(name, value == "1");
                        "OK:SET".to_string()
                    }
                    None => "ERROR:UNKNOWN_SETTING".to_string(),
                },
                _ => "ERROR:UNSUPPORTED".to_string(),
            };
            let _ = writeln!(stream, "{reply}");
        }
    });
}

#[test]
fn set_setting_toggles_each_key() {
    let dir = tempfile::tempdir().unwrap();
    let socket = dir.path().join("daemon.sock");
    fake_daemon(&socket);
    unsafe { std::env::set_var("XDG_CONFIG_HOME", dir.path()) };
    unsafe { std::env::set_var("IMMUROK_SOCKET", &socket) };
    toggle_each_setting_and_restore();
    assert_eq!(
        ops::run("set_setting", &json!({"key": "bogus", "on": true})),
        Err("unknown setting bogus".to_string())
    );
}
