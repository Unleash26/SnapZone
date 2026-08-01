#!/usr/bin/env bash

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_ROOT="$PROJECT_DIR/build/GitHubRelease"
DERIVED_DATA="$PROJECT_DIR/build/GitHubReleaseDerivedData"
OUTPUT_DIR="${PANEGRID_OUTPUT_DIR:-$PROJECT_DIR/dist}"
SIGNING_IDENTITY="${PANEGRID_SIGNING_IDENTITY:--}"
DEVELOPMENT_TEAM_ID="${PANEGRID_DEVELOPMENT_TEAM:-}"
NOTARY_PROFILE="${PANEGRID_NOTARY_PROFILE:-}"

cd "$PROJECT_DIR"

command -v xcodegen >/dev/null
command -v xcodebuild >/dev/null

xcodegen generate --quiet

rm -rf "$BUILD_ROOT" "$DERIVED_DATA"
mkdir -p "$OUTPUT_DIR"

BUILD_ARGS=(
  -project PaneGrid.xcodeproj
  -scheme PaneGrid
  -configuration Release
  -derivedDataPath "$DERIVED_DATA"
  SYMROOT="$BUILD_ROOT"
  ARCHS="arm64 x86_64"
  ONLY_ACTIVE_ARCH=NO
  CODE_SIGN_IDENTITY="$SIGNING_IDENTITY"
  CODE_SIGN_STYLE=Manual
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
  ENABLE_APP_SANDBOX=NO
)

if [ -n "$DEVELOPMENT_TEAM_ID" ]; then
  BUILD_ARGS+=(DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM_ID")
fi

BUILD_ARGS+=(build)
xcodebuild "${BUILD_ARGS[@]}"

APP_PATH="$(find "$BUILD_ROOT" -maxdepth 4 -name PaneGrid.app -type d | head -1)"
if [ -z "$APP_PATH" ]; then
  echo "PaneGrid.app was not produced." >&2
  exit 1
fi

if [ "$SIGNING_IDENTITY" != "-" ]; then
  codesign \
    --force \
    --deep \
    --options runtime \
    --timestamp \
    --entitlements "$PROJECT_DIR/PaneGrid/Resources/PaneGrid-LocalDev.entitlements" \
    --sign "$SIGNING_IDENTITY" \
    "$APP_PATH"
fi

codesign --verify --deep --strict --verbose=2 "$APP_PATH"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_PATH/Contents/Info.plist")"
ZIP_PATH="$OUTPUT_DIR/PaneGrid-v${VERSION}-macOS.zip"
CHECKSUM_PATH="$ZIP_PATH.sha256"

package_app() {
  rm -f "$ZIP_PATH" "$CHECKSUM_PATH"
  ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"
  (
    cd "$OUTPUT_DIR"
    shasum -a 256 "$(basename "$ZIP_PATH")" > "$(basename "$CHECKSUM_PATH")"
  )
}

package_app

if [ -n "$NOTARY_PROFILE" ]; then
  SIGNING_AUTHORITY="$(codesign -dv --verbose=4 "$APP_PATH" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
  if [[ "$SIGNING_AUTHORITY" != Developer\ ID\ Application* ]]; then
    echo "PANEGRID_NOTARY_PROFILE requires a Developer ID Application signature." >&2
    exit 1
  fi

  xcrun notarytool submit "$ZIP_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$APP_PATH"
  xcrun stapler validate "$APP_PATH"
  spctl --assess --type execute --verbose=2 "$APP_PATH"
  package_app
fi

echo "Release artifact: $ZIP_PATH"
echo "Checksum: $CHECKSUM_PATH"

if [ "$SIGNING_IDENTITY" = "-" ]; then
  echo "Note: this build is ad-hoc signed and not notarized."
elif [ -z "$NOTARY_PROFILE" ]; then
  echo "Note: this build was not submitted for notarization."
fi
