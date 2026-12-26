#[path = "common/run_limit.rs"]
mod run_limit;

use std::process::{Command, Output};

use run_limit::{MINUTE, output_within};

fn run(env: (&str, &str), args: &[&str]) -> (Output, String) {
    let out = output_within(
        MINUTE,
        Command::new(env!("CARGO_BIN_EXE_immurok-auth-dialog"))
            .args(args)
            .env("QT_QPA_PLATFORM", "offscreen")
            .env("QT_LOGGING_TO_CONSOLE", "1")
            .env(env.0, env.1),
    );
    let log =
        String::from_utf8_lossy(&out.stderr).into_owned() + &String::from_utf8_lossy(&out.stdout);
    (out, log)
}

fn long_command() -> String {
    (1..=40).fold("sudo dnf install -y".to_string(), |s, n| {
        s + &format!(" package-{n}")
    })
}

#[test]
fn auth_dialog_renders_without_qml_warnings() {
    let command = long_command();
    for (mode, args) in [
        ("normal", vec![]),
        ("agent", vec!["--agent", "--command", command.as_str()]),
        ("agent-short", vec!["--agent", "--command", "sudo ls"]),
        ("agent-empty", vec!["--agent"]),
    ] {
        let png =
            std::env::temp_dir().join(format!("immurok-qt-auth-{}-{mode}.png", std::process::id()));
        let (out, log) = run(("IMMUROK_QT_GRAB", png.to_str().unwrap()), &args);
        assert!(out.status.success(), "{mode}: {log}");
        assert!(!log.contains("qrc:/"), "{mode}: {log}");
        assert!(std::fs::metadata(&png).unwrap().len() > 0, "{mode}");
        std::fs::remove_file(&png).unwrap();
    }
}

#[test]
fn auth_dialog_cancel_and_close_exit_one() {
    let command = long_command();
    for test in ["cancel", "close"] {
        for args in [vec![], vec!["--agent", "--command", command.as_str()]] {
            let (out, log) = run(("IMMUROK_QT_AUTH_TEST", test), &args);
            assert_eq!(out.status.code(), Some(1), "{test} {args:?}: {log}");
        }
    }
}

#[test]
fn auth_dialog_ignores_close_before_first_frame() {
    let (out, log) = run(("IMMUROK_QT_AUTH_TEST", "early-close"), &[]);
    assert_eq!(out.status.code(), Some(0), "{log}");
}

#[test]
fn auth_dialog_exits_zero_on_sigterm() {
    let status = Command::new("timeout")
        .args(["--preserve-status", "--signal=TERM", "2"])
        .arg(env!("CARGO_BIN_EXE_immurok-auth-dialog"))
        .env("QT_QPA_PLATFORM", "offscreen")
        .status()
        .unwrap();
    assert_eq!(status.code(), Some(0));
}

#[test]
fn auth_dialog_exits_three_without_display() {
    let out = output_within(
        MINUTE,
        Command::new(env!("CARGO_BIN_EXE_immurok-auth-dialog"))
            .env_clear()
            .env("QT_LOGGING_TO_CONSOLE", "1"),
    );
    let log = String::from_utf8_lossy(&out.stderr);
    assert_eq!(out.status.code(), Some(3), "{log}");
}
