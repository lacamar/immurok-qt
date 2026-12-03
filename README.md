# immurok-qt

Qt 6 (QML) settings app and auth dialog for the [immurok](https://github.com/immurok/app-linux-rs) fingerprint key, written in Rust with cxx-qt. Follows the noctalia shell palette.

- `immurok-gui`: settings, setup wizard, quick-fill (`--setup`, `--quick-fill`, `--gapplication-service`)
- `immurok-auth-dialog`: touch prompt and `imk run --agent` approval

Install: `dnf copr enable lacamar/arm64-misc && dnf install immurok-qt`
