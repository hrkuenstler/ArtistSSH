#!/bin/bash
# Launches ArtistSSH with the sample data from docs/demo in a temporary data folder,
# e.g. for screenshots. Your own data and settings stay untouched.
#   scripts/demo.sh            English UI
#   scripts/demo.sh de         German UI
set -euo pipefail
cd "$(dirname "$0")/.."

LANG_CODE="${1:-en}"
APP="${ARTISTSSH_APP:-/Applications/ArtistSSH.app}"
DIR=$(mktemp -d -t artistssh-demo)
cp docs/demo/*.json "$DIR/"

osascript -e 'quit app "ArtistSSH"' 2>/dev/null || true
sleep 1
open -n -a "$APP" --args --data-dir "$DIR" -AppleLanguages "($LANG_CODE)"
echo "Demo running with data from $DIR. Quit with ⌘Q, then launch ArtistSSH normally."
