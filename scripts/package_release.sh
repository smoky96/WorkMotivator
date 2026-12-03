#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="WorkMotivator"
VERSION="1.0.0"
VOLUME_NAME="上班鼓励器"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
DIST_DIR="$ROOT_DIR/dist"
STAGE_DIR="$BUILD_DIR/dmg_stage"
DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
ZIP_PATH="$DIST_DIR/$APP_NAME-$VERSION.zip"

cd "$ROOT_DIR"

echo "1) Building and signing $APP_NAME.app..."
"$ROOT_DIR/scripts/build_app.sh"
codesign --verify --deep --strict "$APP_BUNDLE"

mkdir -p "$DIST_DIR"
rm -rf "$STAGE_DIR" "$DMG_PATH" "$ZIP_PATH"

echo "2) Creating DMG at $DMG_PATH..."
mkdir -p "$STAGE_DIR"
ditto "$APP_BUNDLE" "$STAGE_DIR/$APP_NAME.app"
ln -s /Applications "$STAGE_DIR/Applications"

hdiutil create \
  -volname "$VOLUME_NAME" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGE_DIR"

echo "3) Creating ZIP at $ZIP_PATH..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "4) Verifying packages..."
hdiutil verify "$DMG_PATH"
unzip -tq "$ZIP_PATH"

echo ""
ls -lh "$DMG_PATH" "$ZIP_PATH"
