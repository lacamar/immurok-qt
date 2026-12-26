# Live test: key add, import, delete

- Date: 2026-12-26
- Device: immurok IK-1, firmware 1.9.6.e9c2, battery 60%, paired, connected
- Daemon: immurok 0.9.6
- Command: `cargo test --test live_keys -- --ignored --nocapture`
- Needs: a person at the sensor with an enrolled finger; select Start in the desktop notification, then touch at each prompt
- Backup: `$XDG_STATE_HOME/immurok-qt/live-test/keys-<unix-time>/device.json`
- Backup limit: key names, services and public keys only; no secrets or private keys
- Test keys: `qt-live-*` only; a cleanup guard deletes leftovers, also with a touch
- State before and after: no keys listed, fingerprint slot 1 enrolled, same settings

| Step | Run 1 (04:07) | Run 2 (04:23) | Run 3 (04:29) |
|------|---------------|---------------|---------------|
| OTP add, code, delete | no touch, 3 gates | passed | passed |
| OTP file import, delete | not run | passed | passed |
| API add, read, delete | not run | passed | passed |
| SSH generate, delete | not run | failed: `0xfd` twice, 3 keys made | passed |
| SSH file import, delete | not run | not run | passed |

- OTP codes in runs 2 and 3: equal to the RFC 6238 values for the test secret
- Found: SSH generate directly after other key steps replies `0xfd`, but the device makes the key; a retry adds a duplicate (immurok-qt-l6m)
- Probable cause: the daemon treats the busy reply as a failure; the test waits 12 s before generate to get a normal gate
- Found: the Keys page shows raw daemon errors, for example `FP-gate failed: 0x06` (immurok-qt-2aw)
- Run 2 left one test key; deleted with `immurok-cli key delete ssh 0`
- Earlier: 8 runs without a touch on 2026-12-23 and 2026-12-25; each prompt closed after 5 s of a 27 s gate
- Changed since: each prompt stays until its gate ends; the test waits up to 15 minutes for Start
- Touches: a key step within about 10 s of a touch passes without a new touch
- Not covered: andOTP JSON import, SEC1 PEM import, SSH signing, the QML pages
