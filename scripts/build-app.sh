#!/bin/bash
# Baut ArtistSSH als arm64-Release und packt es in build/ArtistSSH.app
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

# Ad-hoc-Signatur (reicht für den eigenen Mac)
codesign --force --sign - "$APP"
echo "Fertig: $APP"
