use std::collections::HashMap;
use std::io::{BufRead, BufReader};
use std::net::Shutdown;
use std::os::unix::net::UnixStream;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};

use serde_json::{Value, json};

use immurok_client::enroll_hint::{step_arrow, step_hint};
use immurok_client::enroll_session::{Continue, EnrollProgress, run_enrollment};
use immurok_client::fingerprint::{
    FpSlots, SWITCH_SLOT, enroll_cancel, fp_delete, fp_list, fp_verify,
};
use immurok_client::fwupdate::store::FwStore;
use immurok_client::fwupdate::{PreparedUpdate, execute, prepare, query_device_status};
use immurok_client::hosts::{HostSlots, clear_other_slot, pair_progress, pair_start, slot_status};
use immurok_client::keys::{
    KeyCategory, KeyEntry, add_api, add_otp, cancel_gate, capacity, delete_key, generate_ssh,
    get_api, get_otp, import_ssh, list_keys, ssh_public_key_line,
};
use immurok_client::keys_import::{base32_decode, parse_otp_import_file};
use immurok_client::pam::{HelperReport, PamError, run_helper, service_status, services_to_repair};
use immurok_client::status::{
    SettingKey, Settings, query_conn_params, query_paired, query_settings, query_status,
    set_setting,
};
use immurok_client::{DaemonClient, open_log_stream, probe_isolation, probe_log_level};

use crate::errors::{friendly, fw_friendly};
use crate::logic::{
    LOG_CAP, ProgressMerger, Snapshot, classify, conn_params_markup, failure_dialog_text,
    is_outdated, is_second_host, live_badge, noctalia_pam_service, open_bluetooth_settings,
    pam_auth_includes, pam_has_immurok, plan_label, unlink_prompt, unlink_result,
};
use crate::settings_store;

pub struct Ctl {
    pub kind: String,
    pub cancel: Arc<AtomicBool>,
    pub sock: Mutex<Option<UnixStream>>,
}

static STREAMS: Mutex<Vec<(i32, Arc<Ctl>)>> = Mutex::new(Vec::new());
static PREPARED: Mutex<Option<PreparedUpdate>> = Mutex::new(None);
static FW_UPDATING: AtomicBool = AtomicBool::new(false);

pub fn fw_updating() -> bool {
    FW_UPDATING.load(Ordering::Relaxed)
}

pub fn register(id: i32, kind: &str) -> Arc<Ctl> {
    let ctl = Arc::new(Ctl {
        kind: kind.into(),
        cancel: Arc::new(AtomicBool::new(false)),
        sock: Mutex::new(None),
    });
    STREAMS.lock().unwrap().push((id, ctl.clone()));
    ctl
}

pub fn unregister(id: i32) {
    STREAMS.lock().unwrap().retain(|(i, _)| *i != id);
}

pub fn stop(id: i32) {
    let ctl = STREAMS
        .lock()
        .unwrap()
        .iter()
        .find(|(i, _)| *i == id)
        .map(|(_, c)| c.clone());
    if let Some(ctl) = ctl {
        ctl.cancel.store(true, Ordering::Relaxed);
        if let Some(s) = ctl.sock.lock().unwrap().take() {
            let _ = s.shutdown(Shutdown::Both);
        }
        if ctl.kind == "enroll" {
            std::thread::spawn(enroll_cancel);
        }
    }
}

fn text<'a>(args: &'a Value, key: &str) -> &'a str {
    args[key].as_str().unwrap_or("")
}

fn number(args: &Value, key: &str) -> Result<u8, String> {
    args[key]
        .as_u64()
        .and_then(|n| u8::try_from(n).ok())
        .ok_or_else(|| format!("missing or invalid {key}"))
}

fn category(name: &str) -> Result<KeyCategory, String> {
    match name {
        "ssh" => Ok(KeyCategory::Ssh),
        "otp" => Ok(KeyCategory::Otp),
        "api" => Ok(KeyCategory::Api),
        other => Err(format!("unknown key category {other}")),
    }
}

fn entry_json(e: &KeyEntry) -> Value {
    json!({
        "index": e.index,
        "category": e.category.wire(),
        "name": e.name,
        "service": e.service,
        "line": if e.category == KeyCategory::Ssh { ssh_public_key_line(e) } else { String::new() },
    })
}

fn settings_json(s: &Settings) -> Value {
    json!({
        "sudo": s.unlock_sudo,
        "polkit": s.unlock_polkit,
        "screen": s.unlock_screen,
        "lock": s.lock_screen,
        "ssh": s.ssh_takeover,
    })
}

fn slots_json(h: &HostSlots) -> Value {
    json!({"supported": h.supported, "slot1": h.slot1, "slot2": h.slot2, "active": h.active, "mine": h.mine})
}

fn poll() -> Value {
    match query_status() {
        Err(e) => json!({"down": true, "error": e, "unlink": unlink_prompt(false, None)}),
        Ok(s) => {
            let settings = query_settings().ok();
            let paired = query_paired().unwrap_or(false);
            let slots = if s.connected {
                slot_status().ok()
            } else {
                None
            };
            json!({
                "down": false,
                "status": {
                    "connected": s.connected,
                    "name": s.name,
                    "battery": s.battery,
                    "fw_version": s.fw_version,
                    "device_unpaired": s.device_unpaired,
                    "link_up": s.link_up,
                },
                "paired": paired,
                "settings": settings.as_ref().map(settings_json),
                "slots": slots.as_ref().map(slots_json),
                "unlink": unlink_prompt(s.connected, slots),
            })
        }
    }
}

fn setting_key(name: &str) -> Result<SettingKey, String> {
    Ok(match name {
        "sudo" => SettingKey::UnlockSudo,
        "polkit" => SettingKey::UnlockPolkit,
        "screen" => SettingKey::UnlockScreen,
        "lock" => SettingKey::LockScreen,
        "ssh" => SettingKey::SshTakeover,
        other => return Err(format!("unknown setting {other}")),
    })
}

fn unlink() -> Result<Value, String> {
    let message = unlink_result(&DaemonClient::connect()?.send("SLOT:CLEAR")?)?;
    let mut s = settings_store::load();
    s.clear_fingerprint_names();
    s.setup_completed = false;
    let _ = settings_store::save(&s);
    Ok(json!(message))
}

fn pair_failure(args: &Value) -> Value {
    let params = query_conn_params().ok();
    json!(failure_dialog_text(
        text(args, "raw"),
        args["second_host"].as_bool().unwrap_or(false),
        params.as_ref()
    ))
}

fn keys() -> Value {
    json!({
        "entries": list_keys().iter().map(entry_json).collect::<Vec<_>>(),
        "capacity": {
            "otp": capacity(KeyCategory::Otp),
            "api": capacity(KeyCategory::Api),
            "ssh": capacity(KeyCategory::Ssh),
        },
    })
}

fn add_otp_entry(args: &Value) -> Result<Value, String> {
    let secret = base32_decode(text(args, "secret"))
        .filter(|b| !b.is_empty())
        .ok_or("Invalid base32 secret — check for typos.")?;
    let entry = immurok_client::keys_import::OtpEntry {
        name: text(args, "name").to_string(),
        service: text(args, "service").to_string(),
        secret,
    };
    add_otp(&entry).map(|_| Value::Null)
}

fn read_file(path: &str) -> Result<String, String> {
    std::fs::read_to_string(path).map_err(|e| format!("Cannot read file: {e}"))
}

fn otp_import_read(args: &Value) -> Result<Value, String> {
    let path = text(args, "path");
    let content = read_file(path)?;
    let (entries, skipped) = parse_otp_import_file(path, &content)?;
    let used = list_keys()
        .into_iter()
        .filter(|e| e.category == KeyCategory::Otp)
        .count();
    let free = (capacity(KeyCategory::Otp) as usize).saturating_sub(used);
    if entries.len() > free {
        return Err(format!(
            "Cannot import {} entries: only {} OTP slots remaining. Delete some entries first.",
            entries.len(),
            free
        ));
    }
    Ok(json!({"count": entries.len(), "skipped": skipped}))
}

fn fw_check(args: &Value) -> Result<Value, String> {
    let st = query_device_status().ok().filter(|s| s.connected);
    let store = FwStore::open_default().map_err(|e| fw_friendly(&e))?;
    let prep =
        prepare(&store, args["force"].as_bool().unwrap_or(false)).map_err(|e| fw_friendly(&e))?;
    let device = st
        .as_ref()
        .map(|s| s.version.clone())
        .unwrap_or_else(|| "-".into());
    let outdated = st.as_ref().is_some_and(|s| is_outdated(&s.version));
    let out = match &prep {
        Some(p) => {
            let bridge = p
                .hops
                .first()
                .zip(p.hops.last())
                .map(|(a, b)| (a.version.as_str(), b.version.as_str()));
            json!({
                "device": device,
                "outdated": outdated,
                "update": true,
                "plan": plan_label(p.hops.len(), p.resumed, bridge),
                "notes": p.notes,
                "target": p.target_version,
            })
        }
        None => json!({"device": device, "outdated": outdated, "update": false}),
    };
    *PREPARED.lock().unwrap() = prep;
    Ok(out)
}

fn lock_screen_pam(touch_unlock: bool) -> Value {
    let dir = std::path::Path::new(immurok_client::pam::PAM_DIR);
    let read = |s: &str| std::fs::read_to_string(dir.join(s)).ok();
    let env = std::env::var("NOCTALIA_PAM_SERVICE").ok();
    let service = noctalia_pam_service(env.as_deref(), |s| dir.join(s).is_file());
    let text = read(&service);
    let present = text.as_deref().is_some_and(|t| {
        pam_has_immurok(t)
            || pam_auth_includes(t)
                .into_iter()
                .any(|i| read(i).is_some_and(|t| pam_has_immurok(&t)))
    });
    json!({
        "service": service,
        "path": dir.join(&service),
        "exists": text.is_some(),
        "present": present,
        "touch_unlock": touch_unlock,
    })
}

fn pam_snapshot() -> Value {
    let (sudo_on, polkit_on, screen_on) = query_settings()
        .map(|s| (s.unlock_sudo, s.unlock_polkit, s.unlock_screen))
        .unwrap_or((true, true, false));
    json!({
        "services": service_status()
            .iter()
            .map(|s| json!({"service": s.service, "label": s.label, "path": s.path, "installed": s.installed}))
            .collect::<Vec<_>>(),
        "isolated": probe_isolation().map(|i| i.isolated),
        "to_repair": services_to_repair(sudo_on, polkit_on),
        "lock_screen": lock_screen_pam(screen_on),
    })
}

fn pam_report_toasts(action: &str, report: &HelperReport) -> Vec<String> {
    report
        .lines
        .iter()
        .map(|line| {
            let svc = line
                .rsplit('(')
                .next()
                .map(|s| s.trim_end_matches(')'))
                .unwrap_or("");
            if line.contains("ALREADY_PRESENT") {
                format!("Already present for {svc}")
            } else if line.contains("NOT_PRESENT") {
                format!("Not present for {svc}")
            } else if action == "add" {
                format!("Installed for {svc}")
            } else {
                format!("Removed from {svc}")
            }
        })
        .collect()
}

fn pam_error_json(e: &PamError) -> Value {
    let (toasts, dialog): (Vec<String>, Option<(&str, &str)>) = match e {
        PamError::AuthCancelled => (vec!["Authorization cancelled".into()], None),
        PamError::HelperFailed { lines, .. } => {
            let errs: Vec<String> = lines
                .iter()
                .filter(|l| l.starts_with("ERROR:"))
                .cloned()
                .collect();
            if errs.is_empty() {
                (vec!["PAM helper failed".into()], None)
            } else {
                (errs, None)
            }
        }
        PamError::NoPolkitAgent => (
            Vec::new(),
            Some((
                "No authentication agent",
                "No polkit authentication agent is running. Start your desktop's polkit agent, or run \
                                    `immurok-cli pam install sudo` in a terminal.",
            )),
        ),
        PamError::HelperNotFound => (
            Vec::new(),
            Some((
                "Helper not found",
                "immurok-pam-helper was not found. Re-run `make install`.",
            )),
        ),
        PamError::Spawn(s) => (vec![format!("Could not run pkexec: {s}")], None),
    };
    let message = dialog.map_or_else(|| toasts[0].clone(), |(_, body)| body.to_string());
    let dialog = dialog.map(|(title, body)| json!({"title": title, "body": body}));
    json!({"ok": false, "toasts": toasts, "dialog": dialog, "message": message})
}

fn pam_run(args: &Value) -> Value {
    let action = text(args, "action");
    let services: Vec<String> = args["services"]
        .as_array()
        .map(|a| {
            a.iter()
                .filter_map(|v| v.as_str().map(String::from))
                .collect()
        })
        .unwrap_or_default();
    let refs: Vec<&str> = services.iter().map(String::as_str).collect();
    match run_helper(action, &refs) {
        Ok(report) => json!({"ok": true, "toasts": pam_report_toasts(action, &report)}),
        Err(e) => pam_error_json(&e),
    }
}

pub fn wizard_probe() -> Snapshot {
    let status = query_status();
    let (daemon_ok, daemon_err) = match &status {
        Ok(_) => (true, String::new()),
        Err(e) => (false, e.clone()),
    };
    let status = status.unwrap_or_default();
    let paired = query_paired().unwrap_or(false);
    let (sudo_on, polkit_on) = query_settings()
        .map(|s| (s.unlock_sudo, s.unlock_polkit))
        .unwrap_or((true, true));
    Snapshot {
        daemon_ok,
        daemon_err,
        connected: status.connected,
        link_up: status.link_up,
        device_name: status.name,
        paired,
        device_unpaired: status.device_unpaired,
        fp: None,
        pam_to_repair: services_to_repair(sudo_on, polkit_on)
            .into_iter()
            .map(String::from)
            .collect(),
    }
}

pub fn notify(body: &str) -> Result<u32, String> {
    let conn = zbus::blocking::Connection::session().map_err(|e| e.to_string())?;
    let hints: HashMap<&str, zbus::zvariant::Value> = HashMap::new();
    let reply = conn
        .call_method(
            Some("org.freedesktop.Notifications"),
            "/org/freedesktop/Notifications",
            Some("org.freedesktop.Notifications"),
            "Notify",
            &(
                "immurok",
                0u32,
                "com.immurok.Settings",
                "immurok",
                body,
                Vec::<&str>::new(),
                hints,
                5000i32,
            ),
        )
        .map_err(|e| e.to_string())?;
    reply.body().deserialize::<u32>().map_err(|e| e.to_string())
}

fn notify_close(id: u32) -> Result<(), String> {
    let conn = zbus::blocking::Connection::session().map_err(|e| e.to_string())?;
    conn.call_method(
        Some("org.freedesktop.Notifications"),
        "/org/freedesktop/Notifications",
        Some("org.freedesktop.Notifications"),
        "CloseNotification",
        &(id,),
    )
    .map(|_| ())
    .map_err(|e| e.to_string())
}

pub fn run(op: &str, args: &Value) -> Result<Value, String> {
    match op {
        "poll" => Ok(poll()),
        "set_setting" => set_setting(
            setting_key(text(args, "key"))?,
            args["on"].as_bool().unwrap_or(false),
        )
        .map(|_| Value::Null),
        "conn_params" => query_conn_params().map(|p| json!({"markup": conn_params_markup(&p)})),
        "unlink" => unlink(),
        "unbind" => clear_other_slot(number(args, "n")?).map(|_| Value::Null),
        "slot_status" => Ok(slot_status()
            .ok()
            .as_ref()
            .map(slots_json)
            .unwrap_or(Value::Null)),
        "second_host" => Ok(json!(is_second_host(slot_status().ok()))),
        "pair_start" => pair_start().map(|_| Value::Null),
        "pair_progress" => pair_progress().map(|p| json!(p.as_wire())),
        "pair_failure" => Ok(pair_failure(args)),
        "keys_list" => Ok(keys()),
        "key_get" => match category(text(args, "category"))? {
            KeyCategory::Otp => get_otp(text(args, "name")).map(Value::from),
            _ => get_api(text(args, "name")).map(Value::from),
        },
        "key_delete" => delete_key(category(text(args, "category"))?, number(args, "index")?)
            .map(|_| Value::Null),
        "key_generate_ssh" => generate_ssh(text(args, "name")).map(|_| Value::Null),
        "key_import_ssh" => {
            import_ssh(text(args, "name"), &read_file(text(args, "path"))?).map(|_| Value::Null)
        }
        "key_add_otp" => add_otp_entry(args),
        "key_add_api" => add_api(text(args, "name"), text(args, "value")).map(|_| Value::Null),
        "otp_import_read" => otp_import_read(args),
        "cancel_gate" => {
            cancel_gate();
            Ok(Value::Null)
        }
        "fp_list" => {
            let slots = fp_list()?;
            let hosts = slot_status().map(|h| h.supported).unwrap_or(false);
            Ok(json!({"bitmap": slots.bitmap, "hosts_supported": hosts}))
        }
        "fp_delete" => fp_delete(number(args, "slot")?).map(|_| Value::Null),
        "fp_verify" => fp_verify().map(Value::from),
        "fw_check" => fw_check(args),
        "pam_snapshot" => Ok(pam_snapshot()),
        "pam_run" => Ok(pam_run(args)),
        "wizard_probe" => serde_json::to_value(wizard_probe()).map_err(|e| e.to_string()),
        "wizard_fp" => Ok(fp_list()
            .ok()
            .map(|s| json!(s.bitmap))
            .unwrap_or(Value::Null)),
        "open_bluetooth" => open_bluetooth_settings().map(|_| Value::Null),
        "notify" => notify(text(args, "body")).map(Value::from),
        "notify_close" => {
            notify_close(args["id"].as_u64().unwrap_or(0) as u32).map(|_| Value::Null)
        }
        other => Err(format!("unknown op {other}")),
    }
}

fn enroll_event(ev: EnrollProgress) -> Value {
    match ev {
        EnrollProgress::GateWaiting => json!({"t": "gate"}),
        EnrollProgress::Started => {
            json!({"t": "started", "hint": step_hint(1), "arrow": step_arrow(1)})
        }
        EnrollProgress::Step {
            next_step,
            captured,
            total,
        } => json!({
            "t": "step",
            "next_step": next_step,
            "captured": captured,
            "total": total,
            "hint": step_hint(next_step),
            "arrow": step_arrow(next_step),
        }),
        EnrollProgress::LiftFinger => json!({"t": "lift"}),
        EnrollProgress::Overlap => json!({"t": "overlap"}),
        EnrollProgress::Processing => json!({"t": "processing"}),
        EnrollProgress::Complete => json!({"t": "complete"}),
        EnrollProgress::Failed(reason) => {
            if reason.contains("FP-gate cancelled") {
                return json!({"t": "cancelled"});
            }
            let message = if reason.contains("disconnected") || reason.contains("NOT_CONNECTED") {
                "Device disconnected before enrollment finished. Reconnect the device and try again.".to_string()
            } else if reason.contains("FP-gate") {
                friendly(&reason)
            } else {
                "Enrollment failed. Please try again.".to_string()
            };
            json!({"t": "failed", "message": message})
        }
    }
}

fn fw_update(emit: &dyn Fn(Value)) -> Result<Value, String> {
    let prep = PREPARED
        .lock()
        .unwrap()
        .clone()
        .ok_or("Nothing to update")?;
    FW_UPDATING.store(true, Ordering::Relaxed);
    let target = prep.target_version.clone();
    let result = FwStore::open_default().and_then(|store| {
        let mut merger = ProgressMerger::new();
        let mut progress = |ev| {
            let m = merger.merge(&ev);
            emit(json!({"stage": m.stage, "fraction": m.fraction, "hop": m.hop, "hops": m.hops}));
        };
        execute(&store, &prep, &mut progress)
    });
    FW_UPDATING.store(false, Ordering::Relaxed);
    match result {
        Ok(()) => {
            *PREPARED.lock().unwrap() = None;
            Ok(json!({"version": target, "outdated": is_outdated(&target)}))
        }
        Err(e) => Err(fw_friendly(&e)),
    }
}

fn otp_import(args: &Value, ctl: &Ctl, emit: &dyn Fn(Value)) -> Result<Value, String> {
    let path = text(args, "path");
    let (entries, _) = parse_otp_import_file(path, &read_file(path)?)?;
    let total = entries.len();
    let mut imported = 0;
    let mut failure = Value::Null;
    for (i, entry) in entries.into_iter().enumerate() {
        if ctl.cancel.load(Ordering::Relaxed) {
            break;
        }
        emit(json!({"index": i + 1, "total": total, "name": entry.name}));
        match add_otp(&entry) {
            Ok(()) => imported += 1,
            Err(e) => {
                failure = json!(e);
                break;
            }
        }
    }
    Ok(json!({"imported": imported, "total": total, "error": failure}))
}

fn logs(ctl: &Ctl, emit: &dyn Fn(Value)) -> Result<Value, String> {
    let stream = open_log_stream()?;
    let reader = stream.try_clone().map_err(|e| e.to_string())?;
    *ctl.sock.lock().unwrap() = Some(stream);
    if ctl.cancel.load(Ordering::Relaxed) {
        if let Some(s) = ctl.sock.lock().unwrap().take() {
            let _ = s.shutdown(Shutdown::Both);
        }
        return Ok(Value::Null);
    }
    let level = probe_log_level();
    emit(json!({"t": "live", "badge": live_badge(level.as_deref())}));
    let mut reader = BufReader::new(reader);
    let mut batch: Vec<Value> = Vec::new();
    let mut line = String::new();
    loop {
        line.clear();
        match reader.read_line(&mut line) {
            Ok(0) | Err(_) => break,
            Ok(_) => {
                let l = line.trim_end_matches(['\n', '\r']);
                batch.push(json!({"text": l, "level": classify(l).name()}));
                if reader.buffer().is_empty() || batch.len() >= LOG_CAP {
                    emit(json!({"t": "lines", "lines": std::mem::take(&mut batch)}));
                }
            }
        }
    }
    if !batch.is_empty() {
        emit(json!({"t": "lines", "lines": batch}));
    }
    Ok(Value::Null)
}

pub fn run_stream(
    kind: &str,
    args: &Value,
    ctl: &Ctl,
    emit: &dyn Fn(Value),
) -> Result<Value, String> {
    match kind {
        "enroll" => {
            let slot = number(args, "slot")?;
            let flag = ctl.cancel.clone();
            run_enrollment(slot, flag.clone(), |ev| {
                emit(enroll_event(ev));
                if flag.load(Ordering::Relaxed) {
                    Continue::Stop
                } else {
                    Continue::Go
                }
            });
            Ok(Value::Null)
        }
        "fw_update" => fw_update(emit),
        "otp_import" => otp_import(args, ctl, emit),
        "logs" => logs(ctl, emit),
        other => Err(format!("unknown stream {other}")),
    }
}

pub fn fp_slots_info(bitmap: u8) -> Value {
    let s = FpSlots { bitmap };
    json!({
        "auth": s.auth_slots(),
        "switch": s.switch_enrolled(),
        "first_free": s.first_free_auth_slot(),
        "any": s.any(),
        "switch_slot": SWITCH_SLOT,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn helper_failed_toasts_every_error_line_and_messages_the_first() {
        let v = pam_error_json(&PamError::HelperFailed {
            code: 1,
            lines: vec!["OK: x".into(), "ERROR: a".into(), "ERROR: b".into()],
        });
        assert_eq!(v["toasts"], json!(["ERROR: a", "ERROR: b"]));
        assert_eq!(v["message"], "ERROR: a");
        assert_eq!(v["dialog"], Value::Null);
    }

    #[test]
    fn helper_failed_without_error_lines_falls_back() {
        let v = pam_error_json(&PamError::HelperFailed {
            code: 1,
            lines: vec![],
        });
        assert_eq!(v["toasts"], json!(["PAM helper failed"]));
        assert_eq!(v["message"], "PAM helper failed");
    }

    #[test]
    fn dialog_errors_message_the_dialog_body() {
        let v = pam_error_json(&PamError::HelperNotFound);
        assert_eq!(v["toasts"], json!([]));
        assert_eq!(v["dialog"]["title"], "Helper not found");
        assert_eq!(v["message"], v["dialog"]["body"]);
        let v = pam_error_json(&PamError::NoPolkitAgent);
        assert_eq!(v["dialog"]["title"], "No authentication agent");
        assert!(
            v["message"]
                .as_str()
                .unwrap()
                .starts_with("No polkit authentication agent is running. Start")
        );
    }

    #[test]
    fn spawn_and_cancel_toast_the_message() {
        let v = pam_error_json(&PamError::Spawn("boom".into()));
        assert_eq!(v["toasts"], json!(["Could not run pkexec: boom"]));
        assert_eq!(v["message"], "Could not run pkexec: boom");
        let v = pam_error_json(&PamError::AuthCancelled);
        assert_eq!(v["message"], "Authorization cancelled");
    }
}
