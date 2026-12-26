use std::io::{BufRead, BufReader};
use std::path::Path;
use std::process::{Child, Command, Stdio};

use immurok_client::pam::PAM_DIR;
use immurok_qt::ops;
use serde_json::{Value, json};

const SERVICES: [&str; 2] = ["sudo", "polkit-1"];
const PAM_FILES: [&str; 3] = ["sudo", "sudo-i", "polkit-1"];
const RESTORE_WHEN_STDIN_CLOSES: &str = r#"
set -e
trap '' HUP INT TERM
backup=$(mktemp -d)
cp -a /etc/pam.d/sudo /etc/pam.d/sudo-i /etc/pam.d/polkit-1 "$backup"
echo ready
cat >/dev/null
cp -a "$backup/sudo" "$backup/sudo-i" "$backup/polkit-1" /etc/pam.d/
rm -r "$backup"
"#;

struct RootRestore(Child);

impl RootRestore {
    fn arm() -> Self {
        let mut child = Command::new("pkexec")
            .args(["/usr/bin/bash", "-c", RESTORE_WHEN_STDIN_CLOSES])
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let mut line = String::new();
        BufReader::new(child.stdout.take().unwrap())
            .read_line(&mut line)
            .unwrap();
        assert_eq!(line, "ready\n", "root restore was not authorized");
        Self(child)
    }
}

impl Drop for RootRestore {
    fn drop(&mut self) {
        drop(self.0.stdin.take());
        let restored = self.0.wait().is_ok_and(|status| status.success());
        eprintln!("PAM files restored: {restored}");
    }
}

fn pam_file(service: &str) -> String {
    std::fs::read_to_string(Path::new(PAM_DIR).join(service)).unwrap()
}

fn without_immurok(text: &str) -> Vec<&str> {
    text.lines()
        .filter(|line| !line.contains("pam_immurok.so"))
        .collect()
}

fn installed(service: &str) -> bool {
    let snapshot = ops::run("pam_snapshot", &Value::Null).unwrap();
    snapshot["services"]
        .as_array()
        .unwrap()
        .iter()
        .find(|entry| entry["service"] == service)
        .unwrap()["installed"]
        .as_bool()
        .unwrap()
}

fn run_and_expect(action: &str, service: &str, toasts: &[impl AsRef<str>]) {
    let reply = ops::run("pam_run", &json!({"action": action, "services": [service]})).unwrap();
    eprintln!("{action} {service}: {reply}");
    let toasts: Vec<&str> = toasts.iter().map(AsRef::as_ref).collect();
    assert_eq!(reply, json!({"ok": true, "toasts": toasts}));
}

fn remove_and_install(service: &str, files: &[&str], removed: &[&str]) {
    let toasts = |prefix: &str| -> Vec<String> {
        files
            .iter()
            .map(|file| format!("{prefix} {file}"))
            .collect()
    };
    let originals: Vec<String> = files.iter().map(|file| pam_file(file)).collect();

    run_and_expect("remove", service, removed);
    assert!(!installed(service));
    for (file, original) in files.iter().zip(&originals) {
        assert_eq!(
            pam_file(file).lines().collect::<Vec<_>>(),
            without_immurok(original)
        );
    }
    run_and_expect("remove", service, &toasts("Not present for"));

    run_and_expect("add", service, &toasts("Installed for"));
    assert!(installed(service));
    for (file, original) in files.iter().zip(&originals) {
        let after = pam_file(file);
        eprintln!("{file} after install:\n{after}");
        assert!(after.contains("pam_immurok.so"));
        assert_eq!(without_immurok(&after), without_immurok(original));
    }
    run_and_expect("add", service, &toasts("Already present for"));
}

#[test]
#[ignore = "removes and installs the live PAM lines and needs polkit authentication"]
fn live_pam_remove_and_install() {
    let before = PAM_FILES.map(pam_file);
    for service in SERVICES {
        assert!(installed(service), "{service} is not installed");
    }
    assert!(!before[1].contains("pam_immurok.so"));
    let restore = RootRestore::arm();

    remove_and_install(
        "sudo",
        &["sudo", "sudo-i"],
        &["Removed from sudo", "Not present for sudo-i"],
    );
    remove_and_install("polkit-1", &["polkit-1"], &["Removed from polkit-1"]);

    drop(restore);
    assert_eq!(PAM_FILES.map(pam_file), before);
}
