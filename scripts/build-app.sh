#!/bin/bash
# Builds ArtistSSH as an arm64 release and packs it into build/ArtistSSH.app
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/ArtistSSH.app"
# Native build system: the newer default one compiles SwiftTerm's Metal shaders (unused here), which
# needs a full Xcode. Can be dropped with SwiftTerm 2, which no longer compiles them at build time.
BUILD=(swift build -c release --arch arm64 --build-system native --product ArtistSSH)
"${BUILD[@]}"
BIN_DIR=$("${BUILD[@]}" --show-bin-path)

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/ArtistSSH" "$APP/Contents/MacOS/ArtistSSH"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
# License of the bundled terminal emulator
cp .build/checkouts/SwiftTerm/LICENSE "$APP/Contents/Resources/SwiftTerm-LICENSE.txt"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"

# Ad-hoc signature with hardened runtime: blocks code injection (e.g. DYLD_INSERT_LIBRARIES)
# into the app, which is allowed to control Terminal. Apple Events are allowed via entitlement.
codesign --force --options runtime --entitlements Resources/ArtistSSH.entitlements --sign - "$APP"
echo "Done: $APP"
