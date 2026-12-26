use std::process::ExitCode;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QString, QUrl};

use immurok_qt::cli::parse_auth_args;
use immurok_qt::shim::ffi::{shim_configure_app, shim_use_fusion_style};
use immurok_qt::{QML_ROOT, backend};

const DIALOG_NO_DISPLAY: libc::c_int = 3;

extern "C" fn on_term(_: libc::c_int) {
    unsafe { libc::_exit(0) }
}

extern "C" fn on_abort(_: libc::c_int) {
    unsafe { libc::_exit(DIALOG_NO_DISPLAY) }
}

fn on_signal(signal: libc::c_int, handler: extern "C" fn(libc::c_int)) {
    unsafe { libc::signal(signal, handler as libc::sighandler_t) };
}

fn main() -> ExitCode {
    on_signal(libc::SIGTERM, on_term);
    let args: Vec<String> = std::env::args().collect();
    backend::set_auth_args(parse_auth_args(&args));

    on_signal(libc::SIGABRT, on_abort);
    let mut app = QGuiApplication::new();
    unsafe { libc::signal(libc::SIGABRT, libc::SIG_DFL) };
    shim_use_fusion_style();
    shim_configure_app(
        &QString::from("com.immurok.auth-dialog"),
        &QString::from(":/qt/qml/com/immurok/settings/data/com.immurok.Settings.png"),
    );
    let mut engine = QQmlApplicationEngine::new();
    if let Some(engine) = engine.as_mut() {
        engine.load(&QUrl::from(format!("{QML_ROOT}/AuthDialog.qml").as_str()));
    }
    ExitCode::from(app.pin_mut().exec() as u8)
}
