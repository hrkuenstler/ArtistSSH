import Foundation

/// Eine gespeicherte SSH-Verbindung.
struct Bookmark: Identifiable, Codable, Hashable {
    var id = UUID()
    var name = "Neue Verbindung"
    var host = ""
    var user = ""
    var port = 22
    var group = "Main"
    /// Pfad zum privaten Schlüssel (-i), optional.
    var identityFile = ""
    /// Ein Forward pro Zeile, z.B. "L 8080:localhost:80", "R 9000:localhost:9000", "D 1080".
    var forwards = ""
    /// Zusätzliche ssh-Optionen, unverändert übernommen, z.B. "-A -o ServerAliveInterval=30".
    var extraOptions = ""
    /// Befehl, der nach dem Login ausgeführt wird (optional, erzwingt -t).
    var remoteCommand = ""
    /// Name eines Terminal-/iTerm-Profils (optional).
    var terminalProfile = ""

    // Darstellung des Terminalfensters (wie bei JellyfiSSH)
    var theme = TerminalTheme.black
    var columns = 140
    var rows = 40
    var fontName = "Monaco"
    var fontSize = 13
    /// Hängt "; exit" an, damit das Fenster nach dem Logout schließt.
    var closeOnExit = true
    /// Verbindungsname als Fenstertitel.
    var titleFromName = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Bookmark()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        host = try c.decodeIfPresent(String.self, forKey: .host) ?? ""
        user = try c.decodeIfPresent(String.self, forKey: .user) ?? ""
        port = try c.decodeIfPresent(Int.self, forKey: .port) ?? 22
        group = try c.decodeIfPresent(String.self, forKey: .group) ?? d.group
        identityFile = try c.decodeIfPresent(String.self, forKey: .identityFile) ?? ""
        forwards = try c.decodeIfPresent(String.self, forKey: .forwards) ?? ""
        extraOptions = try c.decodeIfPresent(String.self, forKey: .extraOptions) ?? ""
        remoteCommand = try c.decodeIfPresent(String.self, forKey: .remoteCommand) ?? ""
        terminalProfile = try c.decodeIfPresent(String.self, forKey: .terminalProfile) ?? ""
        theme = (try? c.decodeIfPresent(TerminalTheme.self, forKey: .theme)) ?? d.theme
        columns = try c.decodeIfPresent(Int.self, forKey: .columns) ?? d.columns
        rows = try c.decodeIfPresent(Int.self, forKey: .rows) ?? d.rows
        fontName = try c.decodeIfPresent(String.self, forKey: .fontName) ?? d.fontName
        fontSize = try c.decodeIfPresent(Int.self, forKey: .fontSize) ?? d.fontSize
        closeOnExit = try c.decodeIfPresent(Bool.self, forKey: .closeOnExit) ?? d.closeOnExit
        titleFromName = try c.decodeIfPresent(Bool.self, forKey: .titleFromName) ?? d.titleFromName
    }

    var target: String {
        let h = host.trimmingCharacters(in: .whitespaces)
        let u = user.trimmingCharacters(in: .whitespaces)
        return u.isEmpty ? h : "\(u)@\(h)"
    }

    /// Die komplette Shell-Kommandozeile, die im Terminal ausgeführt wird.
    var commandLine: String {
        var parts = ["ssh"]
        if port != 22 { parts += ["-p", String(port)] }
        let key = identityFile.trimmingCharacters(in: .whitespaces)
        if !key.isEmpty { parts += ["-i", shellQuote((key as NSString).expandingTildeInPath)] }
        for line in forwards.split(whereSeparator: \.isNewline) {
            let tokens = line.split(separator: " ", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard tokens.count == 2, !tokens[1].isEmpty else { continue }
            switch tokens[0].uppercased() {
            case "L", "-L": parts += ["-L", shellQuote(tokens[1])]
            case "R", "-R": parts += ["-R", shellQuote(tokens[1])]
            case "D", "-D": parts += ["-D", shellQuote(tokens[1])]
            default: continue
            }
        }
        let extra = extraOptions.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty { parts.append(extra) }
        let cmd = remoteCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cmd.isEmpty { parts.append("-t") }
        parts.append(shellQuote(target))
        if !cmd.isEmpty { parts.append(shellQuote(cmd)) }
        let line = parts.joined(separator: " ")
        return closeOnExit ? line + "; exit" : line
    }

    var appearance: TerminalAppearance {
        TerminalAppearance(profile: terminalProfile, theme: theme, columns: columns, rows: rows,
                           fontName: fontName, fontSize: fontSize,
                           title: titleFromName ? name : "")
    }
}

/// Farbschemata für das Terminalfenster.
enum TerminalTheme: String, Codable, CaseIterable, Identifiable {
    case standard, black, homebrew, ocean, grass, light, novel
    var id: String { rawValue }

    var label: String {
        switch self {
        case .standard: "Standard (Terminal-Profil)"
        case .black: "Weiß auf Schwarz"
        case .homebrew: "Grün auf Schwarz"
        case .ocean: "Ozean (blau)"
        case .grass: "Gras (grün)"
        case .light: "Schwarz auf Weiß"
        case .novel: "Novel (beige)"
        }
    }

    /// Hintergrund, Text, fette Schrift, Cursor als 0xRRGGBB; nil = Profil unverändert lassen.
    var colors: (background: UInt32, text: UInt32, bold: UInt32, cursor: UInt32)? {
        switch self {
        case .standard: nil
        case .black: (0x000000, 0xF2F2F2, 0xFFFFFF, 0xBFBFBF)
        case .homebrew: (0x000000, 0x28FE14, 0x28FE14, 0x38FE27)
        case .ocean: (0x224FBC, 0xFFFFFF, 0xFFFFFF, 0x7F7F7F)
        case .grass: (0x13773D, 0xFFF0A5, 0xFFB03B, 0x8E2800)
        case .light: (0xFFFFFF, 0x000000, 0x000000, 0x7F7F7F)
        case .novel: (0xDFDBC3, 0x3B2322, 0x3B2322, 0x3A2322)
        }
    }
}

struct TerminalAppearance {
    var profile = ""
    var theme = TerminalTheme.standard
    var columns = 0
    var rows = 0
    var fontName = ""
    var fontSize = 0
    var title = ""
}

/// Quotet ein Argument für die Shell, wenn nötig.
func shellQuote(_ s: String) -> String {
    let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@%+=:,./_-")
    if !s.isEmpty, s.unicodeScalars.allSatisfy({ safe.contains($0) }) { return s }
    return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
}
