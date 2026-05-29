#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$ROOT_DIR/.build/clang-module-cache}"

swift_flags=()
if [[ "${QUICKGREET_PRO_LICENSE:-0}" == "1" ]]; then
    swift_flags+=("-Xswiftc" "-DQUICKGREET_PRO_LICENSE")
fi

swift build --disable-sandbox "${swift_flags[@]}"

BIN_DIR="$(swift build --disable-sandbox "${swift_flags[@]}" --show-bin-path)"
EXECUTABLE="$BIN_DIR/QuickGreetApp"
APP_BUNDLE="$ROOT_DIR/.build/QuickGreetApp.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp -f "$EXECUTABLE" "$MACOS_DIR/QuickGreetApp"
cp -f "$ROOT_DIR/Sources/QuickGreetApp/Resources/QuickGreetIcon.icns" "$RESOURCES_DIR/QuickGreetIcon.icns"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>QuickGreetApp</string>
    <key>CFBundleIdentifier</key>
    <string>dev.quickgreet.debug</string>
    <key>CFBundleIconFile</key>
    <string>QuickGreetIcon</string>
    <key>CFBundleName</key>
    <string>QuickGreet</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
</dict>
</plist>
PLIST

open -n "$APP_BUNDLE"
