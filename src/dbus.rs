use std::collections::HashMap;
use std::sync::Mutex;
use std::time::Duration;

use zbus::blocking::Connection;
use zbus::blocking::connection::Builder;
use zbus::fdo::{RequestNameFlags, RequestNameReply};
use zbus::zvariant::{OwnedValue, Value};

use crate::backend::push_action;
use crate::cli::Launch;

pub const APP_ID: &str = "com.immurok.Settings";
pub const OBJECT_PATH: &str = "/com/immurok/Settings";
const ACTIONS: [&str; 5] = ["show", "setup", "quick-fill", "quit", "retire"];

static HELD: Mutex<Option<Connection>> = Mutex::new(None);

struct Application;

#[zbus::interface(name = "org.freedesktop.Application")]
impl Application {
    fn activate(&self, _platform_data: HashMap<String, OwnedValue>) {
        push_action("show");
    }

    fn open(&self, _uris: Vec<String>, _platform_data: HashMap<String, OwnedValue>) {
        push_action("show");
    }

    fn activate_action(
        &self,
        name: String,
        _parameter: Vec<OwnedValue>,
        _platform_data: HashMap<String, OwnedValue>,
    ) {
        if ACTIONS.contains(&name.as_str()) {
            push_action(&name);
        }
    }
}

struct Actions;

#[zbus::interface(name = "org.gtk.Actions")]
impl Actions {
    fn list(&self) -> Vec<String> {
        ACTIONS.iter().map(|a| a.to_string()).collect()
    }

    fn activate(
        &self,
        name: String,
        _parameter: Vec<OwnedValue>,
        _platform_data: HashMap<String, OwnedValue>,
    ) {
        if ACTIONS.contains(&name.as_str()) {
            push_action(&name);
        }
    }
}

fn call_app(
    conn: &Connection,
    interface: &str,
    method: &str,
    action: Option<&str>,
) -> zbus::Result<()> {
    let platform: HashMap<&str, Value> = HashMap::new();
    match action {
        Some(name) => conn.call_method(
            Some(APP_ID),
            OBJECT_PATH,
            Some(interface),
            method,
            &(name, Vec::<Value>::new(), platform),
        ),
        None => conn.call_method(
            Some(APP_ID),
            OBJECT_PATH,
            Some(interface),
            method,
            &(platform,),
        ),
    }
    .map(|_| ())
}

fn forward(conn: &Connection, launch: Launch) {
    let result = match launch {
        Launch::Main => call_app(conn, "org.freedesktop.Application", "Activate", None),
        Launch::QuickFill => call_app(
            conn,
            "org.freedesktop.Application",
            "ActivateAction",
            Some("quick-fill"),
        ),
        Launch::Setup => call_app(
            conn,
            "org.freedesktop.Application",
            "ActivateAction",
            Some("setup"),
        ),
        Launch::Service => Ok(()),
    };
    if let Err(e) = result {
        eprintln!("immurok-gui: could not reach the running instance: {e}");
    }
}

fn dbus_call(conn: &Connection, method: &str, name: &str) -> zbus::Result<zbus::Message> {
    conn.call_method(
        Some("org.freedesktop.DBus"),
        "/org/freedesktop/DBus",
        Some("org.freedesktop.DBus"),
        method,
        &(name,),
    )
}

fn retire_stale_primary(conn: &Connection) {
    let Ok(reply) = dbus_call(conn, "GetConnectionUnixProcessID", APP_ID) else {
        return;
    };
    let Ok(pid) = reply.body().deserialize::<u32>() else {
        return;
    };
    if pid == std::process::id() {
        return;
    }
    let Ok(exe) = std::fs::read_link(format!("/proc/{pid}/exe")) else {
        return;
    };
    if !exe.to_string_lossy().ends_with(" (deleted)") {
        return;
    }
    let has_retire = conn
        .call_method(
            Some(APP_ID),
            OBJECT_PATH,
            Some("org.gtk.Actions"),
            "List",
            &(),
        )
        .ok()
        .and_then(|r| r.body().deserialize::<Vec<String>>().ok())
        .is_some_and(|names| names.iter().any(|n| n == "retire"));
    if !has_retire {
        eprintln!(
            "immurok-gui: the resident instance (pid {pid}) runs a replaced binary and predates the retire action; \
             stop it with: pkill -f 'immurok-gui --gapplication-service'"
        );
        return;
    }
    eprintln!(
        "immurok-gui: resident instance (pid {pid}) runs a replaced binary; asking it to exit"
    );
    let _ = call_app(
        conn,
        "org.freedesktop.Application",
        "ActivateAction",
        Some("retire"),
    );
    for _ in 0..30 {
        if let Ok(r) = dbus_call(conn, "NameHasOwner", APP_ID)
            && r.body().deserialize::<bool>() == Ok(false)
        {
            return;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    eprintln!(
        "immurok-gui: resident instance did not exit (firmware update running?); using it as is"
    );
}

pub fn claim_or_forward(launch: Launch) -> bool {
    let built = Builder::session()
        .and_then(|b| b.serve_at(OBJECT_PATH, Application))
        .and_then(|b| b.serve_at(OBJECT_PATH, Actions))
        .and_then(Builder::build);
    let Ok(conn) = built else { return true };
    if launch != Launch::Service {
        retire_stale_primary(&conn);
    }
    match conn.request_name_with_flags(APP_ID, RequestNameFlags::DoNotQueue.into()) {
        Ok(RequestNameReply::PrimaryOwner | RequestNameReply::AlreadyOwner) => {
            *HELD.lock().unwrap() = Some(conn);
            true
        }
        Ok(_) | Err(zbus::Error::NameTaken) => {
            forward(&conn, launch);
            false
        }
        Err(e) => {
            eprintln!("immurok-gui: D-Bus name request failed: {e}");
            true
        }
    }
}
