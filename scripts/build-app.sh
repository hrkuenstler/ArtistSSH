#!/bin/bash
# Baut SSH Manager als arm64-Release und packt es in build/SSH Manager.app
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/SSH Manager.app"
swift build -c release --arch arm64
BIN_DIR=$(swift build -c release --arch arm64 --show-bin-path)

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/SSHManager" "$APP/Contents/MacOS/SSHManager"
cp Resources/Info.plist "$APP/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"

# Ad-hoc-Signatur (reicht für den eigenen Mac)
codesign --force --sign - "$APP"
echo "Fertig: $APP"
