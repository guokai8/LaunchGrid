#!/usr/bin/env bash
set -euo pipefail

APP_NAME="LaunchGrid"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/$APP_NAME.app"
DMG_STAGING_DIR="$DIST_DIR/dmg-staging"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"
CHECKSUM_PATH="$DMG_PATH.sha256"

cd "$ROOT_DIR"

"$ROOT_DIR/scripts/build_app.sh" >/dev/null

if [[ ! -d "$APP_DIR" ]]; then
  echo "App bundle was not produced at $APP_DIR" >&2
  exit 1
fi

rm -rf "$DMG_STAGING_DIR" "$DMG_PATH" "$CHECKSUM_PATH"
mkdir -p "$DMG_STAGING_DIR"

cp -R "$APP_DIR" "$DMG_STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$DMG_STAGING_DIR/Applications"

hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$DMG_STAGING_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH" >/dev/null

hdiutil verify "$DMG_PATH" >/dev/null
(
  cd "$DIST_DIR"
  shasum -a 256 "$APP_NAME.dmg" > "$APP_NAME.dmg.sha256"
)
rm -rf "$DMG_STAGING_DIR"

echo "$DMG_PATH"
cat "$CHECKSUM_PATH"
