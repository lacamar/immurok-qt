use std::process::Command;

#[test]
fn spec_parses_with_rpmspec() {
    let spec = concat!(env!("CARGO_MANIFEST_DIR"), "/packaging/immurok-qt.spec");
    let out = Command::new("rpmspec").args(["-q", spec]).output().unwrap();
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
}
