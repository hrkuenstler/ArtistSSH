import Foundation

/// Liest ~/Library/Application Support/JellyfiSSH/JellyfiSSH_Bookmarks.xml.
/// Das Format ist ein Plist-Array von Arrays; relevante Indizes:
/// 0 Name, 1 Host, 2 User, 15 Port, 28 Gruppe, 30 Port-Forwards.
enum JellyfiSSHImporter {
    static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/JellyfiSSH/JellyfiSSH_Bookmarks.xml")
    }

    enum ImportError: LocalizedError {
        case unreadable
        var errorDescription: String? { "Die JellyfiSSH-Bookmarks konnten nicht gelesen werden." }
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
            b.columns = Int(str(5)) ?? b.columns
            b.rows = Int(str(6)) ?? b.rows
            if !str(16).isEmpty { b.fontName = str(16) }
            b.fontSize = Int(str(17)) ?? b.fontSize
            b.theme = theme(forJellyfiSSHIndex: Int(str(14)) ?? 0)
            if row.count > 30, let fwds = row[30] as? [[String]] {
                b.forwards = fwds.compactMap { f -> String? in
                    guard f.count >= 3, !f[0].isEmpty, !f[1].isEmpty, !f[2].isEmpty else { return nil }
                    return "L \(f[0]):\(f[1]):\(f[2])"
                }.joined(separator: "\n")
            }
            return b
        }
    }

    /// JellyfiSSH speichert das Farbschema als Index; 0 = Profil-Standard.
    static func theme(forJellyfiSSHIndex i: Int) -> TerminalTheme {
        i == 0 ? .standard : .black
    }
}

/// Liefert die Host-Aliase aus ~/.ssh/config (ohne Wildcards).
enum SSHConfig {
    static func hosts() -> [String] {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh/config")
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
