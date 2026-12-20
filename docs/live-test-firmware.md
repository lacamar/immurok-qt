# Live test: firmware update

- Date: 2026-12-20
- Device: immurok IK-1, battery 70%, paired, connected, host slot 1
- Daemon: immurok-daemon 0.9.4
- Command: `cargo test --test live_firmware -- --ignored --nocapture`
- Backup: `$XDG_STATE_HOME/immurok-qt/live-test/firmware-<unix-time>/{device.json,last-check.json,pending.json}`
- Backed-up state: settings, pairing, host slots, fingerprint bitmap, key list
- State before: sudo=on, polkit=on, screen=on, lock=off, ssh=off; fingerprint slot 1; no keys
- `fw_check` (forced): 1.9.3.3482 → 1.9.6, plan direct (1 hop)
- `fw_update`: querying device, writing firmware 0 → 100 %, verifying + rebooting, waiting for device reboot
- Result: version 1.9.6; `fw_check` reports device 1.9.6.e9c2, no update
- State after: identical to the backup
- Result: `test live_device_updates_firmware_and_keeps_state ... ok` (130.75 s)
- Not covered: two-hop bridge update, resume after an interrupted hop, low-battery refusal
