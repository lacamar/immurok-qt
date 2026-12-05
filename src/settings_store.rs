use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use immurok_client::fingerprint::SWITCH_SLOT;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(rename_all = "lowercase")]
pub enum ThemeMode {
    #[default]
    System,
    Light,
    Dark,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
#[serde(default)]
pub struct GuiSettings {
    pub fingerprint_names: BTreeMap<u8, String>,
    pub setup_completed: bool,
    pub theme: ThemeMode,
}

impl GuiSettings {
    pub const SWITCH_NAME: &'static str = "Switch Host";

    pub fn fingerprint_name(&self, slot: u8) -> String {
        if slot == SWITCH_SLOT {
            return Self::SWITCH_NAME.to_string();
        }
        self.fingerprint_names
            .get(&slot)
            .cloned()
            .unwrap_or_else(|| format!("Finger {}", slot + 1))
    }

    pub fn set_fingerprint_name(&mut self, slot: u8, name: &str) {
        if slot == SWITCH_SLOT {
            return;
        }
        let name = name.trim();
        if name.is_empty() {
            self.fingerprint_names.remove(&slot);
        } else {
            self.fingerprint_names.insert(slot, name.to_string());
        }
    }

    pub fn clear_fingerprint_names(&mut self) {
        self.fingerprint_names.clear();
    }
}

pub fn path() -> PathBuf {
    config_home().join("immurok").join("gui.json")
}

pub fn config_home() -> PathBuf {
    std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .unwrap_or_else(|| {
            let home = std::env::var_os("HOME")
                .map(PathBuf::from)
                .unwrap_or_else(|| PathBuf::from("."));
            home.join(".config")
        })
}

pub fn load_from(path: &Path) -> GuiSettings {
    fs::read(path)
        .ok()
        .and_then(|bytes| serde_json::from_slice(&bytes).ok())
        .unwrap_or_default()
}

pub fn save_to(path: &Path, s: &GuiSettings) -> Result<(), String> {
    if let Some(dir) = path.parent() {
        fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    }
    let json = serde_json::to_vec_pretty(s).map_err(|e| e.to_string())?;
    let tmp = path.with_extension("json.tmp");
    {
        let mut f = fs::OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .mode(0o600)
            .open(&tmp)
            .map_err(|e| e.to_string())?;
        f.write_all(&json).map_err(|e| e.to_string())?;
    }
    fs::set_permissions(&tmp, fs::Permissions::from_mode(0o600)).map_err(|e| e.to_string())?;
    fs::rename(&tmp, path).map_err(|e| e.to_string())
}

pub fn load() -> GuiSettings {
    load_from(&path())
}

pub fn save(s: &GuiSettings) -> Result<(), String> {
    save_to(&path(), s)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::PermissionsExt;

    #[test]
    fn defaults_when_missing() {
        let dir = tempfile::tempdir().unwrap();
        let s = load_from(&dir.path().join("gui.json"));
        assert_eq!(s, GuiSettings::default());
        assert_eq!(s.theme, ThemeMode::System);
        assert!(!s.setup_completed);
        assert!(s.fingerprint_names.is_empty());
    }

    #[test]
    fn roundtrip_and_mode_0600() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("sub").join("gui.json");
        let mut s = GuiSettings {
            theme: ThemeMode::Dark,
            ..Default::default()
        };
        s.set_fingerprint_name(0, "Right thumb");
        save_to(&p, &s).unwrap();
        assert_eq!(
            std::fs::metadata(&p).unwrap().permissions().mode() & 0o777,
            0o600
        );
        assert_eq!(load_from(&p), s);
    }

    #[test]
    fn corrupt_file_falls_back_to_default() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("gui.json");
        std::fs::write(&p, b"{ not json").unwrap();
        assert_eq!(load_from(&p), GuiSettings::default());
    }

    #[test]
    fn theme_mode_serializes_lowercase() {
        assert_eq!(serde_json::to_string(&ThemeMode::Dark).unwrap(), "\"dark\"");
    }

    #[test]
    fn fingerprint_names() {
        let mut s = GuiSettings::default();
        assert_eq!(s.fingerprint_name(0), "Finger 1");
        assert_eq!(s.fingerprint_name(4), "Finger 5");
        assert_eq!(s.fingerprint_name(SWITCH_SLOT), GuiSettings::SWITCH_NAME);

        s.set_fingerprint_name(0, "  Right thumb ");
        assert_eq!(s.fingerprint_name(0), "Right thumb");
        s.set_fingerprint_name(SWITCH_SLOT, "nope");
        assert_eq!(s.fingerprint_name(SWITCH_SLOT), "Switch Host");
        assert!(!s.fingerprint_names.contains_key(&SWITCH_SLOT));
        s.set_fingerprint_name(0, "   ");
        assert_eq!(s.fingerprint_name(0), "Finger 1");

        s.set_fingerprint_name(2, "Left index");
        s.clear_fingerprint_names();
        assert!(s.fingerprint_names.is_empty());
    }

    #[test]
    fn unknown_fields_are_ignored_and_missing_ones_default() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("gui.json");
        std::fs::write(&p, br#"{"theme":"light","future_field":1}"#).unwrap();
        let s = load_from(&p);
        assert_eq!(s.theme, ThemeMode::Light);
        assert!(!s.setup_completed);
    }

    #[test]
    fn legacy_fields_load_and_are_dropped_on_save() {
        let dir = tempfile::tempdir().unwrap();
        let p = dir.path().join("gui.json");
        std::fs::write(
            &p,
            br#"{"output":"xdotool","portal_restore_token":"tok","x11_hotkey":"ctrl+backslash","setup_completed":true}"#,
        )
        .unwrap();
        let s = load_from(&p);
        assert!(s.setup_completed);
        save_to(&p, &s).unwrap();
        let saved = std::fs::read_to_string(&p).unwrap();
        for key in ["output", "portal_restore_token", "x11_hotkey"] {
            assert!(!saved.contains(key), "{key} still in {saved}");
        }
    }
}
