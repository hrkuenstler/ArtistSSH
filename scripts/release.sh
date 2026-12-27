#!/bin/bash
# Builds ArtistSSH and packs it for a GitHub release:
#   build/ArtistSSH-<Version>-arm64.dmg  (+ .sha256)  disk image with drag-to-Applications window
#   build/ArtistSSH-<Version>-arm64.zip  (+ .sha256)
#   build/ArtistSSH-arm64.dmg            copy of the DMG with a fixed name, so that
#                                        releases/latest/download/ArtistSSH-arm64.dmg always works
#
#   scripts/release.sh            build only (local test)
#   scripts/release.sh --publish  tag v<Version> and push the tag; the GitHub Actions workflow
#                                 .github/workflows/release.yml then builds, attests and publishes
#   scripts/release.sh --upload   used by the workflow: create the GitHub release with the files
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
TAG="v$VERSION"
ZIP="build/ArtistSSH-$VERSION-arm64.zip"
DMG="build/ArtistSSH-$VERSION-arm64.dmg"
LATEST_DMG="build/ArtistSSH-arm64.dmg"
NOTES="docs/release-notes/$VERSION.md"

case "${1:-}" in
--publish)
    git diff --quiet && git diff --cached --quiet || { echo "There are uncommitted changes." >&2; exit 1; }
    [ -f "$NOTES" ] || { echo "Release notes $NOTES are missing." >&2; exit 1; }
    git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && { echo "Tag $TAG already exists." >&2; exit 1; }
    git push -q
    git tag -a "$TAG" -m "ArtistSSH $VERSION"
    git push -q origin "$TAG"
    echo "Tag $TAG pushed. The release is built and published by GitHub Actions:"
    echo "https://github.com/hrkuenstler/ArtistSSH/actions/workflows/release.yml"
    exit 0
    ;;
--upload)
    [ "${GITHUB_REF_NAME:-$TAG}" = "$TAG" ] || { echo "Tag ${GITHUB_REF_NAME} does not match version $VERSION." >&2; exit 1; }
    if [ -f "$NOTES" ]; then
        NOTES_ARGS=(--notes-file "$NOTES")
    else
        NOTES_ARGS=(--notes "Apple Silicon (arm64), macOS 15 or later. See the README for installation notes.")
    fi
    gh release create "$TAG" "$DMG" "$DMG.sha256" "$ZIP" "$ZIP.sha256" "$LATEST_DMG" \
        --verify-tag --title "ArtistSSH $VERSION" "${NOTES_ARGS[@]}"
    exit 0
    ;;
"") ;;
*) echo "Unknown option: $1" >&2; exit 1 ;;
esac

./scripts/build-app.sh
rm -f "$ZIP" "$ZIP.sha256" "$DMG.sha256" "$LATEST_DMG"
ditto -c -k --sequesterRsrc --keepParent "build/ArtistSSH.app" "$ZIP"
./scripts/make-dmg.sh
for f in "$DMG" "$ZIP"; do
    (cd build && shasum -a 256 "$(basename "$f")" > "$(basename "$f").sha256")
    echo "Release file: $f"
    cat "$f.sha256"
done
cp "$DMG" "$LATEST_DMG"
