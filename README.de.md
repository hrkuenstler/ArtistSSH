<img src="Resources/AppIcon.png" width="128" alt="ArtistSSH-Icon">

# ArtistSSH

[English](README.md) · **Deutsch**

SSH-Verbindungsmanager für macOS, nativ für Apple Silicon (arm64). Verbindungen speichern,
gruppieren und mit einem Klick öffnen, direkt in der App oder in Terminal, iTerm2 und anderen.
Nur SSH.

ArtistSSH ist an JellyfiSSH angelehnt, das es für neue Macs nicht mehr gibt (nur Intel,
läuft nur über Rosetta). Vorhandene JellyfiSSH-Bookmarks werden beim ersten Start
automatisch übernommen.

[![Für Mac herunterladen](https://img.shields.io/badge/F%C3%BCr_Mac_herunterladen-DMG-2B5876?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/hrkuenstler/ArtistSSH/releases/latest/download/ArtistSSH-arm64.dmg)

Apple Silicon · macOS 15 oder neuer · [alle Releases](https://github.com/hrkuenstler/ArtistSSH/releases)

<img src="docs/screenshot.png" width="820" alt="ArtistSSH-Hauptfenster: Verbindungen in den Gruppen Home und Work, daneben eine offene Verbindung im eingebauten Terminal">

## Funktionen

- Verwaltungsfenster beim Start, App im Dock und zusätzlich in der Menüleiste
  (bei mehreren Gruppen als Untermenüs)
- Pro Verbindung: Host, Benutzer, Port, Gruppe, Schlüsseldatei, Port-Forwards (L/R/D),
  weitere ssh-Optionen, Befehl nach Login
- Vorschau der erzeugten `ssh`-Kommandozeile mit Kopieren-Knopf
- Hosts aus `~/.ssh/config` erscheinen zusätzlich im Menü
- Import: legt aus den `Host`-Einträgen in `~/.ssh/config` Verbindungen an (HostName, User,
  Port, IdentityFile und Forwards werden übernommen, andere Optionen als `-o Key=Value`);
  vorhandene JellyfiSSH-Bookmarks lassen sich ebenfalls importieren
- Eingebautes Terminal: Verbindungen öffnen sich im Hauptfenster rechts neben der Liste. Mehrere
  Verbindungen können gleichzeitig offen sein (eine je gespeicherter Verbindung); ein grüner
  Punkt markiert offene, ein Umschalter wechselt zwischen Terminal und Einstellungen.
- Sitzungs-Logs: Ist „Sitzungen protokollieren“ an, wird jede neue Sitzung im eingebauten
  Terminal als Text in einer eigenen Datei `<Name>-<Datum>_<Uhrzeit>.log` gespeichert
- Öffnet Verbindungen alternativ in Terminal, iTerm2, Ghostty, kitty, WezTerm oder Alacritty; angeboten
  werden nur installierte Terminals. Der verwendete ssh-Client (Pfad und Version) wird angezeigt.
- Option „Bei Anmeldung starten“
- In 28 europäischen Sprachen (alle EU-Amtssprachen sowie Norwegisch, Isländisch, Ukrainisch und
  Katalanisch); richtet sich nach der Systemsprache von macOS oder der im Menü „Language“
  gewählten Sprache (gilt nach einem Neustart)

### Designs

Das Aussehen des Terminalfensters (Farben, Schrift, Fenstergröße, optionales Basisprofil)
wird über Designs festgelegt:

- Mitgeliefert und schreibgeschützt: **ArtistSSH Standard** (weiß auf schwarz, Monaco 13,
  140×40) und **Terminal-Profil** (lässt das Terminal unverändert)
- Eigene Designs entstehen als Kopie eines vorhandenen Designs oder aus einer Farbvorlage,
  mit Live-Vorschau und „Im Terminal testen“
- Im eingebauten Terminal gelten Farben und Schrift; die Größe folgt dem Fenster, fette Schrift
  hat keine eigene Farbe und Basisprofile werden nicht verwendet.
- Ein Design ist das globale Standard-Design (Stern). Jede Verbindung nutzt entweder den
  Standard oder ein fest zugeordnetes Design.

Passwörter werden bewusst nicht gespeichert, dafür SSH-Schlüssel bzw. `ssh-agent` nutzen.

## Installation

Voraussetzungen: Mac mit Apple Silicon, macOS 15 oder neuer.

1. Das [Installations-Abbild](https://github.com/hrkuenstler/ArtistSSH/releases/latest/download/ArtistSSH-arm64.dmg) herunterladen (oder `ArtistSSH-<Version>-arm64.dmg` unter
   [Releases](https://github.com/hrkuenstler/ArtistSSH/releases)) und öffnen.
2. Im Fenster das ArtistSSH-Symbol auf den Ordner „Programme“ ziehen.
   (Alternativ gibt es das ZIP `ArtistSSH-<Version>-arm64.zip`: entpacken und
   `ArtistSSH.app` nach `/Applications` verschieben.)
3. Die App ist nicht von Apple notarisiert, daher blockiert macOS sie beim ersten Start.
   Nur aus diesem Repository herunterladen und am besten vorher prüfen (siehe unten).
   Dann einmal öffnen und unter Systemeinstellungen › Datenschutz & Sicherheit auf
   „Dennoch öffnen“ klicken.

### Download prüfen

Releases werden von GitHub Actions aus dem getaggten Quellcode gebaut
([Workflow](.github/workflows/release.yml)) und mit einem signierten Herkunftsnachweis
(Build Provenance Attestation) versehen. Mit der [GitHub CLI](https://cli.github.com) lässt
sich prüfen, dass eine Datei in diesem Repository gebaut und danach nicht verändert wurde:

```sh
gh attestation verify ArtistSSH-arm64.dmg --repo hrkuenstler/ArtistSSH
```

Die App ist ad hoc mit Hardened Runtime signiert. Das verhindert, dass andere Programme
Code in sie einschleusen. Sie fragt nur nach der Erlaubnis, Terminal bzw. iTerm2 zu steuern.

## Sicherheit

- ArtistSSH speichert keine Passwörter oder Schlüssel, nur den Pfad zu einer
  Schlüsseldatei. Die Anmeldung erledigt `ssh` selbst.
- „Weitere ssh-Optionen“ und „Befehl nach Login“ werden unverändert an die Shell
  übergeben. Nur vertrauenswürdige Verbindungsdaten verwenden (z.B. keine fremde
  ssh config ungeprüft importieren).
- Host und Benutzer dürfen nicht mit `-` beginnen, damit sie nicht als ssh-Optionen
  gelesen werden.
- Im eingebauten Terminal können Server die Zwischenablage weder lesen noch beschreiben (OSC 52),
  und es werden nur Web- und Mail-Links geöffnet.
- Sitzungs-Logs sind standardmäßig aus. Sie enthalten alles, was der Server ausgibt, also evtl.
  auch Vertrauliches, und sind nur für dein Benutzerkonto lesbar. Eingaben ohne Echo, z.B.
  Passwörter, werden nicht protokolliert.
- Die einzige Netzwerkverbindung der App selbst ist die Update-Prüfung, siehe unten.

## Netzwerkverbindungen

ArtistSSH selbst verbindet sich mit genau einer Adresse:

| Adresse | Wann | Was gesendet wird |
| --- | --- | --- |
| `https://api.github.com/repos/hrkuenstler/ArtistSSH/releases/latest` | Update-Prüfung: beim Start höchstens einmal am Tag (wenn „Automatisch nach Updates suchen“ an ist) und bei „Nach Updates suchen …“ | Eine einfache HTTPS-GET-Anfrage mit dem Header `User-Agent: ArtistSSH/<Version>`. GitHub sieht wie bei jedem Webzugriff deine IP-Adresse. Keine Verbindungsdaten, keine Kennungen, keine Nutzungsstatistik. |

Außerdem:

- **Deine SSH-Server**: Beim Verbinden startet ArtistSSH `ssh` (im eingebauten oder im
  gewählten Terminal), und `ssh` verbindet sich mit dem eingetragenen Host (bzw. über `ProxyJump`/`ProxyCommand` aus deiner
  ssh config). ArtistSSH selbst baut dafür keine Netzwerkverbindung auf; das eingebaute Terminal
  zeigt nur die Ausgabe von `ssh` an.
- **Dein Browser**: „Herunterladen“ im Update-Hinweis öffnet die Release-Seite auf
  `github.com`, nur wenn du darauf klickst.
- **macOS**: Beim ersten Start prüft Gatekeeper die heruntergeladene App ggf. bei Apple. Das
  macht macOS, nicht ArtistSSH.

Es gibt keine Telemetrie, keine Analyse und keine Absturzberichte. Die einzige Verbindung
lässt sich abschalten über ArtistSSH › Automatisch nach Updates suchen.

## Aus dem Quellcode bauen

Benötigt nur die Xcode Command Line Tools (`xcode-select --install`).

```sh
make install   # baut, kopiert nach /Applications und startet
make run       # baut und startet aus build/
make dmg       # baut build/ArtistSSH-<Version>-arm64.dmg (Fenster mit Programme-Ordner)
make release   # baut DMG und ZIP lokal (+ .sha256)
scripts/release.sh --publish   # setzt Tag v<Version>; GitHub Actions baut und veröffentlicht
scripts/demo.sh   # startet die installierte App mit Beispieldaten (docs/demo), auf Englisch
make clean
swift scripts/make-icon.swift   # App-Icon neu erzeugen (Resources/AppIcon.icns)
```

Beim Bauen wird der Terminal-Emulator [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) von
GitHub geladen (Version festgelegt in `Package.resolved`).

Wer Verbindungen in Terminal oder iTerm2 öffnet, wird von macOS einmal gefragt, ob ArtistSSH sie
steuern darf.
Ghostty, kitty, WezTerm und Alacritty werden über Kommandozeilen-Optionen gestartet;
Terminal-Profile (Basis-Profil) gelten nur für Terminal und iTerm2.
Das lässt sich unter Systemeinstellungen › Datenschutz & Sicherheit › Automation ändern.

## Daten

`~/Library/Application Support/ArtistSSH/`: `bookmarks.json` (Verbindungen) und
`designs.json` (eigene Designs)

`~/Library/Logs/ArtistSSH/`: Sitzungs-Logs. Sie werden nie überschrieben oder automatisch gelöscht.
Vollbildprogramme wie vim, htop oder tmux erscheinen nur als `[full-screen program]`.

## Lokalisierung

Die Texte im Code sind englisch. Die Übersetzungen stehen in
`Resources/<sprache>.lproj/Localizable.strings` (Schlüssel = englischer Text) und
`Resources/<sprache>.lproj/InfoPlist.strings`.

Enthalten: Bulgarisch, Dänisch, Deutsch, Englisch, Estnisch, Finnisch, Französisch, Griechisch, Irisch, Isländisch, Italienisch, Katalanisch, Kroatisch, Lettisch, Litauisch, Maltesisch, Niederländisch, Norwegisch (Bokmål), Polnisch, Portugiesisch (Portugal), Rumänisch, Schwedisch, Slowakisch, Slowenisch, Spanisch, Tschechisch, Ukrainisch, Ungarisch.

Deutsch ist im Alltag geprüft, die übrigen Übersetzungen sind KI-gestützt entstanden
und können Fehler enthalten. Korrekturen sind als Issue oder Pull Request sehr willkommen.

## Hinweis zum Code

Die Command Line Tools enthalten das SwiftUI-Makro-Plugin nicht, deshalb wird `@State` nicht
verwendet. Der Ansichtszustand liegt stattdessen in kleinen `ObservableObject`-Klassen.

## Feedback

Fehler gefunden oder eine Idee? Einfach ein
[Issue](https://github.com/hrkuenstler/ArtistSSH/issues/new/choose) anlegen (Fehlermeldung
oder Wunsch). Deutsch oder Englisch ist beides in Ordnung.

## Lizenz

[MIT](LICENSE). Das eingebaute Terminal nutzt [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm)
(MIT); die Lizenz liegt der App bei.
