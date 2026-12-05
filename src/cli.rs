#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Launch {
    Main,
    QuickFill,
    Service,
    Setup,
}

pub fn parse_launch(args: &[String]) -> Launch {
    let mut launch = Launch::Main;
    for a in args.iter().skip(1) {
        match a.as_str() {
            "--quick-fill" => return Launch::QuickFill,
            "--setup" => return Launch::Setup,
            "--gapplication-service" => launch = Launch::Service,
            _ => {}
        }
    }
    launch
}

pub fn parse_auth_args(args: &[String]) -> serde_json::Value {
    let mut agent = false;
    let mut command = String::new();
    let mut timeout: i64 = 30;
    let mut it = args.iter().skip(1);
    while let Some(a) = it.next() {
        if a == "--agent" {
            agent = true;
        } else if let Some(v) = a.strip_prefix("--command=") {
            command = v.to_string();
        } else if a == "--command" {
            command = it.next().cloned().unwrap_or_default();
        } else if let Some(v) = a.strip_prefix("--timeout=") {
            timeout = v.parse().unwrap_or(30);
        } else if a == "--timeout" {
            timeout = it.next().and_then(|v| v.parse().ok()).unwrap_or(30);
        }
    }
    serde_json::json!({"agent": agent, "command": command, "timeout": timeout.max(1)})
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AuthDialogEnd {
    Cancel,
    Close { shown: bool },
    Dismissed,
    StartFailed,
}

pub const fn auth_exit_code(end: AuthDialogEnd) -> Option<u8> {
    match end {
        AuthDialogEnd::Cancel | AuthDialogEnd::Close { shown: true } => Some(1),
        AuthDialogEnd::Close { shown: false } => None,
        AuthDialogEnd::Dismissed | AuthDialogEnd::StartFailed => Some(0),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn v(a: &[&str]) -> Vec<String> {
        a.iter().map(|s| s.to_string()).collect()
    }

    #[test]
    fn no_args_is_main() {
        assert_eq!(parse_launch(&v(&["immurok-gui"])), Launch::Main);
    }

    #[test]
    fn quick_fill_flag() {
        assert_eq!(
            parse_launch(&v(&["immurok-gui", "--quick-fill"])),
            Launch::QuickFill
        );
    }

    #[test]
    fn setup_flag() {
        assert_eq!(parse_launch(&v(&["immurok-gui", "--setup"])), Launch::Setup);
    }

    #[test]
    fn service_flag() {
        assert_eq!(
            parse_launch(&v(&["immurok-gui", "--gapplication-service"])),
            Launch::Service
        );
    }

    #[test]
    fn auth_args_default_to_generic_prompt() {
        let a = parse_auth_args(&v(&["immurok-auth-dialog"]));
        assert_eq!(a["agent"], false);
        assert_eq!(a["command"], "");
        assert_eq!(a["timeout"], 30);
    }

    #[test]
    fn auth_args_agent_mode() {
        let a = parse_auth_args(&v(&[
            "d",
            "--agent",
            "--command",
            "sudo ls",
            "--timeout",
            "12",
        ]));
        assert_eq!(a["agent"], true);
        assert_eq!(a["command"], "sudo ls");
        assert_eq!(a["timeout"], 12);
    }

    #[test]
    fn auth_args_equals_form_and_timeout_floor() {
        let a = parse_auth_args(&v(&["d", "--agent", "--command=a:b", "--timeout=0"]));
        assert_eq!(a["command"], "a:b");
        assert_eq!(a["timeout"], 1);
        assert_eq!(parse_auth_args(&v(&["d", "--timeout", "x"]))["timeout"], 30);
    }

    #[test]
    fn quick_fill_wins_over_service() {
        assert_eq!(
            parse_launch(&v(&[
                "immurok-gui",
                "--gapplication-service",
                "--quick-fill"
            ])),
            Launch::QuickFill
        );
    }

    #[test]
    fn auth_exit_cancels_only_on_user_action() {
        assert_eq!(auth_exit_code(AuthDialogEnd::Cancel), Some(1));
        assert_eq!(
            auth_exit_code(AuthDialogEnd::Close { shown: true }),
            Some(1)
        );
    }

    #[test]
    fn auth_exit_ignores_close_before_first_frame() {
        assert_eq!(auth_exit_code(AuthDialogEnd::Close { shown: false }), None);
    }

    #[test]
    fn auth_exit_is_zero_when_not_user_driven() {
        assert_eq!(auth_exit_code(AuthDialogEnd::Dismissed), Some(0));
        assert_eq!(auth_exit_code(AuthDialogEnd::StartFailed), Some(0));
    }
}
