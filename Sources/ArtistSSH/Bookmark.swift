import Foundation

/// Eine gespeicherte SSH-Verbindung.
struct Bookmark: Identifiable, Codable, Hashable {
    var id = UUID()
    var name = String(localized: "New Connection")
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
    /// Zugeordnetes Design; leer = globales Standard-Design.
    var designID = ""
    /// Hängt "; exit" an, damit das Fenster nach dem Logout schließt.
    var closeOnExit = true
    /// Verbindungsname als Fenstertitel.
    var titleFromName = true

    init() {}

    private enum LegacyKeys: String, CodingKey { case theme }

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
        closeOnExit = try c.decodeIfPresent(Bool.self, forKey: .closeOnExit) ?? d.closeOnExit
        titleFromName = try c.decodeIfPresent(Bool.self, forKey: .titleFromName) ?? d.titleFromName
        if let design = try c.decodeIfPresent(String.self, forKey: .designID) {
            designID = design
        } else {
            // Vorversion speicherte ein Farbschema pro Verbindung.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let theme = (try? legacy.decodeIfPresent(String.self, forKey: .theme)) ?? nil
            designID = theme == "standard" ? TerminalDesign.profileID : ""
        }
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
}

/// Quotet ein Argument für die Shell, wenn nötig.
func shellQuote(_ s: String) -> String {
    let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@%+=:,./_-")
    if !s.isEmpty, s.unicodeScalars.allSatisfy({ safe.contains($0) }) { return s }
    return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
}
