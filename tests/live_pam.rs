use std::io::{BufRead, BufReader};
use std::path::Path;
use std::process::{Child, Command, Stdio};

use immurok_client::pam::PAM_DIR;
use immurok_qt::ops;
use serde_json::{Value, json};

const SERVICES: [&str; 2] = ["sudo", "polkit-1"];
const RESTORE_WHEN_STDIN_CLOSES: &str = r#"
set -e
trap '' HUP INT TERM
backup=$(mktemp -d)
cp -a /etc/pam.d/sudo /etc/pam.d/polkit-1 "$backup"
echo ready
cat >/dev/null
cp -a "$backup/sudo" "$backup/polkit-1" /etc/pam.d/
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

fn run_and_expect(action: &str, service: &str, toast: &str) {
    let reply = ops::run("pam_run", &json!({"action": action, "services": [service]})).unwrap();
    eprintln!("{action} {service}: {reply}");
    assert_eq!(
        reply,
        json!({"ok": true, "toasts": [format!("{toast} {service}")]})
    );
}

#[test]
#[ignore = "removes and installs the live PAM lines and needs polkit authentication"]
fn live_pam_remove_and_install() {
    let before = SERVICES.map(pam_file);
    for service in SERVICES {
        assert!(installed(service), "{service} is not installed");
    }
    let restore = RootRestore::arm();

    for (service, original) in SERVICES.iter().zip(&before) {
        run_and_expect("remove", service, "Removed from");
        assert!(!installed(service));
        assert_eq!(
            pam_file(service).lines().collect::<Vec<_>>(),
            without_immurok(original)
        );
        run_and_expect("remove", service, "Not present for");

        run_and_expect("add", service, "Installed for");
        assert!(installed(service));
        let after = pam_file(service);
        eprintln!("{service} after install:\n{after}");
        assert_eq!(without_immurok(&after), without_immurok(original));
        run_and_expect("add", service, "Already present for");
    }

    drop(restore);
    assert_eq!(SERVICES.map(pam_file), before);
}
