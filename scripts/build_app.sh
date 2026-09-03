#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/dist/MicaPad.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
UNIVERSAL_BINARY="$ROOT_DIR/.build/apple/Products/Release/MicaPad"

cd "$ROOT_DIR"
swift build -c release --arch arm64 --arch x86_64

swift "$ROOT_DIR/scripts/generate_icon.swift"
iconutil -c icns "$ROOT_DIR/Packaging/AppIcon.iconset" -o "$ROOT_DIR/Packaging/AppIcon.icns"

if [[ ! -x "$UNIVERSAL_BINARY" ]]; then
  echo "Universal binary was not produced at $UNIVERSAL_BINARY" >&2
  exit 1
fi

ARCHS="$(lipo -archs "$UNIVERSAL_BINARY")"
if [[ " $ARCHS " != *" arm64 "* || " $ARCHS " != *" x86_64 "* ]]; then
  echo "Expected arm64 and x86_64 slices, got: $ARCHS" >&2
  exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$UNIVERSAL_BINARY" "$MACOS_DIR/MicaPad"
cp "$ROOT_DIR/Packaging/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ROOT_DIR/Packaging/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"
chmod +x "$MACOS_DIR/MicaPad"

codesign --force --deep --sign - "$APP_DIR" >/dev/null

echo "$APP_DIR"
echo "Architectures: $ARCHS"
