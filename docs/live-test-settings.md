# Live test: setting toggles

- Date: 2026-12-20
- Device: immurok, firmware 1.9.3.3482, battery 70%, paired, connected
- Daemon: immurok-daemon 0.9.4 (isolated, uid 950), session agent running
- Command: `cargo test --test live_settings -- --ignored --nocapture`
- Backup: `$XDG_STATE_HOME/immurok-qt/live-test/<unix-time>/{settings.json,ssh_config}`
- State before: sudo=on, polkit=on, screen=on, lock=off, ssh=off
- `SET:BOGUS:1`: daemon replies `ERROR`, settings unchanged
- sudo, polkit, screen, lock, ssh: each toggled and read back through `poll`
- ssh on: session agent adds the immurok block to `~/.ssh/config`
- ssh off: session agent removes the block; `~/.ssh/config` matches the backup
- State after: identical to the backup
- Result: `test live_daemon_toggles_each_setting ... ok` (4.13 s)
- Panic restore: a first run failed mid-toggle; the guard restored all settings
- Not covered: sudo, polkit and screen AUTH gating; `AUTH` needs root or polkitd
