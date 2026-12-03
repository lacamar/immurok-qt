# immurok-qt

Qt 6 (QML) settings app and auth dialog for the [immurok](https://github.com/immurok/app-linux-rs) fingerprint key, written in Rust with cxx-qt. Follows the noctalia shell palette.

- `immurok-gui`: settings, setup wizard, quick-fill (`--setup`, `--quick-fill`, `--gapplication-service`)
- `immurok-auth-dialog`: touch prompt and `imk run --agent` approval

## Install

```
sudo dnf copr enable lacamar/arm64-misc && sudo dnf install immurok-qt
```

## Usage

Open *immurok* from the app menu. Bind `immurok-gui --quick-fill` to a key for OTP quick-fill.

## Development

```
just test
just lint
just release
```
