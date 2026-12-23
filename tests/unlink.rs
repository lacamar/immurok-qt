#[path = "common/run_limit.rs"]
mod run_limit;

use std::io::{BufRead, BufReader, Write};
use std::os::unix::net::UnixListener;
use std::path::{Path, PathBuf};
use std::process::Command;

use immurok_qt::ops;
use run_limit::{MINUTE, output_within};
use serde_json::{Value, json};

fn fake_daemon(dir: &Path, name: &str, status: &str, slots: &str, clear: &str) -> PathBuf {
    let path = dir.join(name);
    let listener = UnixListener::bind(&path).unwrap();
    let [status, slots, clear] = [status, slots, clear].map(str::to_string);
    std::thread::spawn(move || {
        for stream in listener.incoming() {
            let mut stream = stream.unwrap();
            let mut request = String::new();
            BufReader::new(&stream).read_line(&mut request).unwrap();
            let reply = match request.trim() {
                "STATUS" => &status,
                "PAIR:STATUS" => "OK:PAIRED",
                "SLOT:STATUS" => &slots,
                "SLOT:CLEAR" => &clear,
                _ => "ERROR:UNSUPPORTED",
            };
            let _ = writeln!(stream, "{reply}");
        }
    });
    path
}

const ONLINE: &str = "STATUS:1:immurok IK-1:87:1.9.3:0";
const OFFLINE: &str = "STATUS:0::0::0";

#[test]
fn unlink_dialog_warns_unless_another_host_is_linked() {
    let dir = tempfile::tempdir().unwrap();
    for (name, status, slots, text, danger) in [
        ("both", ONLINE, "OK:3:1:1", "are not affected", false),
        ("last", ONLINE, "OK:1:1:1", "no other computer", true),
        (
            "unknown",
            ONLINE,
            "ERROR:SLOT_STATUS_FAILED",
            "could not verify",
            true,
        ),
        (
            "offline",
            OFFLINE,
            "ERROR:NOT_CONNECTED",
            "is not connected",
            true,
        ),
    ] {
        let socket = fake_daemon(dir.path(), name, status, slots, "ERROR:UNEXPECTED");
        let out = output_within(
            MINUTE,
            Command::new(env!("CARGO_BIN_EXE_immurok-gui"))
                .env("QT_QPA_PLATFORM", "offscreen")
                .env("QT_LOGGING_TO_CONSOLE", "1")
                .env("XDG_CONFIG_HOME", dir.path())
                .env("IMMUROK_SOCKET", socket)
                .env("IMMUROK_QT_GRAB", dir.path().join(format!("{name}.png")))
                .env("IMMUROK_QT_GRAB_SCENE", "unlink"),
        );
        let log = String::from_utf8_lossy(&out.stderr);
        assert!(out.status.success(), "{name}: {log}");
        assert!(!log.contains("qrc:/"), "{name}: {log}");
        assert!(log.contains(text), "{name}: {log}");
        assert!(log.contains(&format!("danger {danger}")), "{name}: {log}");
        assert_eq!(log.contains("factory reset"), danger, "{name}: {log}");
    }
}

#[test]
fn unlink_reports_each_daemon_outcome() {
    let dir = tempfile::tempdir().unwrap();
    unsafe { std::env::set_var("XDG_CONFIG_HOME", dir.path()) };
    for (name, reply, expected) in [
        ("cleared", "OK:CLEARED", Ok("Unlinked")),
        (
            "local",
            "OK:CLEARED_LOCAL_ONLY",
            Ok("Unlinked on this computer only. The device was not connected and keeps its link."),
        ),
        (
            "refused",
            "ERROR:SLOT_CLEAR_REFUSED",
            Err("ERROR:SLOT_CLEAR_REFUSED"),
        ),
    ] {
        let socket = fake_daemon(dir.path(), name, ONLINE, "OK:1:1:1", reply);
        unsafe { std::env::set_var("IMMUROK_SOCKET", socket) };
        assert_eq!(
            ops::run("unlink", &Value::Null),
            expected.map(|text| json!(text)).map_err(str::to_string)
        );
    }
}
