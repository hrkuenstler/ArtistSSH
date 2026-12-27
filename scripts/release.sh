#!/bin/bash
# Builds ArtistSSH and packs it for a GitHub release:
#   build/ArtistSSH-<Version>-arm64.dmg  (+ .sha256)  disk image with drag-to-Applications window
#   build/ArtistSSH-<Version>-arm64.zip  (+ .sha256)
#   build/ArtistSSH-arm64.dmg            copy of the DMG with a fixed name, so that
#                                        releases/latest/download/ArtistSSH-arm64.dmg always works
# With --publish, a GitHub release v<Version> is created as well (needs the gh CLI).
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
ZIP="build/ArtistSSH-$VERSION-arm64.zip"
DMG="build/ArtistSSH-$VERSION-arm64.dmg"
LATEST_DMG="build/ArtistSSH-arm64.dmg"

./scripts/build-app.sh
rm -f "$ZIP" "$ZIP.sha256"
ditto -c -k --sequesterRsrc --keepParent "build/ArtistSSH.app" "$ZIP"
rm -f "$DMG.sha256"
./scripts/make-dmg.sh
for f in "$DMG" "$ZIP"; do
    (cd build && shasum -a 256 "$(basename "$f")" > "$(basename "$f").sha256")
    echo "Release file: $f"
    cat "$f.sha256"
done
cp "$DMG" "$LATEST_DMG"

if [ "${1:-}" = "--publish" ]; then
    git diff --quiet && git diff --cached --quiet || { echo "There are uncommitted changes." >&2; exit 1; }
    NOTES="docs/release-notes/$VERSION.md"
    if [ -f "$NOTES" ]; then
        NOTES_ARGS=(--notes-file "$NOTES")
    else
        NOTES_ARGS=(--notes "Apple Silicon (arm64), macOS 15 or later. See the README for installation notes.")
    fi
    gh release create "v$VERSION" "$DMG" "$DMG.sha256" "$ZIP" "$ZIP.sha256" "$LATEST_DMG" \
        --title "ArtistSSH $VERSION" "${NOTES_ARGS[@]}"
fi
