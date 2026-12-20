use std::cell::RefCell;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use immurok_qt::ops;
use serde_json::{Value, json};

fn home() -> PathBuf {
    PathBuf::from(std::env::var("HOME").unwrap())
}

fn device_state() -> Value {
    let poll = ops::run("poll", &Value::Null).unwrap();
    json!({
        "settings": poll["settings"],
        "paired": poll["paired"],
        "slots": poll["slots"],
        "fingerprints": ops::run("fp_list", &Value::Null).unwrap(),
        "keys": ops::run("keys_list", &Value::Null).unwrap(),
    })
}

fn back_up(state: &Value) -> PathBuf {
    let state_home = std::env::var("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| home().join(".local/state"));
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();
    let dir = state_home
        .join("immurok-qt/live-test")
        .join(format!("firmware-{stamp}"));
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(
        dir.join("device.json"),
        serde_json::to_string_pretty(state).unwrap(),
    )
    .unwrap();
    let fwupdate = home().join(".immurok/fwupdate");
    for name in ["last-check.json", "pending.json"] {
        let _ = std::fs::copy(fwupdate.join(name), dir.join(name));
    }
    eprintln!("backup: {}", dir.display());
    dir
}

#[test]
#[ignore = "flashes new firmware onto the live immurok device"]
fn live_device_updates_firmware_and_keeps_state() {
    let before = device_state();
    assert!(before["settings"].is_object(), "no settings: {before}");
    assert_eq!(before["paired"], json!(true), "device not paired");
    let backup = back_up(&before);
    assert!(backup.join("device.json").is_file());

    let check = ops::run("fw_check", &json!({"force": true})).unwrap();
    eprintln!("check: {check}");
    assert_eq!(check["update"], json!(true), "no update offered: {check}");
    let target = check["target"].as_str().unwrap().to_string();
    let old_version = check["device"].as_str().unwrap().to_string();

    let ctl = ops::register(1, "fw_update");
    let events = RefCell::new(Vec::new());
    let result = ops::run_stream("fw_update", &Value::Null, &ctl, &|ev| {
        eprintln!("progress: {ev}");
        events.borrow_mut().push(ev);
    });
    ops::unregister(1);
    let result = result.unwrap();
    eprintln!("result: {result}");
    assert_eq!(result["version"], json!(target));
    assert!(!ops::fw_updating());

    let after_check = ops::run("fw_check", &json!({"force": true})).unwrap();
    eprintln!("after: {after_check}");
    assert_eq!(after_check["update"], json!(false), "{after_check}");
    let new_version = after_check["device"].as_str().unwrap();
    assert_ne!(new_version, old_version);
    assert!(
        new_version.starts_with(&target),
        "{new_version} vs {target}"
    );

    let events = events.into_inner();
    let peak = events
        .iter()
        .filter_map(|ev| ev["fraction"].as_f64())
        .fold(0.0, f64::max);
    assert!(peak > 0.99, "transfer peaked at {peak}");
    assert_eq!(device_state(), before);
}
