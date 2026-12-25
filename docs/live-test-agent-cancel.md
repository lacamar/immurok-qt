# Live test: agent dialog Cancel

- Date: 2026-12-25
- Device: immurok IK-1, firmware 1.9.6.e9c2, battery 60%, paired, connected
- Packages: immurok 0.9.6, immurok-qt 0.2.31 (installed binaries)
- Session: headless niri; `immurok-session-agent` started there under `strace`
- Click: virtual pointer (`wlrctl pointer click left`) on Cancel; sensor not touched

| Command | Dialog exit | imk stderr | imk exit | Command ran |
|---------|-------------|------------|----------|-------------|
| `imk run --agent -- sudo true` | 1 | `imk: agent command rejected by user` | 77 | no sudo entry in the journal |
| `imk run --agent -- touch <marker>` | 1 | `imk: agent command rejected by user` | 77 | no, marker file absent |

- imk returned 1.0 s and 1.2 s after the click; the dialog timeout is 30 s
- State after: `immurok-session-agent.service` restarted and subscribed
- Not covered: a physical mouse click on the user's desktop
