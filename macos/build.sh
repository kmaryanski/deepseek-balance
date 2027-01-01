#!/bin/bash
# Assembles build/DeepSeekBalance.app from the Swift package and Resources/.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="DeepSeekBalance"
BUILD_DIR="build"
APP="$BUILD_DIR/$APP_NAME.app"

echo "==> Building $APP_NAME (release)"
swift build -c release --product "$APP_NAME"
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN="$BIN_DIR/$APP_NAME"
if [ ! -x "$BIN" ]; then
    echo "error: executable not found at $BIN" >&2
    exit 1
fi

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R Resources/Assets "$APP/Contents/Resources/Assets"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
else
    echo "warning: missing Resources/AppIcon.icns (run scripts/make_app_icon.swift; notifications will show no app icon)" >&2
fi

for required in MenuBarTemplate.png MenuBarAlert.png WhaleBrand.png; do
    if [ ! -f "$APP/Contents/Resources/Assets/$required" ]; then
        echo "warning: missing asset $required (run scripts/make_icons.swift; SF Symbol fallback will be used)" >&2
    fi
done

echo "==> Signing (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP" >/dev/null

echo "Built $APP"
