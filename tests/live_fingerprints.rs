use std::cell::RefCell;
use std::path::PathBuf;
use std::time::{SystemTime, UNIX_EPOCH};

use immurok_qt::backend::local_op;
use immurok_qt::{ops, settings_store};
use serde_json::{Value, json};

const ATTEMPTS: u32 = 3;

struct RestoreOnDrop {
    slot: u8,
    names_file: Option<Vec<u8>>,
}

impl Drop for RestoreOnDrop {
    fn drop(&mut self) {
        if bitmap().is_ok_and(|bits| bits & (1 << self.slot) != 0) {
            eprintln!("cleanup delete: {:?}", delete_with_touch(self.slot));
        }
        let path = settings_store::path();
        let restored = match &self.names_file {
            Some(bytes) => std::fs::write(&path, bytes),
            None => std::fs::remove_file(&path),
        };
        eprintln!("names file restored: {restored:?}");
    }
}

fn bitmap() -> Result<u64, String> {
    let list = ops::run("fp_list", &Value::Null)?;
    list["bitmap"].as_u64().ok_or_else(|| list.to_string())
}

fn ask(body: &str) {
    eprintln!("person: {body}");
    let _ = ops::run("notify", &json!({"body": body}));
}

fn back_up(bits: u64, names_file: &Option<Vec<u8>>) {
    let state_home = std::env::var("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(std::env::var("HOME").unwrap()).join(".local/state"));
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_secs();
    let dir = state_home
        .join("immurok-qt/live-test")
        .join(format!("fingerprints-{stamp}"));
    std::fs::create_dir_all(&dir).unwrap();
    let poll = ops::run("poll", &Value::Null).unwrap();
    let state = json!({"bitmap": bits, "poll": poll});
    std::fs::write(dir.join("device.json"), state.to_string()).unwrap();
    if let Some(bytes) = names_file {
        std::fs::write(dir.join("gui.json"), bytes).unwrap();
    }
    eprintln!("backup: {}", dir.display());
}

fn enroll(slot: u8) -> Value {
    let ctl = ops::register(1, "enroll");
    let last = RefCell::new(Value::Null);
    ops::run_stream("enroll", &json!({"slot": slot}), &ctl, &|event| {
        eprintln!("enroll: {event}");
        match event["t"].as_str() {
            Some("gate") => ask("Test: touch the sensor with an enrolled finger."),
            Some("started") => ask("Test: now touch the sensor many times with a NEW finger."),
            _ => {}
        }
        *last.borrow_mut() = event;
    })
    .unwrap();
    ops::unregister(1);
    last.into_inner()
}

fn delete_with_touch(slot: u8) -> Result<Value, String> {
    let mut result = Err("no attempt".to_string());
    for _ in 0..ATTEMPTS {
        ask("Test: touch an enrolled finger to delete the test fingerprint.");
        result = ops::run("fp_delete", &json!({"slot": slot}));
        eprintln!("delete: {result:?}");
        if result.is_ok() {
            break;
        }
    }
    result
}

fn shown_name(slot: u8) -> Value {
    local_op("gui_get", &Value::Null)["names"][usize::from(slot)].clone()
}

#[test]
#[ignore = "enrolls and deletes a fingerprint on the live immurok device"]
fn live_device_enrolls_renames_and_deletes_a_fingerprint() {
    let before = bitmap().unwrap();
    let slot = ops::fp_slots_info(before as u8)["first_free"]
        .as_u64()
        .expect("no free fingerprint slot") as u8;
    let names_file = std::fs::read(settings_store::path()).ok();
    back_up(before, &names_file);
    let _restore = RestoreOnDrop { slot, names_file };
    let default_name = json!(format!("Finger {}", slot + 1));

    let enrolled = (0..ATTEMPTS).any(|_| enroll(slot)["t"] == "complete");
    assert!(enrolled, "enrollment of slot {slot} never completed");
    assert_eq!(bitmap().unwrap(), before | (1 << slot));

    let renamed = local_op("gui_rename", &json!({"slot": slot, "text": " Live test "}));
    assert_eq!(renamed["name"], "Live test");
    assert_eq!(renamed["error"], Value::Null);
    assert_eq!(shown_name(slot), "Live test");

    delete_with_touch(slot).unwrap();
    local_op("gui_forget", &json!({"slot": slot}));
    assert_eq!(bitmap().unwrap(), before);
    assert_eq!(shown_name(slot), default_name);
}
