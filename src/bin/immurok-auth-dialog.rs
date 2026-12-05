use std::process::ExitCode;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QString, QUrl};

use immurok_qt::cli::{AuthDialogEnd, auth_exit_code, parse_auth_args};
use immurok_qt::shim::ffi::{shim_configure_app, shim_use_fusion_style};
use immurok_qt::{QML_ROOT, backend};

const DISMISSED_CODE: libc::c_int = match auth_exit_code(AuthDialogEnd::Dismissed) {
    Some(code) => code as libc::c_int,
    None => 0,
};

extern "C" fn on_term(_: libc::c_int) {
    unsafe { libc::_exit(DISMISSED_CODE) }
}

fn main() -> ExitCode {
    unsafe {
        libc::signal(
            libc::SIGTERM,
            on_term as extern "C" fn(libc::c_int) as libc::sighandler_t,
        )
    };
    let args: Vec<String> = std::env::args().collect();
    backend::set_auth_args(parse_auth_args(&args));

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
    match app.as_mut() {
        Some(app) => ExitCode::from(app.exec() as u8),
        None => ExitCode::from(auth_exit_code(AuthDialogEnd::StartFailed).unwrap_or(0)),
    }
}
