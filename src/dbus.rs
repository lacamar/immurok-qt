use std::collections::HashMap;
use std::sync::Mutex;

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

fn call_app(conn: &Connection, action: Option<&str>) -> zbus::Result<()> {
    let platform: HashMap<&str, Value> = HashMap::new();
    let interface = Some("org.freedesktop.Application");
    match action {
        Some(name) => conn.call_method(
            Some(APP_ID),
            OBJECT_PATH,
            interface,
            "ActivateAction",
            &(name, Vec::<Value>::new(), platform),
        ),
        None => conn.call_method(
            Some(APP_ID),
            OBJECT_PATH,
            interface,
            "Activate",
            &(platform,),
        ),
    }
    .map(|_| ())
}

fn forward(conn: &Connection, launch: Launch) {
    let result = match launch {
        Launch::Main => call_app(conn, None),
        Launch::QuickFill => call_app(conn, Some("quick-fill")),
        Launch::Setup => call_app(conn, Some("setup")),
        Launch::Service => Ok(()),
    };
    if let Err(e) = result {
        eprintln!("immurok-gui: could not reach the running instance: {e}");
    }
}

pub fn claim_or_forward(launch: Launch) -> bool {
    let built = Builder::session()
        .and_then(|b| b.serve_at(OBJECT_PATH, Application))
        .and_then(Builder::build);
    let Ok(conn) = built else { return true };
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
