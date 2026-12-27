#!/bin/bash
# Baut ArtistSSH und packt es als ZIP für ein GitHub-Release:
#   build/ArtistSSH-<Version>-arm64.zip  (+ .sha256)
# Mit --publish wird zusätzlich ein GitHub-Release v<Version> angelegt (gh CLI nötig).
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
ZIP="build/ArtistSSH-$VERSION-arm64.zip"

./scripts/build-app.sh
rm -f "$ZIP" "$ZIP.sha256"
ditto -c -k --sequesterRsrc --keepParent "build/ArtistSSH.app" "$ZIP"
(cd build && shasum -a 256 "$(basename "$ZIP")" > "$(basename "$ZIP").sha256")
echo "Release-Datei: $ZIP"
cat "$ZIP.sha256"

if [ "${1:-}" = "--publish" ]; then
    git diff --quiet && git diff --cached --quiet || { echo "Es gibt nicht committete Änderungen." >&2; exit 1; }
    NOTES="docs/release-notes/$VERSION.md"
    if [ -f "$NOTES" ]; then
        NOTES_ARGS=(--notes-file "$NOTES")
    else
        NOTES_ARGS=(--notes "Apple Silicon (arm64), macOS 15 or later. See the README for installation notes.")
    fi
    gh release create "v$VERSION" "$ZIP" "$ZIP.sha256" \
        --title "ArtistSSH $VERSION" "${NOTES_ARGS[@]}"
fi
