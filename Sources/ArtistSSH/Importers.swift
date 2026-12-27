import Foundation

/// Liest Bookmarks aus der Bookmark-Datei der Vorgänger-App (Plist-Format).
/// Das Format ist ein Plist-Array von Arrays; relevante Indizes:
/// 0 Name, 1 Host, 2 User, 15 Port, 28 Gruppe, 30 Port-Forwards.
enum LegacyImporter {
    static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/JellyfiSSH/JellyfiSSH_Bookmarks.xml")
    }

    static var isAvailable: Bool { FileManager.default.fileExists(atPath: defaultURL.path) }

    enum ImportError: LocalizedError {
        case unreadable
        var errorDescription: String? { String(localized: "The existing bookmarks could not be read.") }
    }

    static func load(from url: URL = defaultURL) throws -> [Bookmark] {
        let data = try Data(contentsOf: url)
        guard let rows = try PropertyListSerialization.propertyList(from: data, format: nil) as? [[Any]] else {
            throw ImportError.unreadable
        }
        return rows.compactMap { row in
            func str(_ i: Int) -> String { i < row.count ? (row[i] as? String ?? "") : "" }
            let host = str(1)
            guard !host.isEmpty else { return nil }
            var b = Bookmark()
            b.name = str(0).isEmpty ? host : str(0)
            b.host = host
            b.user = str(2)
            b.port = Int(str(15)) ?? 22
            b.group = str(28).isEmpty ? "Main" : str(28)
            // Farbschema 0 = Terminal-Profil, sonst das Standard-Design (ArtistSSH Standard)
            b.designID = (Int(str(14)) ?? 0) == 0 ? TerminalDesign.profileID : ""
            if row.count > 30, let fwds = row[30] as? [[String]] {
                b.forwards = fwds.compactMap { f -> String? in
                    guard f.count >= 3, !f[0].isEmpty, !f[1].isEmpty, !f[2].isEmpty else { return nil }
                    return "L \(f[0]):\(f[1]):\(f[2])"
                }.joined(separator: "\n")
            }
            return b
        }
    }
}

/// Liefert die Host-Aliase aus ~/.ssh/config (ohne Wildcards).
enum SSHConfig {
    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh/config")
    }

    static var isAvailable: Bool { FileManager.default.fileExists(atPath: url.path) }

    /// Legt pro Host-Eintrag (ohne Wildcards) eine Verbindung an. HostName, User, Port,
    /// IdentityFile und Forwards werden übernommen, alle anderen Optionen als "-o Key=Value".
    /// Globale Optionen vor dem ersten Host sowie Match-Blöcke werden ignoriert.
    static func bookmarks() -> [Bookmark] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        var result: [Bookmark] = []
        var current: [Bookmark] = []   // ein Host-Block kann mehrere Aliase haben
        var options: [(String, String)] = []
        var inMatch = false

        func flush() {
            for var b in current {
                var extra: [String] = []
                var forwards: [String] = []
                for (key, value) in options {
                    switch key.lowercased() {
                    case "hostname": b.host = value
                    case "user": b.user = value
                    case "port": b.port = Int(value) ?? b.port
                    case "identityfile": if b.identityFile.isEmpty { b.identityFile = value }
                    case "localforward": forwards.append("L " + value.split(separator: " ").joined(separator: ":"))
                    case "remoteforward": forwards.append("R " + value.split(separator: " ").joined(separator: ":"))
                    case "dynamicforward": forwards.append("D " + value)
                    default: extra.append("-o " + shellQuote("\(key)=\(value)"))
                    }
                }
                b.forwards = forwards.joined(separator: "\n")
                b.extraOptions = extra.joined(separator: " ")
                result.append(b)
            }
            current = []
            options = []
        }

        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            guard let sep = line.firstIndex(where: { $0 == " " || $0 == "\t" || $0 == "=" }) else { continue }
            let key = String(line[..<sep])
            var value = line[line.index(after: sep)...]
                .trimmingCharacters(in: CharacterSet(charactersIn: " \t="))
            if value.hasPrefix("\""), value.hasSuffix("\""), value.count >= 2 {
                value = String(value.dropFirst().dropLast())
            }
            switch key.lowercased() {
            case "host":
                flush()
                inMatch = false
                current = value.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
                    .filter { !$0.contains(where: { "*?!".contains($0) }) }
                    .map { alias in
                        var b = Bookmark()
                        b.name = alias
                        b.host = alias
                        b.group = "ssh config"
                        return b
                    }
            case "match":
                flush()
                inMatch = true
            default:
                if !inMatch && !current.isEmpty { options.append((key, value)) }
            }
        }
        flush()
        return result
    }

    static func hosts() -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        var result: [String] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let tokens = line.trimmingCharacters(in: .whitespaces)
                .split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "=" })
                .map(String.init)
            guard tokens.count >= 2, tokens[0].lowercased() == "host" else { continue }
            for alias in tokens.dropFirst() where !alias.contains(where: { "*?!".contains($0) }) {
                if !result.contains(alias) { result.append(alias) }
            }
        }
        return result
    }
}
