pub mod backend;
pub mod cli;
pub mod dbus;
pub mod errors;
pub mod filter;
pub mod logic;
pub mod ops;
pub mod settings_store;
pub mod shim;
pub mod theme;

pub const QML_ROOT: &str = "qrc:/qt/qml/com/immurok/settings/qml";
