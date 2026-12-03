use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

const QML_FILES: [&str; 1] = ["qml/Main.qml"];

fn main() {
    let files = QML_FILES.iter().map(|f| QmlFile::from(*f));
    CxxQtBuilder::new_qml_module(QmlModule::new("com.immurok.settings").qml_files(files))
        .files(["src/backend.rs", "src/theme.rs", "src/shim.rs"])
        .include_prefix("immurok")
        .include_dir("cpp")
        .cpp_file("cpp/shim.cpp")
        .qt_module("QuickControls2")
        .build();
}
