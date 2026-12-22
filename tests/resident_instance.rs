use std::collections::HashMap;
use std::io::{BufRead, BufReader};
use std::path::Path;
use std::process::{Child, Command, Stdio};
use std::time::{Duration, Instant};

use immurok_qt::dbus::{APP_ID, OBJECT_PATH};
use zbus::blocking::Connection;
use zbus::blocking::connection::Builder;
use zbus::zvariant::Value;

const BUS_WITHOUT_ACTIVATION: &str = r#"<busconfig>
<type>session</type>
<listen>unix:tmpdir=/tmp</listen>
<policy context="default">
<allow send_destination="*" eavesdrop="true"/>
<allow eavesdrop="true"/>
<allow own="*"/>
</policy>
</busconfig>"#;

struct KillOnDrop(Child);

impl Drop for KillOnDrop {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn private_bus(home: &Path) -> (KillOnDrop, String) {
    let config = home.join("bus.conf");
    std::fs::write(&config, BUS_WITHOUT_ACTIVATION).unwrap();
    let mut bus = Command::new("dbus-daemon")
        .arg("--config-file")
        .arg(&config)
        .args(["--nofork", "--print-address"])
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut address = String::new();
    BufReader::new(bus.stdout.take().unwrap())
        .read_line(&mut address)
        .unwrap();
    (KillOnDrop(bus), address.trim().to_string())
}

fn gui(exe: &Path, home: &Path, address: &str) -> Command {
    let mut command = Command::new(exe);
    command
        .env("QT_QPA_PLATFORM", "offscreen")
        .env("DBUS_SESSION_BUS_ADDRESS", address)
        .env("IMMUROK_SOCKET", home.join("daemon.sock"))
        .env("XDG_CONFIG_HOME", home)
        .env("XDG_CACHE_HOME", home);
    command
}

fn wait_until(what: &str, mut ready: impl FnMut() -> bool) {
    let deadline = Instant::now() + Duration::from_secs(30);
    while !ready() {
        assert!(Instant::now() < deadline, "timed out: {what}");
        std::thread::sleep(Duration::from_millis(50));
    }
}

fn app_is_running(conn: &Connection) -> bool {
    conn.call_method(
        Some("org.freedesktop.DBus"),
        "/org/freedesktop/DBus",
        Some("org.freedesktop.DBus"),
        "NameHasOwner",
        &(APP_ID,),
    )
    .unwrap()
    .body()
    .deserialize()
    .unwrap()
}

#[test]
fn replaced_resident_serves_launches_until_application_retire_action() {
    let home = tempfile::tempdir().unwrap();
    let (_bus, address) = private_bus(home.path());
    let conn = Builder::address(address.as_str()).unwrap().build().unwrap();
    let installed = Path::new(env!("CARGO_BIN_EXE_immurok-gui"));
    let replaced = home.path().join("immurok-gui");
    std::fs::copy(installed, &replaced).unwrap();

    let mut resident = KillOnDrop(
        gui(&replaced, home.path(), &address)
            .arg("--gapplication-service")
            .spawn()
            .unwrap(),
    );
    wait_until("resident start", || app_is_running(&conn));
    std::fs::remove_file(&replaced).unwrap();

    let mut launch = KillOnDrop(gui(installed, home.path(), &address).spawn().unwrap());
    wait_until("launch forwarded", || {
        launch.0.try_wait().unwrap().is_some_and(|s| s.success())
    });
    assert!(resident.0.try_wait().unwrap().is_none());

    let introspection: String = conn
        .call_method(
            Some(APP_ID),
            OBJECT_PATH,
            Some("org.freedesktop.DBus.Introspectable"),
            "Introspect",
            &(),
        )
        .unwrap()
        .body()
        .deserialize()
        .unwrap();
    assert!(introspection.contains("org.freedesktop.Application"));
    assert!(!introspection.contains("org.gtk.Actions"));

    conn.call_method(
        Some(APP_ID),
        OBJECT_PATH,
        Some("org.freedesktop.Application"),
        "ActivateAction",
        &("retire", Vec::<Value>::new(), HashMap::<&str, Value>::new()),
    )
    .unwrap();
    wait_until("resident exit", || resident.0.try_wait().unwrap().is_some());
}
