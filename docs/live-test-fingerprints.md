# Live test: fingerprint enroll, rename, delete

- Date: 2026-12-25
- Device: immurok IK-1, firmware 1.9.6.e9c2, battery 65%, paired, connected
- Command: `cargo test --test live_fingerprints -- --ignored --nocapture`
- Needs: a person at the sensor, one enrolled finger, one new finger
- Backup: `$XDG_STATE_HOME/immurok-qt/live-test/fingerprints-<unix-time>/{device.json,gui.json}`
- Backup limit: slot bitmap and names only; the device does not export templates
- Test slot: first free slot (slot 2); enrolled slots stay untouched
- State before and after: fingerprint slot 1 enrolled

| Run | Enroll | Rename | Delete |
|-----|--------|--------|--------|
| 1 | failed 3 times, 4 of 9 captures at best; one prompt only, many `overlap` rejects | not run | not run |
| 2 | passed | passed | `OK`, but the slot was still listed; second delete cleared it |
| 3 | passed | passed | passed, slot clear after 1.4 s |

- Found: the app showed a touch timeout as "didn't match"; fixed in `src/errors.rs`
- Open: run 2 stale slot after delete, seen once, cause not confirmed (immurok-qt-ptr)
- Possible cause: the daemon caches the first `FP:LIST` reply after a delete
- Not covered: slot 6 (host switch), the QML pages
