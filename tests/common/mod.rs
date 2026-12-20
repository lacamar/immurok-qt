use immurok_qt::ops;
use serde_json::{Value, json};

pub const KEYS: [(&str, &str); 5] = [
    ("sudo", "UNLOCK_SUDO"),
    ("polkit", "UNLOCK_POLKIT"),
    ("screen", "UNLOCK_SCREEN"),
    ("lock", "LOCK_SCREEN"),
    ("ssh", "SSH_TAKEOVER"),
];

pub fn settings() -> Value {
    ops::run("poll", &Value::Null).unwrap()["settings"].clone()
}

pub fn toggle_each_setting_and_restore() {
    let before = settings();
    assert!(before.is_object(), "no settings: {before}");
    for (name, _) in KEYS {
        let original = before[name].as_bool().unwrap();
        for on in [!original, original] {
            ops::run("set_setting", &json!({"key": name, "on": on})).unwrap();
            assert_eq!(settings()[name], json!(on), "{name} -> {on}");
        }
    }
    assert_eq!(settings(), before);
}
