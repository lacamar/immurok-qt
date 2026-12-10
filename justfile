test:
    cargo test

lint:
    cargo fmt --check && cargo clippy --all-targets -- -D warnings

run *args:
    cargo run --release --bin immurok-gui -- {{args}}

release:
    packaging/build-rpm.sh -S --copr lacamar/arm64-misc --copr-wait

grab:
    #!/usr/bin/env bash
    set -euo pipefail
    cargo build --release --bins
    out=target/grabs
    mkdir -p "$out"
    export QT_QPA_PLATFORM=offscreen
    for scene in device features keys fingerprints pam logs confirm gate \
        enroll-gate enroll-guide enroll-failed keyadd-otp keyadd-api keyadd-ssh \
        link-first link-second link-ecdh link-failed toast keys-sample logs-sample \
        firmware-updating quickfill; do
        IMMUROK_QT_GRAB="$out/$scene.png" IMMUROK_QT_GRAB_SCENE="$scene" target/release/immurok-gui
        test -s "$out/$scene.png"
    done
    IMMUROK_QT_GRAB="$out/auth.png" target/release/immurok-auth-dialog
    IMMUROK_QT_GRAB="$out/auth-agent.png" target/release/immurok-auth-dialog --agent --command "ssh example.com uptime"
    test -s "$out/auth.png"
    test -s "$out/auth-agent.png"
