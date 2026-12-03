# immurok-qt

- Release: COPR `lacamar/arm64-misc` via `packaging/build-rpm.sh -S --copr lacamar/arm64-misc --copr-wait`; tags `vX.Y.Z`
- Test offscreen only: `QT_QPA_PLATFORM=offscreen QT_LOGGING_TO_CONSOLE=1 IMMUROK_QT_GRAB=out.png IMMUROK_QT_GRAB_SCENE=<page>`
- Core daemon/PAM spec: `~/.local/src/arm64-misc/specfiles/immurok`
