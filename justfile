test:
    cargo test

lint:
    cargo fmt --check && cargo clippy --all-targets -- -D warnings

run *args:
    cargo run --release --bin immurok-gui -- {{args}}

release:
    packaging/build-rpm.sh -S --copr lacamar/arm64-misc --copr-wait
