use core::pin::Pin;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, AtomicI32, Ordering};

use cxx_qt::{CxxQtThread, Threading};
use cxx_qt_lib::QString;
use serde_json::{Value, json};

use crate::errors::friendly;
use crate::logic::{Snapshot, Step};
use crate::{ops, settings_store, shim};

#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
    }

    unsafe extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qml_singleton]
        type Backend = super::BackendRust;

        #[qinvokable]
        fn call(self: Pin<&mut Backend>, op: &QString, args: &QString) -> i32;

        #[qinvokable]
        fn stream(self: Pin<&mut Backend>, kind: &QString, args: &QString) -> i32;

        #[qinvokable]
        fn stop(self: &Backend, id: i32);

        #[qinvokable]
        fn local(self: &Backend, op: &QString, args: &QString) -> QString;

        #[qinvokable]
        fn pending(self: &Backend) -> QString;

        #[qsignal]
        fn result(self: Pin<&mut Backend>, id: i32, ok: bool, json: &QString);

        #[qsignal]
        fn streamed(self: Pin<&mut Backend>, id: i32, json: &QString);

        #[qsignal]
        fn activation(self: Pin<&mut Backend>);
    }

    impl cxx_qt::Threading for Backend {}
    impl cxx_qt::Initialize for Backend {}
}

#[derive(Default)]
pub struct BackendRust;

static NEXT_ID: AtomicI32 = AtomicI32::new(1);
static ACTIONS: Mutex<Vec<String>> = Mutex::new(Vec::new());
static HANDLE: Mutex<Option<CxxQtThread<qobject::Backend>>> = Mutex::new(None);
static SERVICE: AtomicBool = AtomicBool::new(false);
static AUTH_ARGS: Mutex<Option<Value>> = Mutex::new(None);

pub fn set_service(on: bool) {
    SERVICE.store(on, Ordering::Relaxed);
}

pub fn set_auth_args(args: Value) {
    *AUTH_ARGS.lock().unwrap() = Some(args);
}

pub fn push_action(action: &str) {
    ACTIONS.lock().unwrap().push(action.to_string());
    if let Some(handle) = HANDLE.lock().unwrap().as_ref() {
        let _ = handle.queue(|backend| backend.activation());
    }
}

impl cxx_qt::Initialize for qobject::Backend {
    fn initialize(self: Pin<&mut Self>) {
        *HANDLE.lock().unwrap() = Some(self.qt_thread());
    }
}

fn parse(args: &QString) -> Value {
    serde_json::from_str(&args.to_string()).unwrap_or(Value::Null)
}

fn finish(handle: &CxxQtThread<qobject::Backend>, id: i32, outcome: Result<Value, String>) {
    let (ok, payload) = match outcome {
        Ok(v) => (true, v.to_string()),
        Err(e) => (false, json!(e).to_string()),
    };
    let _ = handle.queue(move |backend| backend.result(id, ok, &QString::from(payload.as_str())));
}

impl qobject::Backend {
    pub fn call(self: Pin<&mut Self>, op: &QString, args: &QString) -> i32 {
        let id = NEXT_ID.fetch_add(1, Ordering::Relaxed);
        let (op, args, handle) = (op.to_string(), parse(args), self.qt_thread());
        std::thread::spawn(move || finish(&handle, id, ops::run(&op, &args)));
        id
    }

    pub fn stream(self: Pin<&mut Self>, kind: &QString, args: &QString) -> i32 {
        let id = NEXT_ID.fetch_add(1, Ordering::Relaxed);
        let (kind, args, handle) = (kind.to_string(), parse(args), self.qt_thread());
        let ctl = ops::register(id, &kind);
        std::thread::spawn(move || {
            let emit_handle = handle.clone();
            let emit = move |v: Value| {
                let payload = v.to_string();
                let _ = emit_handle
                    .queue(move |backend| backend.streamed(id, &QString::from(payload.as_str())));
            };
            let outcome = ops::run_stream(&kind, &args, &ctl, &emit);
            ops::unregister(id);
            finish(&handle, id, outcome);
        });
        id
    }

    pub fn stop(&self, id: i32) {
        ops::stop(id);
    }

    pub fn local(&self, op: &QString, args: &QString) -> QString {
        QString::from(local_op(&op.to_string(), &parse(args)).to_string().as_str())
    }

    pub fn pending(&self) -> QString {
        let drained = std::mem::take(&mut *ACTIONS.lock().unwrap());
        QString::from(json!(drained).to_string().as_str())
    }
}

fn text<'a>(args: &'a Value, key: &str) -> &'a str {
    args[key].as_str().unwrap_or("")
}

fn gui_view(s: &settings_store::GuiSettings) -> Value {
    json!({
        "names": (0..6u8).map(|slot| s.fingerprint_name(slot)).collect::<Vec<_>>(),
        "setup_completed": s.setup_completed,
    })
}

fn save_error(s: &settings_store::GuiSettings) -> Value {
    settings_store::save(s)
        .err()
        .map(Value::from)
        .unwrap_or(Value::Null)
}

fn wizard_derive(args: &Value) -> Value {
    let snap: Snapshot = serde_json::from_value(args.clone()).unwrap_or_default();
    let steps = snap.steps();
    let all = [
        Step::Welcome,
        Step::Install,
        Step::Bluetooth,
        Step::Link,
        Step::Fingerprint,
        Step::Finish,
    ];
    let by_step = |f: &dyn Fn(Step) -> bool| -> Value {
        all.iter()
            .map(|s| {
                (
                    serde_json::to_value(s)
                        .unwrap()
                        .as_str()
                        .unwrap()
                        .to_string(),
                    json!(f(*s)),
                )
            })
            .collect::<serde_json::Map<_, _>>()
            .into()
    };
    json!({
        "steps": steps,
        "initial": snap.initial_step(&steps),
        "complete": by_step(&|s| snap.complete(s)),
        "skippable": by_step(&|s| snap.skippable(s)),
        "linked": snap.linked(),
        "fingerprints": snap.fingerprints(),
    })
}

fn otpauth_parse(args: &Value) -> Value {
    let raw = text(args, "text").trim();
    match immurok_client::keys_import::parse_otpauth_uri(raw) {
        Some(e) => json!({
            "name": e.name,
            "service": e.service,
            "secret": immurok_client::keys_import::otpauth_secret_field(raw).unwrap_or_default(),
        }),
        None => json!({"error": "Unsupported otpauth URI: only TOTP / SHA1 / 6 digits / 30 s."}),
    }
}

fn filter_keys(args: &Value) -> Value {
    use immurok_client::keys::{KeyCategory, KeyEntry};
    let entries: Vec<KeyEntry> = args["entries"]
        .as_array()
        .map(|a| {
            a.iter()
                .enumerate()
                .map(|(i, e)| KeyEntry {
                    index: i as u8,
                    category: KeyCategory::Otp,
                    name: text(e, "name").to_string(),
                    service: text(e, "service").to_string(),
                    ssh_pubkey_b64: String::new(),
                })
                .collect()
        })
        .unwrap_or_default();
    json!(
        crate::filter::filter_entries(&entries, text(args, "query"))
            .iter()
            .map(|e| e.index)
            .collect::<Vec<_>>()
    )
}

fn local_op(op: &str, args: &Value) -> Value {
    match op {
        "friendly" => json!(friendly(text(args, "raw"))),
        "gui_get" => gui_view(&settings_store::load()),
        "gui_rename" => {
            let slot = args["slot"].as_u64().unwrap_or(0) as u8;
            let mut s = settings_store::load();
            s.set_fingerprint_name(slot, text(args, "text"));
            json!({"name": s.fingerprint_name(slot), "error": save_error(&s)})
        }
        "gui_forget" => {
            let mut s = settings_store::load();
            s.set_fingerprint_name(args["slot"].as_u64().unwrap_or(0) as u8, "");
            json!({"error": save_error(&s)})
        }
        "gui_complete" => {
            let mut s = settings_store::load();
            s.setup_completed = true;
            json!({"error": save_error(&s)})
        }
        "wizard_derive" => wizard_derive(args),
        "fp_slots" => ops::fp_slots_info(args["bitmap"].as_u64().unwrap_or(0) as u8),
        "fw_updating" => json!(ops::fw_updating()),
        "service" => json!(SERVICE.load(Ordering::Relaxed)),
        "auth_args" => AUTH_ARGS.lock().unwrap().clone().unwrap_or(Value::Null),
        "env" => {
            let name = text(args, "name");
            if name.starts_with("IMMUROK_QT_") {
                json!(std::env::var(name).unwrap_or_default())
            } else {
                Value::Null
            }
        }
        "phases" => {
            let p = crate::logic::Phases::at(
                args["t"].as_f64().unwrap_or(0.0),
                args["animated"].as_bool().unwrap_or(false),
            );
            json!({"ripple": p.ripple, "pressed": p.pressed, "led_on": p.led_on})
        }
        "cache_changed" => json!(crate::logic::cache_may_have_changed(
            args["previous"].as_bool(),
            args["now"].as_bool().unwrap_or(false)
        )),
        "filter_keys" => filter_keys(args),
        "version" => json!(env!("CARGO_PKG_VERSION")),
        "log" => {
            eprintln!("immurok-qt: {}", text(args, "text"));
            Value::Null
        }
        "otpauth_parse" => otpauth_parse(args),
        "clipboard_set" => {
            shim::ffi::shim_clipboard_set(&QString::from(text(args, "text")));
            Value::Null
        }
        "clipboard_get" => json!(shim::ffi::shim_clipboard_get().to_string()),
        _ => Value::Null,
    }
}
