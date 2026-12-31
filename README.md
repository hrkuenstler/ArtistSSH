<img src="Resources/AppIcon.png" width="128" alt="ArtistSSH icon">

# ArtistSSH

**English** · [Deutsch](README.de.md)

SSH connection manager for macOS, native on Apple Silicon (arm64). Save and group your
connections and open them with a single click, right in the app or in Terminal, iTerm2 and
others. SSH only.

ArtistSSH is inspired by JellyfiSSH, which is no longer available for new Macs (Intel only,
runs only under Rosetta). Existing JellyfiSSH bookmarks are imported automatically on first
launch.

[![Download for Mac](https://img.shields.io/badge/Download_for_Mac-DMG-2B5876?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/hrkuenstler/ArtistSSH/releases/latest/download/ArtistSSH-arm64.dmg)

Apple Silicon · macOS 15 or later · [all releases](https://github.com/hrkuenstler/ArtistSSH/releases)

<img src="docs/screenshot.png" width="820" alt="ArtistSSH main window: connections grouped into Home and Work, with an open connection in the built-in terminal">

## Features

- Management window on launch, app in the Dock and additionally in the menu bar
  (groups appear as submenus when there is more than one)
- Per connection: host, user, port, group, key file, port forwards (L/R/D),
  additional ssh options, command after login
- Preview of the generated `ssh` command line with a copy button
- Hosts from `~/.ssh/config` are listed in the menu as well
- Import: create connections from the `Host` entries in `~/.ssh/config` (HostName, User,
  Port, IdentityFile and forwards are taken over, other options become `-o Key=Value`);
  existing JellyfiSSH bookmarks can be imported as well
- Built-in terminal: connections open in the main window, to the right of the list. Several
  connections can stay open at once (one per saved connection); a green dot marks the open
  ones, and a switch toggles between terminal and settings.
- Session logs: with "Log sessions" on, every new session in the built-in terminal is saved as
  text to its own file `<name>-<date>_<time>.log`
- Alternatively opens connections in Terminal, iTerm2, Ghostty, kitty, WezTerm or Alacritty; only
  installed terminals are offered. The ssh client in use (path and version) is shown.
- Option "Launch at login"
- Available in 28 European languages (all official EU languages plus Norwegian, Icelandic,
  Ukrainian and Catalan); follows the macOS system language or the language chosen in the
  Language menu (applies after a restart)

### Designs

The look of the terminal window (colors, font, window size, optional base profile) is
defined by designs:

- Built-in and read-only: **ArtistSSH Default** (white on black, Monaco 13, 140×40) and
  **Terminal Profile** (leaves the terminal unchanged)
- Custom designs are created as a copy of an existing design or from a color template,
  with a live preview and "Test in Terminal"
- In the built-in terminal, colors and font apply; the size follows the window, bold text has no
  color of its own and base profiles are not used.
- One design is the global default (star). Each connection either uses the default or a
  design assigned to it.

Passwords are deliberately not stored; use SSH keys or `ssh-agent` instead.

## Installation

Requirements: Mac with Apple Silicon, macOS 15 or later.

1. Download the [disk image](https://github.com/hrkuenstler/ArtistSSH/releases/latest/download/ArtistSSH-arm64.dmg) (or `ArtistSSH-<version>-arm64.dmg` from
   [Releases](https://github.com/hrkuenstler/ArtistSSH/releases)) and open it.
2. In the window that opens, drag the ArtistSSH icon onto the Applications folder.
   (A ZIP `ArtistSSH-<version>-arm64.zip` is available too: unzip it and move
   `ArtistSSH.app` to `/Applications`.)
3. The app is not notarized by Apple, so macOS blocks it on first launch. Only download it
   from this repository and, ideally, verify it first (see below). Then open it once, go to
   System Settings › Privacy & Security and click "Open Anyway".

### Verify the download

Releases are built by GitHub Actions from the tagged source code
([workflow](.github/workflows/release.yml)) and come with a signed build provenance
attestation. With the [GitHub CLI](https://cli.github.com) you can check that a file was
built in this repository and not changed afterwards:

```sh
gh attestation verify ArtistSSH-arm64.dmg --repo hrkuenstler/ArtistSSH
```

The app is signed ad hoc with the hardened runtime, which prevents other programs from
injecting code into it. It only asks for permission to control Terminal or iTerm2.

## Security

- ArtistSSH stores no passwords or keys, only the path to a key file. Authentication is
  done by `ssh` itself.
- "Additional ssh options" and "Command after login" are passed to the shell unchanged.
  Only use connection data you trust (e.g. do not import someone else's ssh config
  unchecked).
- Host and user must not start with `-`, so they cannot be read as ssh options.
- In the built-in terminal, servers can neither read nor write the clipboard (OSC 52), and only
  web and mail links are opened.
- Session logs are off by default. They contain everything the server prints, possibly including
  confidential data, and are readable only by your user account. Input that is not echoed, such
  as passwords, is not logged.
- The only network connection of the app itself is the update check, see below.

## Network connections

ArtistSSH itself connects to exactly one address:

| Address | When | What is sent |
| --- | --- | --- |
| `https://api.github.com/repos/hrkuenstler/ArtistSSH/releases/latest` | Update check: at launch at most once a day (if "Check for Updates Automatically" is on) and when you choose "Check for Updates…" | A plain HTTPS GET request with the header `User-Agent: ArtistSSH/<version>`. GitHub sees your IP address, as with any web request. No connection data, no identifiers, no usage statistics. |

Besides that:

- **Your SSH servers**: when you connect, ArtistSSH starts `ssh` (in the built-in or your chosen
  terminal), and `ssh` connects to the host you entered (or what `ProxyJump`/`ProxyCommand` in your ssh config
  says). ArtistSSH itself makes no network connection for this; the built-in terminal only
  displays the output of `ssh`.
- **Your browser**: "Download" in the update message opens the release page on
  `github.com`, only when you click it.
- **macOS**: on first launch, Gatekeeper may check the downloaded app with Apple. This is done
  by macOS, not by ArtistSSH.

There is no telemetry, no analytics and no crash reporting. To turn off the only connection,
uncheck ArtistSSH › Check for Updates Automatically.

## Build from source

Only the Xcode Command Line Tools are required (`xcode-select --install`).

```sh
make install   # builds, copies to /Applications and launches
make run       # builds and launches from build/
make dmg       # builds build/ArtistSSH-<version>-arm64.dmg (window with Applications folder)
make release   # builds the DMG and ZIP locally (+ .sha256)
scripts/release.sh --publish   # tags v<version>; GitHub Actions builds and publishes
scripts/demo.sh   # launches the installed app with sample data (docs/demo), in English
make clean
swift scripts/make-icon.swift   # regenerate the app icon (Resources/AppIcon.icns)
```

The build downloads the terminal emulator [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm)
from GitHub (version pinned in `Package.resolved`).

If you open connections in Terminal or iTerm2, macOS asks once whether ArtistSSH may control them.
Ghostty, kitty, WezTerm and Alacritty are started via command-line options; Terminal
profiles (base profile) only apply to Terminal and iTerm2.
You can change this under System Settings › Privacy & Security › Automation.

## Data

`~/Library/Application Support/ArtistSSH/`: `bookmarks.json` (connections) and
`designs.json` (custom designs)

`~/Library/Logs/ArtistSSH/`: session logs. They are never overwritten or deleted automatically.
Full-screen programs such as vim, htop or tmux only appear as `[full-screen program]`.

## Localization

Source strings in the code are English. Translations live in
`Resources/<language>.lproj/Localizable.strings` (key = English text) and
`Resources/<language>.lproj/InfoPlist.strings`.

Included: Bulgarian, Catalan, Croatian, Czech, Danish, Dutch, English, Estonian, Finnish, French, German, Greek, Hungarian, Icelandic, Irish, Italian, Latvian, Lithuanian, Maltese, Norwegian (Bokmål), Polish, Portuguese (Portugal), Romanian, Slovak, Slovenian, Spanish, Swedish, Ukrainian.

German has been checked in daily use; the other translations were created with AI
assistance and may contain mistakes. Corrections are very welcome as an issue or pull request.

## Note on the code

The Command Line Tools do not ship the SwiftUI macro plugin, so `@State` is not used.
View state lives in small `ObservableObject` classes instead.

## Feedback

Found a bug or have an idea? Open an
[issue](https://github.com/hrkuenstler/ArtistSSH/issues/new/choose) (bug report or feature
request). English or German is fine.

## License

[MIT](LICENSE). The built-in terminal uses [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm)
(MIT); its license is included in the app.
