# SSH Manager

Kleiner SSH-Verbindungsmanager für die macOS-Menüleiste, nativ für Apple Silicon (arm64).
Gedacht als Ersatz für JellyfiSSH: Verbindungen speichern, gruppieren und mit einem Klick
in Terminal oder iTerm2 öffnen. Nur SSH.

## Funktionen

- Beim Start öffnet sich das Verwaltungsfenster, die App erscheint im Dock
- Menüleisten-Icon mit allen Verbindungen, bei mehreren Gruppen als Untermenüs
- Verwaltungsfenster (⌘,) zum Anlegen, Bearbeiten, Duplizieren und Löschen
- Pro Verbindung: Host, Benutzer, Port, Gruppe, Schlüsseldatei, Port-Forwards (L/R/D),
  weitere ssh-Optionen, Befehl nach Login, Terminal-Profil
- Terminalfenster wie bei JellyfiSSH: Farbschema, Größe (Standard 140×40), Schrift
  (Standard Monaco 13), Verbindungsname als Titel, Fenster schließt nach dem Logout
- Vorschau der erzeugten `ssh`-Kommandozeile mit Kopieren-Knopf
- Hosts aus `~/.ssh/config` erscheinen zusätzlich im Menü
- Import der JellyfiSSH-Bookmarks (beim ersten Start automatisch, später über die Toolbar)
- Auswahl Terminal oder iTerm, Option „Bei Anmeldung starten“

Passwörter werden bewusst nicht gespeichert, dafür SSH-Schlüssel bzw. `ssh-agent` nutzen.

## Bauen und installieren

Benötigt nur die Xcode Command Line Tools (`xcode-select --install`).

```sh
make install   # baut, kopiert nach /Applications und startet
make run       # baut und startet aus build/
make clean
swift scripts/make-icon.swift   # App-Icon neu erzeugen (Resources/AppIcon.icns)
```

Beim ersten Verbinden fragt macOS, ob SSH Manager Terminal bzw. iTerm steuern darf.
Das lässt sich unter Systemeinstellungen › Datenschutz & Sicherheit › Automation ändern.

## Daten

`~/Library/Application Support/SSHManager/bookmarks.json`

## Hinweis zum Code

Die Command Line Tools enthalten das SwiftUI-Makro-Plugin nicht, deshalb wird `@State` nicht
verwendet. Der Ansichtszustand liegt stattdessen in kleinen `ObservableObject`-Klassen.
