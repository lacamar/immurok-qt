use std::collections::HashMap;
use std::io::{BufRead, BufReader, Write};
use std::os::unix::net::UnixListener;
use std::sync::{Arc, Mutex};

use immurok_qt::ops;
use serde_json::{Value, json};

const KEYS: [(&str, &str); 5] = [
    ("sudo", "UNLOCK_SUDO"),
    ("polkit", "UNLOCK_POLKIT"),
    ("screen", "UNLOCK_SCREEN"),
    ("lock", "LOCK_SCREEN"),
    ("ssh", "SSH_TAKEOVER"),
];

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

fn settings() -> Value {
    ops::run("poll", &Value::Null).unwrap()["settings"].clone()
}

fn toggle_each_setting_and_restore() {
    let before = settings();
    assert!(before.is_object(), "no settings: {before}");
    for (name, _) in KEYS {
        let original = before[name].as_bool().unwrap();
        for on in [!original, original] {
            ops::run("set_setting", &json!({"key": name, "on": on})).unwrap();
            assert_eq!(settings()[name], json!(on), "{name} -> {on}");
        }
    }
    assert_eq!(settings(), before);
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

#[test]
#[ignore = "changes the settings of the live immurok daemon"]
fn live_daemon_toggles_each_setting() {
    toggle_each_setting_and_restore();
}
