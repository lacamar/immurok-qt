use std::path::PathBuf;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use immurok_client::DaemonClient;
use immurok_qt::ops;
use serde_json::{Value, json};

mod common;
use common::{KEYS, settings, toggle_each_setting_and_restore};

const SSH_BLOCK: &str = "# >>> immurok managed";

struct RestoreOnDrop(Value);

impl Drop for RestoreOnDrop {
    fn drop(&mut self) {
        for (name, _) in KEYS {
            let _ = ops::run("set_setting", &json!({"key": name, "on": self.0[name]}));
        }
    }
}

fn ssh_config_path() -> PathBuf {
    PathBuf::from(std::env::var("HOME").unwrap()).join(".ssh/config")
}

fn read_ssh_config() -> String {
    std::fs::read_to_string(ssh_config_path()).unwrap_or_default()
}

fn back_up_live_state() -> (Value, String) {
    let settings = settings();
    assert!(settings.is_object(), "no settings: {settings}");
    let ssh_config = read_ssh_config();
    let state_home = std::env::var("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(std::env::var("HOME").unwrap()).join(".local/state"));
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();
    let dir = state_home
        .join("immurok-qt/live-test")
        .join(stamp.to_string());
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("settings.json"), settings.to_string()).unwrap();
    std::fs::write(dir.join("ssh_config"), &ssh_config).unwrap();
    eprintln!("backup: {}", dir.display());
    (settings, ssh_config)
}

fn wait_for_ssh_block(present: bool) {
    let deadline = Instant::now() + Duration::from_secs(10);
    while read_ssh_config().contains(SSH_BLOCK) != present {
        assert!(
            Instant::now() < deadline,
            "ssh block present={present} never reached"
        );
        std::thread::sleep(Duration::from_millis(100));
    }
}

#[test]
#[ignore = "changes the settings of the live immurok daemon"]
fn live_daemon_toggles_each_setting() {
    let (before, ssh_config) = back_up_live_state();
    let _restore = RestoreOnDrop(before.clone());

    let reply = DaemonClient::connect()
        .unwrap()
        .send("SET:BOGUS:1")
        .unwrap();
    assert!(reply.starts_with("ERROR"), "bogus key accepted: {reply}");
    assert_eq!(settings(), before);

    toggle_each_setting_and_restore();

    let ssh_on = before["ssh"].as_bool().unwrap();
    for on in [!ssh_on, ssh_on] {
        ops::run("set_setting", &json!({"key": "ssh", "on": on})).unwrap();
        wait_for_ssh_block(on);
    }
    assert_eq!(settings(), before);
    assert_eq!(read_ssh_config(), ssh_config);
}
