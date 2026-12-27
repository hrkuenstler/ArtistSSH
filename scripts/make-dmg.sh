#!/bin/bash
# Packs build/ArtistSSH.app into a disk image:
#   build/ArtistSSH-<Version>-arm64.dmg
# Opening it shows a window with the app and a link to Applications to drag it onto, plus a
# link that opens System Settings › Privacy & Security ("Open Anyway" on first launch).
# That link points to the system's Security.prefPane: opening a prefPane shows its pane in
# System Settings. (A .webloc with an x-apple.systempreferences URL cannot be opened by Finder,
# and a script would be blocked by Gatekeeper like the app.)
# The window layout is set via Finder (macOS may ask once to allow controlling Finder).
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/ArtistSSH.app"
[ -d "$APP" ] || { echo "$APP is missing, run scripts/build-app.sh first." >&2; exit 1; }

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
VOL="ArtistSSH $VERSION"
DMG="build/ArtistSSH-$VERSION-arm64.dmg"
RW="build/ArtistSSH-rw.dmg"

# An image with the same name that is still mounted would confuse Finder
[ -d "/Volumes/$VOL" ] && hdiutil detach "/Volumes/$VOL" -force -quiet

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
LINK="Privacy & Security"
ln -s /System/Library/PreferencePanes/Security.prefPane "$STAGE/$LINK"
mkdir "$STAGE/.background"
swift scripts/make-dmg-background.swift "$STAGE/.background"
tiffutil -cathidpicheck "$STAGE/.background/background.png" "$STAGE/.background/background@2x.png" \
    -out "$STAGE/.background/background.tiff" 2>/dev/null
rm "$STAGE/.background/"background*.png

rm -f "$RW" "$DMG"
hdiutil create -quiet -srcfolder "$STAGE" -volname "$VOL" -fs HFS+ -format UDRW -ov "$RW"
DEV=$(hdiutil attach -readwrite -noverify -noautoopen "$RW" | awk '/Apple_HFS/ {print $1}')
trap 'hdiutil detach "$DEV" -force -quiet 2>/dev/null || true; rm -rf "$STAGE"' EXIT

# Window: 660×500 content, no toolbar, icons at the positions drawn in the background
osascript <<EOF
tell application "Finder"
    tell disk "$VOL"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {200, 120, 860, 648}
        set opts to icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 128
        set text size of opts to 13
        set background picture of opts to file ".background:background.tiff"
        set position of item "ArtistSSH.app" of container window to {165, 140}
        set position of item "Applications" of container window to {495, 140}
        set position of item "$LINK" of container window to {150, 385}
        update without registering applications
        delay 1
        close
    end tell
end tell
EOF

# Volume icon (only after the Finder step: Finder removes it while setting up the window)
cp Resources/AppIcon.icns "/Volumes/$VOL/.VolumeIcon.icns"
if xcrun -f SetFile >/dev/null 2>&1; then
    xcrun SetFile -a C "/Volumes/$VOL"
fi
rm -rf "/Volumes/$VOL/.fseventsd"
sync
hdiutil detach "$DEV" -quiet
trap 'rm -rf "$STAGE"' EXIT
hdiutil convert "$RW" -quiet -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -f "$RW"
echo "Disk image: $DMG"
