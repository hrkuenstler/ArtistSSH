import Foundation
import SwiftUI

/// Hält alle Bookmarks und speichert sie als JSON in
/// ~/Library/Application Support/ArtistSSH/bookmarks.json
@MainActor
final class BookmarkStore: ObservableObject {
    @Published var bookmarks: [Bookmark] = [] {
        didSet { save() }
    }

    /// Eigene Designs (die mitgelieferten stehen in TerminalDesign.builtIns).
    @Published var designs: [TerminalDesign] = [] {
        didSet { saveDesigns() }
    }

    /// Globales Standard-Design für Verbindungen ohne eigene Zuordnung.
    @Published var defaultDesignID: String {
        didSet { UserDefaults.standard.set(defaultDesignID, forKey: "defaultDesign") }
    }

    let fileURL: URL
    let designsURL: URL

    init() {
        Self.migrateDefaults()
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = support.appendingPathComponent("ArtistSSH", isDirectory: true)
        // Daten der Vorversion ("SSHManager") übernehmen
        let oldDir = support.appendingPathComponent("SSHManager", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path), FileManager.default.fileExists(atPath: oldDir.path) {
            try? FileManager.default.moveItem(at: oldDir, to: dir)
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("bookmarks.json")
        designsURL = dir.appendingPathComponent("designs.json")
        defaultDesignID = UserDefaults.standard.string(forKey: "defaultDesign") ?? TerminalDesign.standardID

        if let data = try? Data(contentsOf: designsURL),
           let list = try? JSONDecoder().decode([TerminalDesign].self, from: data) {
            designs = list.filter { !$0.isBuiltIn }
        }

        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([Bookmark].self, from: data) {
            bookmarks = list
        } else if FileManager.default.fileExists(atPath: LegacyImporter.defaultURL.path) {
            // Erster Start: vorhandene Bookmarks der Vorgänger-App automatisch übernehmen.
            bookmarks = (try? LegacyImporter.load()) ?? []
        }
    }

    /// Übernimmt Einstellungen aus der früheren Bundle-ID "local.artistssh".
    private static func migrateDefaults() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "migratedFromLocalID"),
              let old = UserDefaults(suiteName: "local.artistssh") else { return }
        for key in ["terminalApp", "defaultDesign"] where defaults.object(forKey: key) == nil {
            if let value = old.object(forKey: key) { defaults.set(value, forKey: key) }
        }
        defaults.set(true, forKey: "migratedFromLocalID")
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(bookmarks) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func saveDesigns() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(designs) else { return }
        try? data.write(to: designsURL, options: .atomic)
    }

    // MARK: Designs

    var allDesigns: [TerminalDesign] { TerminalDesign.builtIns + designs }

    var defaultDesign: TerminalDesign { design(withID: defaultDesignID) }

    /// Design zu einer ID; unbekannte IDs fallen auf das Standard-Design bzw. ArtistSSH Standard zurück.
    func design(withID id: String) -> TerminalDesign {
        if let d = allDesigns.first(where: { $0.id == id }) { return d }
        if id != defaultDesignID, let d = allDesigns.first(where: { $0.id == defaultDesignID }) { return d }
        return TerminalDesign.builtIns[0]
    }

    func design(for bookmark: Bookmark) -> TerminalDesign {
        bookmark.designID.isEmpty ? defaultDesign : design(withID: bookmark.designID)
    }

    func connect(_ bookmark: Bookmark) {
        Launcher.connect(bookmark, design: design(for: bookmark))
    }

    func connectConfigHost(_ host: String) {
        Launcher.run("ssh " + shellQuote(host) + "; exit", appearance: defaultDesign.appearance(title: host))
    }

    func designBinding(for id: String) -> Binding<TerminalDesign>? {
        guard designs.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { self.designs.first { $0.id == id } ?? TerminalDesign() },
            set: { newValue in
                if let i = self.designs.firstIndex(where: { $0.id == id }) {
                    self.designs[i] = newValue
                }
            }
        )
    }

    /// Legt ein eigenes Design als Kopie von `source` an und gibt seine ID zurück.
    @discardableResult
    func addDesign(copying source: TerminalDesign, name: String? = nil) -> String {
        var d = source
        d.id = UUID().uuidString
        d.keepProfile = false
        d.name = name ?? String(localized: "\(source.name) Copy")
        designs.append(d)
        return d.id
    }

    /// Löscht ein eigenes Design; Verbindungen damit nutzen danach das Standard-Design.
    func deleteDesign(_ id: String) {
        guard designs.contains(where: { $0.id == id }) else { return }
        designs.removeAll { $0.id == id }
        for i in bookmarks.indices where bookmarks[i].designID == id {
            bookmarks[i].designID = ""
        }
        if defaultDesignID == id { defaultDesignID = TerminalDesign.standardID }
    }

    func usageCount(of id: String) -> Int {
        bookmarks.filter { $0.designID == id || ($0.designID.isEmpty && id == defaultDesignID) }.count
    }

    // MARK: Gruppen

    var groups: [String] {
        Array(Set(bookmarks.map(\.group))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func bookmarks(in group: String) -> [Bookmark] {
        bookmarks.filter { $0.group == group }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func binding(for id: UUID) -> Binding<Bookmark>? {
        guard bookmarks.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { self.bookmarks.first { $0.id == id } ?? Bookmark() },
            set: { newValue in
                if let i = self.bookmarks.firstIndex(where: { $0.id == id }) {
                    self.bookmarks[i] = newValue
                }
            }
        )
    }

    @discardableResult
    func add(group: String? = nil) -> Bookmark {
        var b = Bookmark()
        if let group { b.group = group }
        bookmarks.append(b)
        return b
    }

    @discardableResult
    func duplicate(_ id: UUID) -> Bookmark? {
        guard var b = bookmarks.first(where: { $0.id == id }) else { return nil }
        b.id = UUID()
        b.name = String(localized: "\(b.name) Copy")
        bookmarks.append(b)
        return b
    }

    func delete(_ id: UUID) {
        bookmarks.removeAll { $0.id == id }
    }

    /// Importiert Bookmarks der Vorgänger-App, Duplikate (gleicher Name, Host, User) werden übersprungen.
    func importLegacy() throws -> Int {
        addImported(try LegacyImporter.load())
    }

    /// Importiert die Host-Einträge aus ~/.ssh/config, Duplikate werden übersprungen.
    func importSSHConfig() -> Int {
        addImported(SSHConfig.bookmarks())
    }

    private func addImported(_ imported: [Bookmark]) -> Int {
        let existing = Set(bookmarks.map { "\($0.name)|\($0.host)|\($0.user)" })
        let new = imported.filter { !existing.contains("\($0.name)|\($0.host)|\($0.user)") }
        bookmarks.append(contentsOf: new)
        return new.count
    }
}
