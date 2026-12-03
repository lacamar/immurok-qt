#[cxx_qt::bridge]
pub mod ffi {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;

        include!("immurok-qt/shim.h");

        fn shim_clipboard_set(text: &QString);
        fn shim_clipboard_get() -> QString;
        fn shim_configure_app(desktop_file_name: &QString, icon_resource: &QString);
        fn shim_use_fusion_style();
    }
}
