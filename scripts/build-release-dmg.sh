#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${VERSION:-1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BUILD_ROOT="$ROOT_DIR/.build/release-$TIMESTAMP"
DERIVED_DATA="$BUILD_ROOT/DerivedData"
STAGING_DIR="$BUILD_ROOT/dmg-root"
DIST_DIR="$ROOT_DIR/dist"
DMG_PATH="$DIST_DIR/QuickGreet-$VERSION-$BUILD_NUMBER-$TIMESTAMP.dmg"

mkdir -p "$BUILD_ROOT" "$DERIVED_DATA" "$STAGING_DIR" "$DIST_DIR"

export CLANG_MODULE_CACHE_PATH="$BUILD_ROOT/clang-module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$BUILD_ROOT/swiftpm-module-cache"
export XDG_CACHE_HOME="$BUILD_ROOT/cache"

if [[ "${QUICKGREET_ISOLATED_HOME:-1}" == "1" ]]; then
    export HOME="$BUILD_ROOT/home"
    mkdir -p "$HOME"
fi

swift_flags="${OTHER_SWIFT_FLAGS:-}"
if [[ "${QUICKGREET_PRO_LICENSE:-0}" == "1" ]]; then
    swift_flags="$swift_flags -DQUICKGREET_PRO_LICENSE"
fi

build_settings=(
    "MARKETING_VERSION=$VERSION"
    "CURRENT_PROJECT_VERSION=$BUILD_NUMBER"
    "ENABLE_CODE_COVERAGE=NO"
    "CLANG_ENABLE_CODE_COVERAGE=NO"
    "CODE_SIGNING_ALLOWED=${CODE_SIGNING_ALLOWED:-NO}"
)

if [[ -n "${swift_flags// /}" ]]; then
    build_settings+=("OTHER_SWIFT_FLAGS=$swift_flags")
fi

if [[ "${CODE_SIGNING_ALLOWED:-NO}" == "NO" ]]; then
    build_settings+=("CODE_SIGN_IDENTITY=-")
fi

xcodebuild \
    -project "$ROOT_DIR/QuickGreet/QuickGreet.xcodeproj" \
    -scheme QuickGreet \
    -configuration Release \
    -destination "generic/platform=macOS" \
    -derivedDataPath "$DERIVED_DATA" \
    "${build_settings[@]}" \
    build

APP_PATH="$DERIVED_DATA/Build/Products/Release/QuickGreet.app"
if [[ ! -d "$APP_PATH" ]]; then
    echo "Release app was not produced at: $APP_PATH" >&2
    exit 1
fi

ditto "$APP_PATH" "$STAGING_DIR/QuickGreet.app"
ln -s /Applications "$STAGING_DIR/Applications"

packaged_database="$(find "$STAGING_DIR/QuickGreet.app" \( -name "*.sqlite" -o -name "*.sqlite-shm" -o -name "*.sqlite-wal" \) -print -quit)"
if [[ -n "$packaged_database" ]]; then
    echo "Unexpected local database packaged in app: $packaged_database" >&2
    exit 1
fi

hdiutil create \
    -volname "QuickGreet" \
    -fs HFS+ \
    -format UDZO \
    -srcfolder "$STAGING_DIR" \
    "$DMG_PATH"

echo "$DMG_PATH"
