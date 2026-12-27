#!/bin/bash
# Builds ArtistSSH as an arm64 release and packs it into build/ArtistSSH.app
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/ArtistSSH.app"
swift build -c release --arch arm64
BIN_DIR=$(swift build -c release --arch arm64 --show-bin-path)

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/ArtistSSH" "$APP/Contents/MacOS/ArtistSSH"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"

# Ad-hoc signature with hardened runtime: blocks code injection (e.g. DYLD_INSERT_LIBRARIES)
# into the app, which is allowed to control Terminal. Apple Events are allowed via entitlement.
codesign --force --options runtime --entitlements Resources/ArtistSSH.entitlements --sign - "$APP"
echo "Done: $APP"
