#!/usr/bin/env bash
set -euo pipefail

SCHEME="WatchTower"
PROJECT="WatchTower.xcodeproj"
CONFIGURATION="Release"
DERIVED_DATA="$(pwd)/build/DerivedData"
ARCHIVE_PATH="$(pwd)/build/WatchTower.xcarchive"

echo "==> Building $SCHEME (x86_64, macOS)..."

xcodebuild archive \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -archivePath "$ARCHIVE_PATH" \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=YES \
  | xcpretty

echo "==> Archive: $ARCHIVE_PATH"
