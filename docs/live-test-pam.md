# Live test: PAM install and remove

- Date: 2026-12-26
- Device: immurok IK-1, battery 60%, connected
- Packages: immurok 0.9.6 (installed helper), immurok-qt 0.2.32 (worktree build)
- Command: `cargo test --test live_pam -- --ignored --nocapture`
- Backup: `$XDG_STATE_HOME/immurok-qt/pam-backup-20261220215340`; the test also keeps a root copy and restores it
- State before: sudo and polkit-1 installed, sudo-i not installed

| Step | sudo | polkit-1 |
|------|------|----------|
| remove | Removed from sudo, Not present for sudo-i | Removed from polkit-1 |
| remove again | Not present for sudo, sudo-i | Not present for polkit-1 |
| add | Installed for sudo, sudo-i | Installed for polkit-1 |
| add again | Already present for sudo, sudo-i | Already present for polkit-1 |

- Result: `test live_pam_remove_and_install ... ok` (4.56 s)
- Other PAM lines: unchanged after each step
- State after: sudo, sudo-i and polkit-1 identical to the backup
- `add sudo` also adds the line to `sudo-i`, which did not have it before
- `add` puts the line above the first auth line, so it moves above the ha-remote lines
- Run 1: stopped after `remove sudo`; the test did not expect the `sudo-i` toast; files restored
- Run 2: helper prompt dismissed; the app returned `Authorization cancelled`; files restored
- Not covered: clicks in the PAM page, a sudo or polkit login while the lines are removed
