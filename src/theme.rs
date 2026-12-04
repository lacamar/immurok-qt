use core::pin::Pin;
use std::path::PathBuf;
use std::time::Duration;

use cxx_qt::{CxxQtType, Threading};
use cxx_qt_lib::QString;
use notify::{RecursiveMode, Watcher};
use serde_json::{Map, Value, json};

use crate::settings_store::{self, ThemeMode};

const DARK: [(&str, &str); 16] = [
    ("mPrimary", "#7fb4f0"),
    ("mOnPrimary", "#06223f"),
    ("mSecondary", "#b4c5d8"),
    ("mOnSecondary", "#1f2f3f"),
    ("mTertiary", "#d3bde8"),
    ("mOnTertiary", "#38274a"),
    ("mError", "#ffb4ab"),
    ("mOnError", "#690005"),
    ("mSurface", "#1b1d20"),
    ("mOnSurface", "#e3e2e6"),
    ("mSurfaceVariant", "#2b2e33"),
    ("mOnSurfaceVariant", "#c3c7ce"),
    ("mOutline", "#44484f"),
    ("mShadow", "#000000"),
    ("mHover", "#d3bde8"),
    ("mOnHover", "#38274a"),
];

const LIGHT: [(&str, &str); 16] = [
    ("mPrimary", "#00639b"),
    ("mOnPrimary", "#ffffff"),
    ("mSecondary", "#51606f"),
    ("mOnSecondary", "#ffffff"),
    ("mTertiary", "#68587a"),
    ("mOnTertiary", "#ffffff"),
    ("mError", "#ba1a1a"),
    ("mOnError", "#ffffff"),
    ("mSurface", "#f9f9fc"),
    ("mOnSurface", "#1a1c1e"),
    ("mSurfaceVariant", "#eeedf1"),
    ("mOnSurfaceVariant", "#42474e"),
    ("mOutline", "#c2c7cf"),
    ("mShadow", "#000000"),
    ("mHover", "#68587a"),
    ("mOnHover", "#ffffff"),
];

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
        #[qproperty(QString, colors)]
        #[qproperty(QString, mode)]
        type ThemeSource = super::ThemeSourceRust;

        #[qinvokable]
        #[cxx_name = "setTheme"]
        fn set_theme(self: Pin<&mut ThemeSource>, mode: &QString);

        #[qinvokable]
        #[cxx_name = "setSystemDark"]
        fn set_system_dark(self: Pin<&mut ThemeSource>, dark: bool);
    }

    impl cxx_qt::Threading for ThemeSource {}
    impl cxx_qt::Initialize for ThemeSource {}
}

#[derive(Default)]
pub struct ThemeSourceRust {
    colors: QString,
    mode: QString,
    qt_dark: bool,
    portal_dark: Option<bool>,
}

pub fn colors_path() -> PathBuf {
    let base = std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .unwrap_or_else(|| {
            let home = std::env::var_os("HOME")
                .map(PathBuf::from)
                .unwrap_or_else(|| PathBuf::from("."));
            home.join(".config")
        });
    base.join("noctalia").join("colors.json")
}

fn is_hex_color(s: &str) -> bool {
    let Some(h) = s.strip_prefix('#') else {
        return false;
    };
    matches!(h.len(), 6 | 8) && h.chars().all(|c| c.is_ascii_hexdigit())
}

fn mode_from(s: &str) -> ThemeMode {
    serde_json::from_value(json!(s)).unwrap_or_default()
}

fn mode_name(mode: ThemeMode) -> String {
    serde_json::to_value(mode)
        .ok()
        .and_then(|v| v.as_str().map(String::from))
        .unwrap_or_default()
}

fn is_dark(hex: &str) -> bool {
    let channel = |i: usize| u8::from_str_radix(&hex[i..i + 2], 16).unwrap_or(0) as u32;
    hex.len() >= 7 && channel(1) * 299 + channel(3) * 587 + channel(5) * 114 < 128_000
}

pub fn palette(file: Option<&str>, mode: ThemeMode, system_dark: bool) -> String {
    let dark = match mode {
        ThemeMode::Light => false,
        ThemeMode::Dark => true,
        ThemeMode::System => system_dark,
    };
    let parsed: Option<Map<String, Value>> = match mode {
        ThemeMode::System => file
            .and_then(|t| serde_json::from_str::<Map<String, Value>>(t).ok())
            .filter(|m| {
                m.get("mSurface")
                    .and_then(Value::as_str)
                    .filter(|v| is_hex_color(v))
                    .is_none_or(|v| is_dark(v) == dark)
            }),
        _ => None,
    };
    let base = if dark { DARK } else { LIGHT };
    let out: Map<String, Value> = base
        .iter()
        .map(|(k, v)| {
            let v = parsed
                .as_ref()
                .and_then(|m| m.get(*k))
                .and_then(Value::as_str)
                .filter(|v| is_hex_color(v))
                .unwrap_or(v);
            (k.to_string(), json!(v))
        })
        .collect();
    Value::Object(out).to_string()
}

fn portal_scheme(value: &zbus::zvariant::OwnedValue) -> Option<bool> {
    let v: &zbus::zvariant::Value = value;
    let inner = match v {
        zbus::zvariant::Value::Value(inner) => inner.as_ref(),
        other => other,
    };
    match u32::try_from(inner).ok()? {
        1 => Some(true),
        2 => Some(false),
        _ => None,
    }
}

fn watch_portal(handle: cxx_qt::CxxQtThread<qobject::ThemeSource>) -> zbus::Result<()> {
    let conn = zbus::blocking::Connection::session()?;
    let proxy = zbus::blocking::Proxy::new(
        &conn,
        "org.freedesktop.portal.Desktop",
        "/org/freedesktop/portal/desktop",
        "org.freedesktop.portal.Settings",
    )?;
    let send = |dark: Option<bool>| {
        handle
            .queue(move |mut theme| {
                theme.as_mut().rust_mut().portal_dark = dark;
                theme.reload();
            })
            .is_ok()
    };
    let initial: zbus::zvariant::OwnedValue =
        proxy.call("ReadOne", &("org.freedesktop.appearance", "color-scheme"))?;
    if !send(portal_scheme(&initial)) {
        return Ok(());
    }
    for msg in proxy.receive_signal("SettingChanged")? {
        let Ok((ns, key, value)) = msg
            .body()
            .deserialize::<(String, String, zbus::zvariant::OwnedValue)>()
        else {
            continue;
        };
        if ns == "org.freedesktop.appearance"
            && key == "color-scheme"
            && !send(portal_scheme(&value))
        {
            break;
        }
    }
    Ok(())
}

impl qobject::ThemeSource {
    fn reload(mut self: Pin<&mut Self>) {
        let mode = mode_from(&self.mode().to_string());
        let file = match mode {
            ThemeMode::System => std::fs::read_to_string(colors_path()).ok(),
            _ => None,
        };
        let system_dark = self.rust().portal_dark.unwrap_or(self.rust().qt_dark);
        let next = palette(file.as_deref(), mode, system_dark);
        self.as_mut().set_colors(QString::from(next.as_str()));
    }

    pub fn set_theme(mut self: Pin<&mut Self>, mode: &QString) {
        let mode = mode_from(&mode.to_string());
        let mut s = settings_store::load();
        if s.theme != mode {
            s.theme = mode;
            if let Err(e) = settings_store::save(&s) {
                eprintln!("immurok-qt: cannot save theme: {e}");
            }
        }
        self.as_mut()
            .set_mode(QString::from(mode_name(mode).as_str()));
        self.reload();
    }

    pub fn set_system_dark(mut self: Pin<&mut Self>, dark: bool) {
        self.as_mut().rust_mut().qt_dark = dark;
        self.reload();
    }
}

impl cxx_qt::Initialize for qobject::ThemeSource {
    fn initialize(mut self: Pin<&mut Self>) {
        let mode = settings_store::load().theme;
        self.as_mut()
            .set_mode(QString::from(mode_name(mode).as_str()));
        self.as_mut().reload();
        let handle = self.qt_thread();
        std::thread::spawn(move || watch_palette(handle));
        let handle = self.qt_thread();
        std::thread::spawn(move || {
            if let Err(e) = watch_portal(handle) {
                eprintln!("immurok-qt: no portal color-scheme: {e}");
            }
        });
    }
}

fn watch_palette(handle: cxx_qt::CxxQtThread<qobject::ThemeSource>) {
    let (tx, rx) = std::sync::mpsc::channel();
    let Ok(mut watcher) = notify::recommended_watcher(move |_| {
        let _ = tx.send(());
    }) else {
        return;
    };
    let file = colors_path();
    let dir = file.parent().map(PathBuf::from).unwrap_or_default();
    let _ = watcher.watch(&dir, RecursiveMode::NonRecursive);
    if let Some(parent) = dir.parent() {
        let _ = watcher.watch(parent, RecursiveMode::NonRecursive);
    }
    while rx.recv().is_ok() {
        std::thread::sleep(Duration::from_millis(80));
        while rx.try_recv().is_ok() {}
        if handle.queue(|theme| theme.reload()).is_err() {
            break;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parsed(s: &str) -> Value {
        serde_json::from_str(s).unwrap()
    }

    #[test]
    fn system_without_file_follows_system_scheme() {
        let dark = parsed(&palette(None, ThemeMode::System, true));
        assert_eq!(dark["mSurface"], "#1b1d20");
        assert_eq!(dark.as_object().unwrap().len(), 16);
        let light = parsed(&palette(None, ThemeMode::System, false));
        assert_eq!(light["mSurface"], "#f9f9fc");
    }

    #[test]
    fn system_ignores_file_with_other_scheme() {
        let light_file = Some(r##"{"mSurface":"#f9f9fc","mPrimary":"#123456"}"##);
        let p = parsed(&palette(light_file, ThemeMode::System, true));
        assert_eq!(p["mSurface"], "#1b1d20");
        assert_eq!(p["mPrimary"], "#7fb4f0");
        let p = parsed(&palette(light_file, ThemeMode::System, false));
        assert_eq!(p["mPrimary"], "#123456");
    }

    #[test]
    fn system_file_overrides_valid_keys_only() {
        let p = parsed(&palette(
            Some(r##"{"mPrimary":"#00639b","mError":"red","extra":"#ffffff"}"##),
            ThemeMode::System,
            true,
        ));
        assert_eq!(p["mPrimary"], "#00639b");
        assert_eq!(p["mError"], "#ffb4ab");
        assert!(p.get("extra").is_none());
    }

    #[test]
    fn corrupt_file_uses_system_scheme() {
        assert_eq!(
            palette(Some("{ nope"), ThemeMode::System, true),
            palette(None, ThemeMode::Dark, false)
        );
    }

    #[test]
    fn explicit_mode_ignores_file_and_system() {
        let file = Some(r##"{"mSurface":"#123456"}"##);
        assert_eq!(
            parsed(&palette(file, ThemeMode::Light, true))["mSurface"],
            "#f9f9fc"
        );
        assert_eq!(
            parsed(&palette(file, ThemeMode::Dark, false))["mSurface"],
            "#1b1d20"
        );
    }

    #[test]
    fn mode_names_roundtrip() {
        for m in [ThemeMode::System, ThemeMode::Light, ThemeMode::Dark] {
            assert_eq!(mode_from(&mode_name(m)), m);
        }
        assert_eq!(mode_from("bogus"), ThemeMode::System);
    }
}
