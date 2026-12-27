import Foundation

/// A saved SSH connection.
struct Bookmark: Identifiable, Codable, Hashable {
    var id = UUID()
    var name = String(localized: "New Connection")
    var host = ""
    var user = ""
    var port = 22
    var group = "Main"
    /// Path to the private key (-i), optional.
    var identityFile = ""
    /// One forward per line, e.g. "L 8080:localhost:80", "R 9000:localhost:9000", "D 1080".
    var forwards = ""
    /// Additional ssh options, passed through unchanged, e.g. "-o ServerAliveInterval=30".
    var extraOptions = ""
    /// Command run after login (optional, forces -t).
    var remoteCommand = ""
    /// Assigned design; empty = global default design.
    var designID = ""
    /// Appends "; exit" so the window closes after logout.
    var closeOnExit = true
    /// Connection name as window title.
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
            // An earlier version stored a color scheme per connection.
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

    /// true if host or user starts with "-": ssh would read it as an option
    /// (e.g. "-oProxyCommand=…" runs a local command), so such connections are refused.
    var hasUnsafeTarget: Bool {
        [host, user].contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("-") }
    }

    /// The complete shell command line run in the terminal.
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
        // "--" ends the options: the target is never read as an option
        parts += ["--", shellQuote(target)]
        if !cmd.isEmpty { parts.append(shellQuote(cmd)) }
        let line = parts.joined(separator: " ")
        return closeOnExit ? line + "; exit" : line
    }
}

/// Quotes an argument for the shell if needed.
func shellQuote(_ s: String) -> String {
    let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@%+=:,./_-")
    if !s.isEmpty, s.unicodeScalars.allSatisfy({ safe.contains($0) }) { return s }
    return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
}
