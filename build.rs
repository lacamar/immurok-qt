use cxx_qt_build::{CxxQtBuilder, QmlModule};

fn main() {
    CxxQtBuilder::new_qml_module(QmlModule::new("com.immurok.settings").qml_files(["qml/Main.qml"]))
        .files(["src/backend.rs"])
        .build();
}
