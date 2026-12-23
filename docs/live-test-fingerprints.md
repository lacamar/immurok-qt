# Live test: fingerprint enroll, rename, delete

- Date: 2026-12-23
- Device: immurok IK-1, firmware 1.9.6.e9c2, battery 66%, paired, connected
- Command: `cargo test --test live_fingerprints -- --ignored --nocapture`
- Needs: a person at the sensor, one enrolled finger, one new finger
- Backup: `$XDG_STATE_HOME/immurok-qt/live-test/fingerprints-<unix-time>/{device.json,gui.json}`
- Backup limit: slot bitmap and names only; the device does not export templates
- Test slot: first free slot; enrolled slots stay untouched
- State before: fingerprint slot 1 enrolled
- Result: not passed; no touch at the enroll gate, device replied `FP-gate failed: 0x06`
- Found: the app showed the touch timeout as "didn't match"; fixed in `src/errors.rs`
- State after: identical to the backup
- Not covered: enroll capture, rename, delete
