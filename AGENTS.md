# immurok-qt

- COPR: `lacamar/arm64-misc`; release: commit, `git tag vX.Y.Z`, push, `just release`
- Architecture: one `Backend` QObject (`src/backend.rs`) runs `immurok-client` calls on worker threads (`src/ops.rs`) and returns JSON to QML (`qml/`); `src/dbus.rs` owns `com.immurok.Settings`; `src/theme.rs` watches noctalia `colors.json`
- Client crates pinned to upstream app-linux-rs tag in `Cargo.toml`; core daemon/PAM spec and noctalia patches: `~/.local/src/arm64-misc/specfiles/immurok`
- Test offscreen only: `QT_QPA_PLATFORM=offscreen QT_LOGGING_TO_CONSOLE=1 IMMUROK_QT_GRAB=out.png IMMUROK_QT_GRAB_SCENE=<page>`
- RPM build needs `lld` and `%global _lto_cflags %{nil}` (cxx-qt link)
