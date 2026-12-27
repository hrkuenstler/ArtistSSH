#!/bin/bash
# Startet ArtistSSH mit den Beispieldaten aus docs/demo in einem temporären Datenordner,
# z.B. für Screenshots. Die eigenen Daten und Einstellungen bleiben unberührt.
#   scripts/demo.sh            englische Oberfläche
#   scripts/demo.sh de         deutsche Oberfläche
set -euo pipefail
cd "$(dirname "$0")/.."

LANG_CODE="${1:-en}"
APP="${ARTISTSSH_APP:-/Applications/ArtistSSH.app}"
DIR=$(mktemp -d -t artistssh-demo)
cp docs/demo/*.json "$DIR/"

osascript -e 'quit app "ArtistSSH"' 2>/dev/null || true
sleep 1
open -n -a "$APP" --args --data-dir "$DIR" -AppleLanguages "($LANG_CODE)"
echo "Demo läuft mit Daten aus $DIR. Beenden mit ⌘Q, danach ArtistSSH normal starten."
