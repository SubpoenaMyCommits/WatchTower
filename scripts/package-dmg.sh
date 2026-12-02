#!/usr/bin/env bash
set -euo pipefail

ARCHIVE_PATH="$(pwd)/build/WatchTower.xcarchive"
APP_NAME="NOTORYX WATCHTOWER"
APP_PATH="$ARCHIVE_PATH/Products/Applications/$APP_NAME.app"
DIST_DIR="$(pwd)/dist"
DMG_NAME="NOTORYX-WATCHTOWER"

# Read version from built binary
VERSION=$(defaults read "$APP_PATH/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "0.5.0")
DMG_PATH="$DIST_DIR/$DMG_NAME-$VERSION.dmg"

mkdir -p "$DIST_DIR"

echo "==> Packaging $APP_NAME v$VERSION..."

# Create DMG with hdiutil
STAGING=$(mktemp -d)
cp -R "$APP_PATH" "$STAGING/"

hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGING"

echo "==> DMG: $DMG_PATH"
ls -lh "$DMG_PATH"
