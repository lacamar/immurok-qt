use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};
use std::path::Path;

const SINGLETONS: [&str; 4] = ["Theme", "Rpc", "Util", "Icons"];

fn main() {
    let mut files: Vec<QmlFile> = Vec::new();
    let mut names: Vec<String> = std::fs::read_dir("qml")
        .expect("qml directory")
        .filter_map(|e| e.ok())
        .filter_map(|e| {
            e.path()
                .file_stem()
                .map(|s| s.to_string_lossy().into_owned())
        })
        .collect();
    names.sort();
    for name in names {
        let path = format!("qml/{name}.qml");
        if Path::new(&path).exists() {
            files.push(QmlFile::from(path.as_str()).singleton(SINGLETONS.contains(&name.as_str())));
        }
    }
    CxxQtBuilder::new_qml_module(QmlModule::new("com.immurok.settings").qml_files(files))
        .files(["src/backend.rs", "src/theme.rs", "src/shim.rs"])
        .include_prefix("immurok")
        .include_dir("cpp")
        .cpp_file("cpp/shim.cpp")
        .qrc_resources([
            "data/com.immurok.Settings.png",
            "data/immurok-fingerprint-symbolic.svg",
        ])
        .qt_module("QuickControls2")
        .build();
    println!("cargo::rerun-if-changed=qml");
}
