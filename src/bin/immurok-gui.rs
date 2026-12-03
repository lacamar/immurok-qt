use std::process::ExitCode;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QString, QUrl};

use immurok_qt::cli::{Launch, parse_launch};
use immurok_qt::shim::ffi::{shim_configure_app, shim_use_fusion_style};
use immurok_qt::{QML_ROOT, backend, dbus};

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().collect();
    let launch = parse_launch(&args);
    let skip_bus = std::env::var_os("IMMUROK_QT_GRAB").is_some()
        || std::env::var_os("IMMUROK_QT_NO_DBUS").is_some();
    if !skip_bus && !dbus::claim_or_forward(launch) {
        return ExitCode::SUCCESS;
    }
    backend::set_service(launch == Launch::Service);
    match launch {
        Launch::Main => backend::push_action("show"),
        Launch::QuickFill => backend::push_action("quick-fill"),
        Launch::Setup => backend::push_action("setup"),
        Launch::Service => {}
    }

    let mut app = QGuiApplication::new();
    shim_use_fusion_style();
    shim_configure_app(
        &QString::from("com.immurok.Settings"),
        &QString::from(":/qt/qml/com/immurok/settings/data/com.immurok.Settings.png"),
    );
    let mut engine = QQmlApplicationEngine::new();
    if let Some(engine) = engine.as_mut() {
        engine.load(&QUrl::from(format!("{QML_ROOT}/Main.qml").as_str()));
    }
    let code = app.as_mut().map(|a| a.exec()).unwrap_or(1);
    ExitCode::from(code as u8)
}
