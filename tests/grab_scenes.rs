#[path = "common/run_limit.rs"]
mod run_limit;

use std::process::Command;

use run_limit::{MINUTE, output_within};

fn grab(scene: &str) -> String {
    let png = std::env::temp_dir().join(format!(
        "immurok-qt-grab-{}-{scene}.png",
        std::process::id()
    ));
    let out = output_within(
        MINUTE,
        Command::new(env!("CARGO_BIN_EXE_immurok-gui"))
            .env("QT_QPA_PLATFORM", "offscreen")
            .env("QT_LOGGING_TO_CONSOLE", "1")
            .env("IMMUROK_QT_GRAB", &png)
            .env("IMMUROK_QT_GRAB_SCENE", scene),
    );
    let log =
        String::from_utf8_lossy(&out.stderr).into_owned() + &String::from_utf8_lossy(&out.stdout);
    assert!(out.status.success(), "{scene}: {log}");
    assert!(
        std::fs::metadata(&png).unwrap().len() > 0,
        "{scene}: empty grab"
    );
    std::fs::remove_file(&png).unwrap();
    log
}

#[test]
fn restyled_scenes_render_without_qml_warnings() {
    for scene in [
        "device",
        "features",
        "keys",
        "fingerprints",
        "pam",
        "logs",
        "keys-sample",
        "logs-sample",
        "firmware-updating",
        "setup-welcome",
        "confirm",
        "gate",
        "enroll-gate",
        "enroll-guide",
        "enroll-failed",
        "keyadd-otp",
        "keyadd-api",
        "keyadd-ssh",
        "link-first",
        "link-second",
        "link-ecdh",
        "link-failed",
        "toast",
        "quickfill",
        "setup-bluetooth",
    ] {
        let log = grab(scene);
        assert!(!log.contains("qrc:/"), "{scene}: {log}");
    }
}
