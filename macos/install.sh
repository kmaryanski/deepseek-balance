#!/bin/bash
# Builds the app, installs it to /Applications, and relaunches it from there.
# Running from /Applications matters: macOS privacy protection (TCC) covers ~/Documents,
# and system daemons such as Notification Center cannot read an app's icon from a bundle
# stored there, which makes notifications and System Settings show a generic placeholder.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="DeepSeekBalance"
DEST="/Applications/$APP_NAME.app"
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

./build.sh

pkill -x "$APP_NAME" 2>/dev/null || true
sleep 1
rm -rf "$DEST"
cp -R "build/$APP_NAME.app" "$DEST"

# Point LaunchServices at the installed copy only.
"$LSREG" -u "$PWD/build/$APP_NAME.app" >/dev/null 2>&1 || true
"$LSREG" -f "$DEST" >/dev/null 2>&1 || true

# Let the notification daemons pick up the new location and icon right away.
killall NotificationCenter 2>/dev/null || true
killall usernoted 2>/dev/null || true
killall iconservicesagent 2>/dev/null || true
sleep 2

open "$DEST"
echo "Installed and launched $DEST"
