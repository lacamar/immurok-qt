use std::process::{Command, Output, Stdio};
use std::time::Duration;

const TICK: Duration = Duration::from_millis(50);
pub const MINUTE: u32 = 1200;

pub fn ready_within(ticks: u32, mut ready: impl FnMut() -> bool) -> bool {
    for _ in 0..ticks {
        if ready() {
            return true;
        }
        std::thread::sleep(TICK);
    }
    ready()
}

pub fn output_within(ticks: u32, command: &mut Command) -> Output {
    let mut child = command
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    if !ready_within(ticks, || child.try_wait().unwrap().is_some()) {
        child.kill().unwrap();
    }
    child.wait_with_output().unwrap()
}
