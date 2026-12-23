#[path = "common/run_limit.rs"]
mod run_limit;

use std::process::Command;
use std::time::Duration;

use run_limit::{MINUTE, output_within, ready_within};

#[test]
fn hung_process_is_killed_at_the_limit() {
    let out = output_within(2, Command::new("sleep").arg("60"));
    assert_eq!(out.status.code(), None);
}

#[test]
fn finished_process_keeps_its_status_and_output() {
    let out = output_within(
        MINUTE,
        Command::new("sh").args(["-c", "echo log >&2; exit 3"]),
    );
    assert_eq!(out.status.code(), Some(3));
    assert_eq!(out.stderr, b"log\n");
}

#[test]
fn one_long_stall_does_not_use_up_the_limit() {
    let mut polls = 0;
    assert!(ready_within(3, || {
        polls += 1;
        if polls == 1 {
            std::thread::sleep(Duration::from_millis(500));
        }
        polls == 3
    }));
}
