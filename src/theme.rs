use core::pin::Pin;
use std::path::PathBuf;
use std::time::Duration;

use cxx_qt::Threading;
use cxx_qt_lib::QString;
use notify::{RecursiveMode, Watcher};
use serde_json::{Map, Value, json};

const FALLBACK: [(&str, &str); 16] = [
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
        type ThemeSource = super::ThemeSourceRust;
    }

    impl cxx_qt::Threading for ThemeSource {}
    impl cxx_qt::Initialize for ThemeSource {}
}

#[derive(Default)]
pub struct ThemeSourceRust {
    colors: QString,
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

pub fn merge_palette(file: Option<&str>) -> String {
    let mut out: Map<String, Value> = FALLBACK
        .iter()
        .map(|(k, v)| (k.to_string(), json!(v)))
        .collect();
    let parsed: Option<Map<String, Value>> = file.and_then(|t| serde_json::from_str(t).ok());
    if let Some(map) = parsed {
        for (k, _) in FALLBACK {
            if let Some(v) = map
                .get(k)
                .and_then(Value::as_str)
                .filter(|v| is_hex_color(v))
            {
                out.insert(k.to_string(), json!(v));
            }
        }
    }
    Value::Object(out).to_string()
}

fn load_palette() -> String {
    merge_palette(std::fs::read_to_string(colors_path()).ok().as_deref())
}

impl cxx_qt::Initialize for qobject::ThemeSource {
    fn initialize(mut self: Pin<&mut Self>) {
        let initial = load_palette();
        self.as_mut().set_colors(QString::from(initial.as_str()));
        let handle = self.qt_thread();
        std::thread::spawn(move || watch_palette(initial, handle));
    }
}

fn watch_palette(mut last: String, handle: cxx_qt::CxxQtThread<qobject::ThemeSource>) {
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
        let next = load_palette();
        if next != last {
            last = next.clone();
            if handle
                .queue(move |mut theme| theme.as_mut().set_colors(QString::from(next.as_str())))
                .is_err()
            {
                break;
            }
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
    fn missing_file_uses_fallback() {
        let p = parsed(&merge_palette(None));
        assert_eq!(p["mSurface"], "#1b1d20");
        assert_eq!(p.as_object().unwrap().len(), 16);
    }

    #[test]
    fn file_overrides_valid_keys_only() {
        let p = parsed(&merge_palette(Some(
            r##"{"mPrimary":"#00639b","mError":"red","extra":"#ffffff"}"##,
        )));
        assert_eq!(p["mPrimary"], "#00639b");
        assert_eq!(p["mError"], "#ffb4ab");
        assert!(p.get("extra").is_none());
    }

    #[test]
    fn corrupt_file_uses_fallback() {
        assert_eq!(merge_palette(Some("{ nope")), merge_palette(None));
    }
}
