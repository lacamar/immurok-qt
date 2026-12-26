use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use immurok_qt::ops;
use serde_json::{Value, json};

const ATTEMPTS: u32 = 3;
const START_LIMIT_MS: &str = "900000";
const GATE_LIMIT_MS: &str = "40000";
const TOUCH_COOLDOWN: Duration = Duration::from_secs(12);
const OTP: &str = "qt-live-otp";
const OTP_FILE: &str = "qt-live-file";
const API: &str = "qt-live-api";
const SSH_GENERATED: &str = "qt-live-gen";
const SSH_IMPORTED: &str = "qt-live-imp";
const TEST_KEYS: [(&str, &str); 5] = [
    ("otp", OTP),
    ("otp", OTP_FILE),
    ("api", API),
    ("ssh", SSH_GENERATED),
    ("ssh", SSH_IMPORTED),
];
const OTP_SECRET: &str = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";
const API_VALUE: &str = "live-test-value";

struct DeleteTestKeysOnDrop;

impl Drop for DeleteTestKeysOnDrop {
    fn drop(&mut self) {
        for (category, name) in TEST_KEYS {
            while find(category, name).is_some() && delete(category, name).is_ok() {}
        }
    }
}

fn keys() -> Value {
    ops::run("keys_list", &Value::Null).unwrap()
}

fn find(category: &str, name: &str) -> Option<Value> {
    keys()["entries"]
        .as_array()?
        .iter()
        .find(|e| e["name"] == name && e["category"].as_str() == Some(category))
        .cloned()
}

fn notify_send(limit_ms: &str, args: &[&str]) -> Option<String> {
    let sent = Command::new("notify-send")
        .args(["-a", "immurok", "-u", "critical", "-t", limit_ms])
        .args(args)
        .output()
        .ok()?;
    let reply = String::from_utf8(sent.stdout).ok()?;
    Some(reply.trim().to_string())
}

fn wait_for_person() {
    eprintln!("select Start in the desktop notification");
    let body = "Select Start when you are at the IK-1. Then touch it at each prompt.";
    let choice = notify_send(
        START_LIMIT_MS,
        &["-A", "start=Start", "Live key test", body],
    );
    assert_eq!(choice.as_deref(), Some("start"), "nobody selected Start");
}

fn with_touch<T: std::fmt::Debug>(
    action: &str,
    attempt: impl Fn() -> Result<T, String>,
) -> Result<T, String> {
    let mut result = Err("no attempt".to_string());
    for _ in 0..ATTEMPTS {
        eprintln!("touch needed: {action}");
        let prompt = notify_send(GATE_LIMIT_MS, &["-p", "Touch the IK-1 now", action]);
        result = attempt();
        if let Some(id) = prompt.and_then(|id| id.parse::<u32>().ok()) {
            let _ = ops::run("notify_close", &json!({"id": id}));
        }
        eprintln!("{action}: {result:?}");
        let touch_missed = result.as_ref().is_err_and(|e| e.contains("FP-gate"));
        if !touch_missed {
            break;
        }
    }
    result
}

fn run_with_touch(op: &str, args: Value) -> Value {
    with_touch(&format!("{op} {}", args["name"]), || ops::run(op, &args)).unwrap()
}

fn delete(category: &str, name: &str) -> Result<Value, String> {
    with_touch(&format!("delete {name}"), || {
        let entry = find(category, name).ok_or("entry not listed")?;
        ops::run(
            "key_delete",
            &json!({"category": category, "index": entry["index"]}),
        )
    })
}

fn back_up(state: &Value) {
    let state_home = std::env::var("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(std::env::var("HOME").unwrap()).join(".local/state"));
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();
    let dir = state_home
        .join("immurok-qt/live-test")
        .join(format!("keys-{stamp}"));
    std::fs::create_dir_all(&dir).unwrap();
    let poll = ops::run("poll", &Value::Null).unwrap();
    let backup = json!({"keys": state, "poll": poll});
    std::fs::write(dir.join("device.json"), backup.to_string()).unwrap();
    eprintln!("backup: {}", dir.display());
}

fn create_ssh_key(path: &Path) -> String {
    let status = Command::new("ssh-keygen")
        .args(["-q", "-t", "ecdsa", "-b", "256", "-N", "", "-f"])
        .arg(path)
        .status()
        .unwrap();
    assert!(status.success());
    let public = std::fs::read_to_string(path.with_extension("pub")).unwrap();
    public.split_whitespace().nth(1).unwrap().to_string()
}

fn import_otp_file(path: &Path) -> Result<Value, String> {
    let ctl = ops::register(1, "otp_import");
    let result = ops::run_stream("otp_import", &json!({"path": path}), &ctl, &|event| {
        eprintln!("otp import: {event}");
    });
    ops::unregister(1);
    let result = result?;
    if result["imported"] == 1 {
        Ok(result)
    } else {
        Err(result.to_string())
    }
}

#[test]
#[ignore = "adds and deletes keys on the live immurok device"]
fn live_device_adds_imports_and_deletes_keys() {
    let before = keys();
    for (category, name) in TEST_KEYS {
        assert!(find(category, name).is_none(), "{name} already exists");
    }
    back_up(&before);
    let files = tempfile::tempdir().unwrap();
    wait_for_person();
    let _cleanup = DeleteTestKeysOnDrop;

    run_with_touch(
        "key_add_otp",
        json!({"name": OTP, "service": "qt-live", "secret": OTP_SECRET}),
    );
    assert_eq!(find("otp", OTP).unwrap()["service"], "qt-live");
    let code = run_with_touch("key_get", json!({"category": "otp", "name": OTP}));
    let code = code.as_str().unwrap();
    assert!(code.len() == 6 && code.bytes().all(|b| b.is_ascii_digit()));
    delete("otp", OTP).unwrap();
    assert_eq!(keys(), before);

    let otp_file = files.path().join("otp.csv");
    let uri = format!("otpauth://totp/{OTP_FILE}?secret={OTP_SECRET}\n");
    std::fs::write(&otp_file, uri).unwrap();
    let preview = ops::run("otp_import_read", &json!({"path": otp_file})).unwrap();
    assert_eq!(preview, json!({"count": 1, "skipped": 0}));
    with_touch("import the OTP file", || import_otp_file(&otp_file)).unwrap();
    assert!(find("otp", OTP_FILE).is_some());
    delete("otp", OTP_FILE).unwrap();
    assert_eq!(keys(), before);

    run_with_touch("key_add_api", json!({"name": API, "value": API_VALUE}));
    let value = run_with_touch("key_get", json!({"category": "api", "name": API}));
    assert_eq!(value, API_VALUE);
    delete("api", API).unwrap();
    assert_eq!(keys(), before);

    std::thread::sleep(TOUCH_COOLDOWN);
    run_with_touch("key_generate_ssh", json!({"name": SSH_GENERATED}));
    let line = find("ssh", SSH_GENERATED).unwrap()["line"].clone();
    assert!(line.as_str().unwrap().starts_with("ecdsa-sha2-nistp256 A"));
    delete("ssh", SSH_GENERATED).unwrap();
    assert_eq!(keys(), before);

    let ssh_file = files.path().join("id_ecdsa");
    let public = create_ssh_key(&ssh_file);
    run_with_touch(
        "key_import_ssh",
        json!({"name": SSH_IMPORTED, "path": ssh_file}),
    );
    let line = find("ssh", SSH_IMPORTED).unwrap()["line"].clone();
    assert!(line.as_str().unwrap().contains(&public));
    delete("ssh", SSH_IMPORTED).unwrap();
    assert_eq!(keys(), before);
}
