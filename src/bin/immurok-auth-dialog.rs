use std::process::ExitCode;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QString, QUrl};

use immurok_qt::cli::parse_auth_args;
use immurok_qt::shim::ffi::{shim_configure_app, shim_use_fusion_style};
use immurok_qt::{QML_ROOT, backend};

extern "C" fn on_term(_: libc::c_int) {
    unsafe { libc::_exit(0) }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().collect();
    backend::set_auth_args(parse_auth_args(&args));
    unsafe {
        libc::signal(
            libc::SIGTERM,
            on_term as extern "C" fn(libc::c_int) as libc::sighandler_t,
        )
    };

    let mut app = QGuiApplication::new();
    shim_use_fusion_style();
    shim_configure_app(
        &QString::from("com.immurok.auth-dialog"),
        &QString::from(":/qt/qml/com/immurok/settings/data/com.immurok.Settings.png"),
    );
    let mut engine = QQmlApplicationEngine::new();
    if let Some(engine) = engine.as_mut() {
        engine.load(&QUrl::from(format!("{QML_ROOT}/AuthDialog.qml").as_str()));
    }
    let code = app.as_mut().map(|a| a.exec()).unwrap_or(1);
    ExitCode::from(code as u8)
}
