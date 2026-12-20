use serde::{Deserialize, Serialize};

use immurok_client::fingerprint::FpSlots;
use immurok_client::fwupdate::{MANDATORY_MIN_VERSION, ProgressEvent, stage_label};
use immurok_client::hosts::HostSlots;
use immurok_client::status::ConnParams;
use immurok_common::dual_host::{UnpairOutcome, classify_unpair_response};
use immurok_common::fwupdate::version::{FirmwareVersion, normalize_semver};

use crate::errors::friendly;

pub const BUTTON_WINDOW_SECS: u32 = 30;
pub const LOG_CAP: usize = 1000;

pub fn conn_params_markup(p: &ConnParams) -> String {
    let verdict = if p.ecc_ok() {
        "Long enough for linking and SSH signing.".to_string()
    } else {
        format!(
            "Too short for linking and SSH signing (the device needs at least {} ms and asks this computer \
             for 6000 ms). If linking fails, disconnect and reconnect the device.",
            ConnParams::ECC_MIN_TIMEOUT_MS
        )
    };
    format!(
        "<b>Bluetooth connection parameters</b><br>\
         Connection interval: {:.2} ms<br>\
         Peripheral latency: {} intervals (up to {:.0} ms between packets)<br>\
         Supervision timeout: {} ms<br><br>\
         <small>{}</small>",
        p.interval_ms(),
        p.latency,
        p.effective_interval_ms(),
        p.timeout_ms(),
        verdict
    )
}

pub fn is_second_host(slots: Option<HostSlots>) -> bool {
    match slots {
        Some(s) if s.supported => (s.slot1 || s.slot2) && !s.bound(s.active),
        _ => false,
    }
}

#[derive(Debug, PartialEq, Serialize)]
pub struct UnlinkPrompt {
    pub message: &'static str,
    pub danger: bool,
}

pub fn unlink_prompt(connected: bool, slots: Option<HostSlots>) -> UnlinkPrompt {
    let (message, danger) = match slots {
        _ if !connected => (
            "The device is not connected. Only the link key stored here is deleted, and the device keeps \
             its link to this computer. WARNING: if the device reconnects before you unlink and no other \
             computer is linked to it, it does a full factory reset. This erases all fingerprints and keys \
             on the device.",
            true,
        ),
        Some(s) if s.supported && s.both_bound() => (
            "The device clears this computer's host slot and the link key stored here is deleted. \
             Fingerprints and keys on the device, and the other host's link, are not affected.",
            false,
        ),
        Some(s) if s.supported && s.bound(s.active) => (
            "WARNING: no other computer is linked to this device. Unlinking the last computer does a full \
             factory reset. This erases all fingerprints and all SSH, OTP and API keys on the device, and \
             cannot be undone.",
            true,
        ),
        _ => (
            "WARNING: could not verify whether another computer is linked to this device. If this is the \
             last linked computer, unlinking does a full factory reset. This erases all fingerprints and \
             all SSH, OTP and API keys on the device, and cannot be undone.",
            true,
        ),
    };
    UnlinkPrompt { message, danger }
}

pub fn unlink_result(response: &str) -> Result<&'static str, String> {
    match classify_unpair_response(response) {
        UnpairOutcome::Cleared => Ok("Unlinked"),
        UnpairOutcome::ClearedUnconfirmed => Ok(
            "Unlinked on this computer. The device did not confirm that it cleared its host slot.",
        ),
        UnpairOutcome::ClearedLocalOnly => {
            Ok("Unlinked on this computer only. The device was not connected and keeps its link.")
        }
        UnpairOutcome::ClearedSlotUnpaired => Ok(
            "Unlinked on this computer only. The active host slot was not linked, so nothing changed on the device.",
        ),
        UnpairOutcome::Refused | UnpairOutcome::Failed => Err(response.to_string()),
    }
}

pub fn failure_text(raw: &str, second_host: bool) -> String {
    let r = raw.trim();
    if r.contains("factory reset before re-pair") {
        return "The device already has enrolled fingerprints and cannot be linked directly. Hold the device \
                button for about 3 seconds (yellow LED after 1 s, keep holding until the red LED) to factory \
                reset, then try again. Note: this erases all fingerprints, keys and links on the device."
            .into();
    }
    if r.contains("aborted the key exchange") {
        return "The device gave up waiting for this computer to adjust the Bluetooth connection for the \
                key exchange. Disconnect the device in your Bluetooth settings, connect it again, and \
                then link again — retrying on the same connection usually fails the same way."
            .into();
    }
    if r.contains("timeout") || r.contains("Read failed") {
        return if second_host {
            format!(
                "Linking timed out. This device is already linked to another computer: touch an enrolled \
                 finger first, then press the device button within {BUTTON_WINDOW_SECS} seconds. If you \
                 cannot provide an enrolled fingerprint (e.g. a second-hand device), hold the device button \
                 for about 3 seconds (yellow LED after 1 s, keep holding until the red LED) to factory reset, \
                 then try again."
            )
        } else {
            format!(
                "Linking timed out: the device button was not pressed within {BUTTON_WINDOW_SECS} seconds. \
                 Please try again."
            )
        };
    }
    if r.contains("cancelled (long-press") {
        return "Linking cancelled (the device button was long-pressed).".into();
    }
    if r.contains("conn param") {
        return "Linking failed: the Bluetooth connection parameters are inadequate for the secure key \
                exchange. Disconnect and reconnect the device, then try again."
            .into();
    }
    if r.contains("PAIRING_IN_PROGRESS") {
        return "Linking is already in progress on this device. Wait for it to finish or time out, then try \
                again."
            .into();
    }
    if r.contains("NOT_CONNECTED") {
        return "The device is not connected over Bluetooth.".into();
    }
    format!("Linking failed: {}", friendly(r))
}

pub fn conn_params_text(p: Option<&ConnParams>) -> Option<String> {
    let p = p?;
    let values = format!(
        "Current Bluetooth connection: interval {:.2} ms, peripheral latency {} (up to {:.0} ms between \
         packets), supervision timeout {} ms.",
        p.interval_ms(),
        p.latency,
        p.effective_interval_ms(),
        p.timeout_ms()
    );
    let verdict = if p.ecc_ok() {
        format!(
            "The supervision timeout is long enough for the key exchange (at least {} ms), so the connection \
             parameters are not the cause.",
            ConnParams::ECC_MIN_TIMEOUT_MS
        )
    } else {
        format!(
            "The supervision timeout is below the {} ms the device needs for the key exchange (it asks this \
             computer for 6000 ms), so the device refuses to link on this connection. Disconnect the device \
             in your Bluetooth settings, connect it again so the connection parameters are renegotiated, then \
             link again.",
            ConnParams::ECC_MIN_TIMEOUT_MS
        )
    };
    Some(format!("{values}\n{verdict}"))
}

pub fn failure_dialog_text(raw: &str, second_host: bool, params: Option<&ConnParams>) -> String {
    let mut text = failure_text(raw, second_host);
    if let Some(p) = conn_params_text(params) {
        text.push_str("\n\n");
        text.push_str(&p);
    }
    text
}

#[derive(Debug, Clone, PartialEq)]
pub struct Merged {
    pub stage: String,
    pub fraction: f64,
    pub hop: usize,
    pub hops: usize,
}

pub struct ProgressMerger {
    last_frac: f64,
    last_hop: usize,
}

impl Default for ProgressMerger {
    fn default() -> Self {
        Self::new()
    }
}

impl ProgressMerger {
    pub fn new() -> Self {
        Self {
            last_frac: 0.0,
            last_hop: usize::MAX,
        }
    }

    pub fn merge(&mut self, ev: &ProgressEvent) -> Merged {
        let ev_hop = match ev {
            ProgressEvent::Stage { hop, .. }
            | ProgressEvent::Transfer { hop, .. }
            | ProgressEvent::Reconnect { hop, .. } => *hop,
        };
        if ev_hop != self.last_hop {
            self.last_hop = ev_hop;
            self.last_frac = 0.0;
        }
        let (stage, frac, hop, hops) = match ev {
            ProgressEvent::Stage { hop, hops, name } => {
                if *name == "retry" {
                    self.last_frac = 0.0;
                }
                (stage_label(name).to_string(), self.last_frac, *hop, *hops)
            }
            ProgressEvent::Transfer {
                hop,
                hops,
                fraction,
            } => {
                self.last_frac = *fraction;
                ("writing firmware".to_string(), *fraction, *hop, *hops)
            }
            ProgressEvent::Reconnect { hop, hops } => {
                self.last_frac = 1.0;
                ("waiting for device reboot".to_string(), 1.0, *hop, *hops)
            }
        };
        let hops = hops.max(1);
        Merged {
            stage,
            fraction: (hop as f64 + frac) / hops as f64,
            hop: hop + 1,
            hops,
        }
    }
}

pub fn is_outdated(device_version: &str) -> bool {
    let norm = normalize_semver(device_version);
    match (
        FirmwareVersion::parse(&norm),
        FirmwareVersion::parse(MANDATORY_MIN_VERSION),
    ) {
        (Some(v), Some(min)) => v < min,
        _ => false,
    }
}

pub fn plan_label(hops: usize, resumed: bool, bridge: Option<(&str, &str)>) -> String {
    if resumed {
        "Plan: resume interrupted update".into()
    } else if let Some((from, to)) = bridge.filter(|_| hops == 2) {
        format!("Plan: 2 hops (bridge {from} → {to})")
    } else {
        "Plan: direct (1 hop)".into()
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Level {
    Error,
    Warn,
    Dim,
    Plain,
}

impl Level {
    pub fn name(self) -> &'static str {
        match self {
            Level::Error => "error",
            Level::Warn => "warn",
            Level::Dim => "dim",
            Level::Plain => "plain",
        }
    }
}

pub fn classify(line: &str) -> Level {
    if line.contains(" ERROR ")
        || line.contains("ERROR:")
        || line.contains("[ERROR]")
        || line.contains(" panicked")
    {
        Level::Error
    } else if line.contains(" WARN ")
        || line.contains("WARN:")
        || line.contains("[WARN]")
        || line.contains("log lines dropped")
    {
        Level::Warn
    } else if line.contains(" DEBUG ") || line.contains(" TRACE ") {
        Level::Dim
    } else {
        Level::Plain
    }
}

pub fn live_badge(level: Option<&str>) -> String {
    match level {
        Some("debug") => "● Live (debug)".to_string(),
        Some("info") => "● Live (info)".to_string(),
        Some(_) => "● Live (warning / error only)".to_string(),
        None => "● Live".to_string(),
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Step {
    Welcome,
    Install,
    Bluetooth,
    Link,
    Fingerprint,
    Finish,
}

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct Snapshot {
    pub daemon_ok: bool,
    pub daemon_err: String,
    pub connected: bool,
    pub link_up: bool,
    pub device_name: String,
    pub paired: bool,
    pub device_unpaired: bool,
    pub fp: Option<u8>,
    pub pam_to_repair: Vec<String>,
}

impl Snapshot {
    pub fn linked(&self) -> bool {
        self.paired && !self.device_unpaired
    }

    pub fn fingerprints(&self) -> usize {
        self.fp
            .map(|bitmap| FpSlots { bitmap }.auth_count())
            .unwrap_or(0)
    }

    pub fn complete(&self, step: Step) -> bool {
        match step {
            Step::Welcome | Step::Finish => true,
            Step::Install => self.daemon_ok && self.pam_to_repair.is_empty(),
            Step::Bluetooth => self.connected,
            Step::Link => self.linked(),
            Step::Fingerprint => self.fingerprints() > 0,
        }
    }

    pub fn steps(&self) -> Vec<Step> {
        let mut v = vec![Step::Welcome];
        if !self.complete(Step::Install) {
            v.push(Step::Install);
        }
        v.extend([Step::Bluetooth, Step::Link, Step::Fingerprint, Step::Finish]);
        v
    }

    pub fn initial_step(&self, steps: &[Step]) -> usize {
        let nothing_done = !self.connected && !self.linked() && self.fingerprints() == 0;
        if nothing_done {
            return 0;
        }
        steps
            .iter()
            .position(|s| !matches!(s, Step::Welcome | Step::Finish) && !self.complete(*s))
            .unwrap_or(steps.len() - 1)
    }

    pub fn skippable(&self, step: Step) -> bool {
        match step {
            Step::Install => self.daemon_ok,
            Step::Fingerprint => true,
            _ => false,
        }
    }
}

pub fn bluetooth_settings_candidates(desktop: &str) -> Vec<Vec<&'static str>> {
    let d = desktop.to_ascii_lowercase();
    let gnome = vec!["gnome-control-center", "bluetooth"];
    let kde6 = vec!["systemsettings", "kcm_bluetooth"];
    let kde5 = vec!["systemsettings5", "kcm_bluetooth"];
    let blueman = vec!["blueman-manager"];
    if d.contains("kde") || d.contains("plasma") {
        vec![kde6, kde5, blueman, gnome]
    } else if d.contains("gnome") || d.contains("unity") || d.contains("cinnamon") {
        vec![gnome, blueman, kde6, kde5]
    } else {
        vec![blueman, gnome, kde6, kde5]
    }
}

fn on_path(bin: &str) -> bool {
    let Some(path) = std::env::var_os("PATH") else {
        return false;
    };
    std::env::split_paths(&path).any(|p| p.join(bin).is_file())
}

pub fn open_bluetooth_settings() -> Result<(), String> {
    let desktop = std::env::var("XDG_CURRENT_DESKTOP").unwrap_or_default();
    for cmd in bluetooth_settings_candidates(&desktop) {
        if !on_path(cmd[0]) {
            continue;
        }
        return std::process::Command::new(cmd[0])
            .args(&cmd[1..])
            .stdin(std::process::Stdio::null())
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .spawn()
            .map(|_| ())
            .map_err(|e| e.to_string());
    }
    Err("No Bluetooth settings app found".into())
}

pub const NOCTALIA_PAM_FALLBACKS: [&str; 3] = ["login", "system-auth", "common-auth"];

pub fn noctalia_pam_service(env: Option<&str>, exists: impl Fn(&str) -> bool) -> String {
    match env.filter(|s| !s.is_empty()) {
        Some(s) => s.to_string(),
        None => NOCTALIA_PAM_FALLBACKS
            .into_iter()
            .find(|s| exists(s))
            .unwrap_or("login")
            .to_string(),
    }
}

fn pam_auth_fields(text: &str) -> impl Iterator<Item = Vec<&str>> {
    text.lines()
        .map(|l| {
            l.split('#')
                .next()
                .unwrap_or("")
                .split_whitespace()
                .collect::<Vec<_>>()
        })
        .filter(|f| f.len() >= 3 && f[0].trim_start_matches('-') == "auth")
}

pub fn pam_has_immurok(text: &str) -> bool {
    pam_auth_fields(text).any(|f| f[2..].iter().any(|t| t.ends_with("pam_immurok.so")))
}

pub fn pam_auth_includes(text: &str) -> Vec<&str> {
    pam_auth_fields(text)
        .filter(|f| matches!(f[1], "include" | "substack"))
        .map(|f| f[2])
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use immurok_client::fwupdate::ProgressEvent as PE;

    fn slots(slot1: bool, slot2: bool, active: u8) -> HostSlots {
        HostSlots {
            supported: true,
            slot1,
            slot2,
            active,
            mine: None,
        }
    }

    #[test]
    fn unlink_is_harmless_only_when_both_slots_are_linked() {
        for active in [1, 2] {
            let p = unlink_prompt(true, Some(slots(true, true, active)));
            assert!(!p.danger);
            assert!(p.message.contains("are not affected"));
        }
    }

    #[test]
    fn unlink_of_last_host_warns_about_factory_reset() {
        for s in [slots(true, false, 1), slots(false, true, 2)] {
            let p = unlink_prompt(true, Some(s));
            assert!(p.danger);
            assert!(p.message.contains("no other computer is linked"));
            assert!(p.message.contains("factory reset"));
            assert!(!p.message.contains("not affected"));
        }
    }

    #[test]
    fn unlink_with_unknown_slots_warns_about_factory_reset() {
        for s in [
            None,
            Some(HostSlots::default()),
            Some(slots(false, false, 1)),
            Some(slots(true, false, 2)),
        ] {
            let p = unlink_prompt(true, s);
            assert!(p.danger);
            assert!(p.message.contains("could not verify"));
            assert!(p.message.contains("factory reset"));
        }
    }

    #[test]
    fn offline_unlink_says_the_device_keeps_its_link_and_warns() {
        let p = unlink_prompt(false, None);
        assert!(p.danger);
        assert!(p.message.contains("the device keeps its link"));
        assert!(p.message.contains("factory reset"));
    }

    #[test]
    fn unlink_result_tells_partial_outcomes_apart() {
        assert_eq!(unlink_result("OK:CLEARED"), Ok("Unlinked"));
        for (response, part) in [
            ("OK:CLEARED_UNCONFIRMED", "did not confirm"),
            ("OK:CLEARED_LOCAL_ONLY", "was not connected"),
            ("OK:CLEARED_SLOT_UNPAIRED", "nothing changed on the device"),
        ] {
            assert!(
                unlink_result(response).unwrap().contains(part),
                "{response}"
            );
        }
    }

    #[test]
    fn unlink_result_keeps_errors_and_unknown_replies() {
        for response in ["ERROR:SLOT_CLEAR_REFUSED", "OK:SOMETHING_NEW"] {
            assert_eq!(unlink_result(response), Err(response.to_string()));
        }
    }

    fn snap() -> Snapshot {
        Snapshot {
            daemon_ok: true,
            ..Snapshot::default()
        }
    }

    #[test]
    fn gate_timeout_constant_covers_device_gate() {
        assert!(immurok_client::keys::GATE_TIMEOUT >= std::time::Duration::from_secs(30));
    }

    #[test]
    fn markup_states_verdict() {
        let short = conn_params_markup(&ConnParams {
            interval: 24,
            latency: 0,
            timeout: 42,
        });
        assert!(short.contains("420 ms") && short.contains("Too short"));
        let fine = conn_params_markup(&ConnParams {
            interval: 48,
            latency: 20,
            timeout: 600,
        });
        assert!(fine.contains("6000 ms") && fine.contains("Long enough"));
    }

    #[test]
    fn second_host_when_other_slot_taken_and_active_empty() {
        assert!(is_second_host(Some(slots(true, false, 2))));
        assert!(is_second_host(Some(slots(false, true, 1))));
    }

    #[test]
    fn first_host_when_device_empty_or_unsupported() {
        assert!(!is_second_host(Some(slots(false, false, 1))));
        assert!(!is_second_host(Some(HostSlots::default())));
        assert!(!is_second_host(None));
    }

    #[test]
    fn re_link_on_own_bound_slot_is_not_second_host() {
        assert!(!is_second_host(Some(slots(true, false, 1))));
    }

    #[test]
    fn timeout_text_depends_on_branch() {
        let a = failure_text("pair timeout: button not pressed within 30s", false);
        let b = failure_text("pair timeout: button not pressed within 30s", true);
        assert!(a.contains("not pressed"));
        assert!(b.contains("enrolled finger") && b.contains("factory reset"));
    }

    #[test]
    fn ecdh_abort_is_explained() {
        let t = failure_text(
            "PAIR_INIT: device aborted the key exchange (0xFF) — usually the Bluetooth link's supervision \
             timeout was too short for it (last link params: interval 30.0 ms, latency 0, supervision \
             timeout 2000 ms); disconnect and reconnect the device, then try again",
            true,
        );
        assert!(t.contains("Disconnect the device") && t.contains("link again"));
    }

    #[test]
    fn needs_reset_is_explained() {
        let t = failure_text(
            "device still has fingerprints; factory reset before re-pair",
            false,
        );
        assert!(t.contains("factory reset"));
    }

    #[test]
    fn short_supervision_timeout_advises_reconnect() {
        let short = ConnParams {
            interval: 24,
            latency: 0,
            timeout: 200,
        };
        let t = failure_dialog_text(
            "pair timeout: button not pressed within 30s",
            false,
            Some(&short),
        );
        assert!(t.starts_with("Linking timed out"));
        assert!(t.contains("supervision timeout 2000 ms"));
        assert!(t.contains("below the 3000 ms") && t.contains("Disconnect the device"));
    }

    #[test]
    fn adequate_params_are_ruled_out_as_cause() {
        let fine = ConnParams {
            interval: 48,
            latency: 20,
            timeout: 600,
        };
        let t = conn_params_text(Some(&fine)).unwrap();
        assert!(t.contains("supervision timeout 6000 ms") && t.contains("not the cause"));
        assert!(!t.contains("Disconnect"));
    }

    #[test]
    fn unreadable_params_leave_only_the_failure() {
        assert!(conn_params_text(None).is_none());
        let t = failure_dialog_text("ERROR:NOT_CONNECTED", false, None);
        assert_eq!(t, "The device is not connected over Bluetooth.");
    }

    #[test]
    fn unknown_errors_pass_through_friendly() {
        assert_eq!(
            failure_text("ERROR:NOT_CONNECTED", false),
            "The device is not connected over Bluetooth."
        );
        assert!(
            failure_text("PAIR_INIT bad response: 00", false).contains("PAIR_INIT bad response")
        );
    }

    #[test]
    fn stage_events_never_regress_within_a_hop() {
        let mut m = ProgressMerger::new();
        assert_eq!(
            m.merge(&PE::Stage {
                hop: 0,
                hops: 1,
                name: "erase"
            })
            .fraction,
            0.0
        );
        let w = m.merge(&PE::Transfer {
            hop: 0,
            hops: 1,
            fraction: 0.6,
        });
        assert!((w.fraction - 0.6).abs() < 1e-9);
        assert_eq!(w.stage, "writing firmware");
        let s = m.merge(&PE::Stage {
            hop: 0,
            hops: 1,
            name: "end",
        });
        assert!((s.fraction - 0.6).abs() < 1e-9);
        assert_eq!(s.stage, "verifying + rebooting");
    }

    #[test]
    fn retry_resets_and_reconnect_fills() {
        let mut m = ProgressMerger::new();
        m.merge(&PE::Transfer {
            hop: 0,
            hops: 1,
            fraction: 0.9,
        });
        assert_eq!(
            m.merge(&PE::Stage {
                hop: 0,
                hops: 1,
                name: "retry"
            })
            .fraction,
            0.0
        );
        let r = m.merge(&PE::Reconnect { hop: 0, hops: 1 });
        assert_eq!(r.fraction, 1.0);
        assert_eq!(r.stage, "waiting for device reboot");
    }

    #[test]
    fn two_hops_merge_and_display_one_based() {
        let mut m = ProgressMerger::new();
        let a = m.merge(&PE::Transfer {
            hop: 0,
            hops: 2,
            fraction: 1.0,
        });
        assert!((a.fraction - 0.5).abs() < 1e-9);
        assert_eq!((a.hop, a.hops), (1, 2));
        let b = m.merge(&PE::Stage {
            hop: 1,
            hops: 2,
            name: "info",
        });
        assert!((b.fraction - 0.5).abs() < 1e-9);
        assert_eq!(b.hop, 2);
        let c = m.merge(&PE::Transfer {
            hop: 1,
            hops: 2,
            fraction: 0.5,
        });
        assert!((c.fraction - 0.75).abs() < 1e-9);
    }

    #[test]
    fn plan_text() {
        assert_eq!(plan_label(1, false, None), "Plan: direct (1 hop)");
        assert_eq!(
            plan_label(2, false, Some(("1.6.4", "1.8.0"))),
            "Plan: 2 hops (bridge 1.6.4 → 1.8.0)"
        );
        assert_eq!(plan_label(1, true, None), "Plan: resume interrupted update");
    }

    #[test]
    fn old_signing_era_detection() {
        assert!(is_outdated("1.3.11"));
        assert!(!is_outdated(MANDATORY_MIN_VERSION));
        assert!(!is_outdated("1.8.2"));
        assert!(is_outdated("1.5.9.42"));
        assert!(!is_outdated("1.8.2.7"));
        assert!(!is_outdated("garbage"));
    }

    #[test]
    fn live_badge_names_the_mode() {
        assert_eq!(live_badge(Some("debug")), "● Live (debug)");
        assert_eq!(live_badge(Some("warn")), "● Live (warning / error only)");
        assert_eq!(live_badge(Some("info")), "● Live (info)");
        assert_eq!(live_badge(None), "● Live");
    }

    #[test]
    fn classifies_like_the_tui() {
        assert_eq!(classify("2026-09-18 ERROR ble: gone"), Level::Error);
        assert_eq!(classify("ERROR: x"), Level::Error);
        assert_eq!(classify("[ERROR] x"), Level::Error);
        assert_eq!(classify("thread 'main' panicked at"), Level::Error);
        assert_eq!(classify("2026 WARN  slow"), Level::Warn);
        assert_eq!(classify("[WARN] y"), Level::Warn);
        assert_eq!(
            classify("… 12 log lines dropped (viewer too slow)"),
            Level::Warn
        );
        assert_eq!(classify("2026 DEBUG poll"), Level::Dim);
        assert_eq!(classify("2026 TRACE poll"), Level::Dim);
        assert_eq!(classify("2026 INFO ok"), Level::Plain);
    }

    #[test]
    fn install_step_only_when_something_is_wrong() {
        assert_eq!(
            snap().steps(),
            [
                Step::Welcome,
                Step::Bluetooth,
                Step::Link,
                Step::Fingerprint,
                Step::Finish
            ]
        );
        let mut s = snap();
        s.pam_to_repair = vec!["sudo".into()];
        assert_eq!(s.steps()[1], Step::Install);
        let mut s = snap();
        s.daemon_ok = false;
        assert_eq!(s.steps()[1], Step::Install);
    }

    #[test]
    fn fresh_machine_opens_on_welcome() {
        let s = snap();
        assert_eq!(s.initial_step(&s.steps()), 0);
    }

    #[test]
    fn resumes_at_first_unfinished_step() {
        let mut s = snap();
        s.connected = true;
        let steps = s.steps();
        assert_eq!(steps[s.initial_step(&steps)], Step::Link);
        s.paired = true;
        assert_eq!(steps[s.initial_step(&steps)], Step::Fingerprint);
    }

    #[test]
    fn unknown_fingerprint_list_counts_as_none_yet() {
        let mut s = snap();
        s.connected = true;
        s.paired = true;
        s.fp = None;
        assert_eq!(s.fingerprints(), 0);
        assert!(!s.complete(Step::Fingerprint));
    }

    #[test]
    fn everything_done_opens_on_summary() {
        let mut s = snap();
        s.connected = true;
        s.paired = true;
        s.fp = Some(0b1);
        let steps = s.steps();
        assert_eq!(steps[s.initial_step(&steps)], Step::Finish);
    }

    #[test]
    fn device_unpaired_is_not_linked() {
        let mut s = snap();
        s.connected = true;
        s.paired = true;
        s.device_unpaired = true;
        assert!(!s.complete(Step::Link));
    }

    #[test]
    fn daemon_down_is_not_skippable() {
        let mut s = snap();
        s.daemon_ok = false;
        assert!(!s.skippable(Step::Install));
        s.daemon_ok = true;
        s.pam_to_repair = vec!["sudo".into()];
        assert!(s.skippable(Step::Install));
        assert!(s.skippable(Step::Fingerprint));
        assert!(!s.skippable(Step::Link));
        assert!(!s.skippable(Step::Bluetooth));
    }

    #[test]
    fn bluetooth_settings_prefers_the_running_desktop() {
        assert_eq!(bluetooth_settings_candidates("KDE")[0][0], "systemsettings");
        assert_eq!(
            bluetooth_settings_candidates("GNOME")[0][0],
            "gnome-control-center"
        );
        assert_eq!(
            bluetooth_settings_candidates("ubuntu:GNOME")[0][0],
            "gnome-control-center"
        );
        assert_eq!(
            bluetooth_settings_candidates("sway")[0][0],
            "blueman-manager"
        );
    }

    #[test]
    fn noctalia_service_prefers_env_then_first_existing_file() {
        assert_eq!(noctalia_pam_service(Some("qs-lock"), |_| false), "qs-lock");
        assert_eq!(
            noctalia_pam_service(Some(""), |s| s == "system-auth"),
            "system-auth"
        );
        assert_eq!(noctalia_pam_service(None, |_| true), "login");
        assert_eq!(
            noctalia_pam_service(None, |s| s == "common-auth"),
            "common-auth"
        );
        assert_eq!(noctalia_pam_service(None, |_| false), "login");
    }

    const FEDORA_LOGIN: &str = "#%PAM-1.0
auth       substack     system-auth
auth       include      postlogin
account    required     pam_nologin.so
session    include      system-auth
";

    #[test]
    fn stock_login_has_no_immurok_but_follows_auth_includes() {
        assert!(!pam_has_immurok(FEDORA_LOGIN));
        assert_eq!(
            pam_auth_includes(FEDORA_LOGIN),
            ["system-auth", "postlogin"]
        );
    }

    #[test]
    fn immurok_auth_line_is_detected() {
        assert!(pam_has_immurok(
            "auth sufficient pam_immurok.so\nauth include system-auth\n"
        ));
        assert!(pam_has_immurok(
            "-auth [success=done default=ignore] /usr/lib64/security/pam_immurok.so"
        ));
    }

    #[test]
    fn commented_or_non_auth_immurok_lines_do_not_count() {
        assert!(!pam_has_immurok(
            "# auth sufficient pam_immurok.so\nauth include system-auth"
        ));
        assert!(!pam_has_immurok("account optional pam_immurok.so"));
        assert!(!pam_has_immurok(
            "auth sufficient pam_fprintd.so # pam_immurok.so"
        ));
    }
}
