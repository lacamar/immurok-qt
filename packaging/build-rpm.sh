#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

SPEC=$(echo packaging/*.spec)
[ -f "$SPEC" ] || { echo "need exactly one packaging/*.spec" >&2; exit 1; }
NAME=$(basename "$SPEC" .spec)
VERSION=$(awk '/^Version:/ {print $2; exit}' "$SPEC")
SOURCE_DIR="$HOME/.local/rpm/sources/$NAME"
mkdir -p "$SOURCE_DIR" "$HOME/.local/rpm/specs"

ln -sf "$PWD/$SPEC" "$HOME/.local/rpm/specs/$NAME.spec"
git archive --prefix="$NAME-$VERSION/" -o "$SOURCE_DIR/$NAME-$VERSION.tar.gz" HEAD

VENDOR_TMP=$(mktemp -d)
trap 'rm -rf "$VENDOR_TMP"' EXIT
git archive HEAD | tar -x -C "$VENDOR_TMP"
(cd "$VENDOR_TMP" && cargo vendor --locked vendor 2>/dev/null > vendor-config.toml && mv vendor-config.toml vendor/cargo-config.toml)
tar -cJf "$SOURCE_DIR/$NAME-$VERSION-vendor.tar.xz" -C "$VENDOR_TMP" vendor

mx-rpm --no-git-commit "$@" "$NAME"
