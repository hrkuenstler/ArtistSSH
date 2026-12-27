import Foundation
import SwiftUI

/// Holds all bookmarks and stores them as JSON in
/// ~/Library/Application Support/ArtistSSH/bookmarks.json
@MainActor
final class BookmarkStore: ObservableObject {
    @Published var bookmarks: [Bookmark] = [] {
        didSet { save() }
    }

    /// Custom designs (the built-in ones are in TerminalDesign.builtIns).
    @Published var designs: [TerminalDesign] = [] {
        didSet { saveDesigns() }
    }

    /// Global default design for connections without their own assignment.
    @Published var defaultDesignID: String {
        didSet { AppEnvironment.defaults.set(defaultDesignID, forKey: "defaultDesign") }
    }

    let fileURL: URL
    let designsURL: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir: URL
        if let custom = AppEnvironment.customDataDir {
            dir = custom
        } else {
            Self.migrateDefaults()
            dir = support.appendingPathComponent("ArtistSSH", isDirectory: true)
            // Take over the data of the earlier version ("SSHManager")
            let oldDir = support.appendingPathComponent("SSHManager", isDirectory: true)
            if !FileManager.default.fileExists(atPath: dir.path), FileManager.default.fileExists(atPath: oldDir.path) {
                try? FileManager.default.moveItem(at: oldDir, to: dir)
            }
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("bookmarks.json")
        designsURL = dir.appendingPathComponent("designs.json")
        defaultDesignID = AppEnvironment.defaults.string(forKey: "defaultDesign") ?? TerminalDesign.standardID

        if let data = try? Data(contentsOf: designsURL),
           let list = try? JSONDecoder().decode([TerminalDesign].self, from: data) {
            designs = list.filter { !$0.isBuiltIn }
        }

        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([Bookmark].self, from: data) {
            bookmarks = list
        } else if !AppEnvironment.isCustomDataDir, LegacyImporter.isAvailable {
            // First launch: automatically take over existing bookmarks of the predecessor app.
            bookmarks = (try? LegacyImporter.load()) ?? []
        }
        // Clean up duplicate names from older data
        let fixedBookmarks = Self.uniquified(bookmarks.map(\.name))
        if fixedBookmarks != bookmarks.map(\.name) {
            for i in bookmarks.indices { bookmarks[i].name = fixedBookmarks[i] }
        }
        let fixedDesigns = Self.uniquified(designs.map(\.name), reserved: TerminalDesign.builtIns.map(\.name))
        if fixedDesigns != designs.map(\.name) {
            for i in designs.indices { designs[i].name = fixedDesigns[i] }
        }
    }

    // MARK: Unique names

    private static func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Name without the appended number: "pi #2" → "pi".
    private static func baseName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: #"\s#\d+$"#, options: .regularExpression) {
            return String(trimmed[..<range.lowerBound])
        }
        return trimmed
    }

    /// Returns `desired` if the name is free, otherwise "base #1", "base #2", …
    static func uniqueName(_ desired: String, among names: [String]) -> String {
        let taken = Set(names.map(normalized))
        let wanted = desired.trimmingCharacters(in: .whitespacesAndNewlines)
        if !wanted.isEmpty, !taken.contains(normalized(wanted)) { return wanted }
        let base = baseName(wanted.isEmpty ? String(localized: "New Connection") : wanted)
        // Continue after the highest existing number ("pi #2" → "pi #3")
        let prefix = normalized(base) + " #"
        let highest = taken.compactMap { name -> Int? in
            name.hasPrefix(prefix) ? Int(name.dropFirst(prefix.count)) : nil
        }.max() ?? 0
        return "\(base) #\(highest + 1)"
    }

    /// Makes a list of names unique; the first occurrence keeps its name.
    private static func uniquified(_ names: [String], reserved: [String] = []) -> [String] {
        var used = reserved
        return names.map { name in
            let unique = uniqueName(name, among: used)
            used.append(unique)
            return unique
        }
    }

    func isNameTaken(_ name: String, except id: UUID) -> Bool {
        bookmarks.contains { $0.id != id && Self.normalized($0.name) == Self.normalized(name) }
    }

    /// Appends a number if the connection's name is already taken (or empty).
    func ensureUniqueName(_ id: UUID) {
        guard let i = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        let others = bookmarks.filter { $0.id != id }.map(\.name)
        let unique = Self.uniqueName(bookmarks[i].name, among: others)
        if unique != bookmarks[i].name { bookmarks[i].name = unique }
    }

    func isDesignNameTaken(_ name: String, except id: String) -> Bool {
        allDesigns.contains { $0.id != id && Self.normalized($0.name) == Self.normalized(name) }
    }

    func ensureUniqueDesignName(_ id: String) {
        guard let i = designs.firstIndex(where: { $0.id == id }) else { return }
        let others = allDesigns.filter { $0.id != id }.map(\.name)
        let unique = Self.uniqueName(designs[i].name, among: others)
        if unique != designs[i].name { designs[i].name = unique }
    }

    /// Takes over settings from the former bundle ID "local.artistssh".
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

    /// Design for an ID; unknown IDs fall back to the default design or ArtistSSH Default.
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
        guard !host.hasPrefix("-") else {
            Launcher.showError(String(localized: "Host and user must not start with “-”."))
            return
        }
        Launcher.run("ssh -- " + shellQuote(host) + "; exit", appearance: defaultDesign.appearance(title: host))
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

    /// Creates a custom design as a copy of `source` and returns its ID.
    @discardableResult
    func addDesign(copying source: TerminalDesign, name: String? = nil) -> String {
        var d = source
        d.id = UUID().uuidString
        d.keepProfile = false
        d.name = Self.uniqueName(name ?? source.name, among: allDesigns.map(\.name))
        designs.append(d)
        return d.id
    }

    /// Deletes a custom design; connections using it switch to the default design.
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

    // MARK: Groups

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
        b.name = Self.uniqueName(b.name, among: bookmarks.map(\.name))
        bookmarks.append(b)
        return b
    }

    @discardableResult
    func duplicate(_ id: UUID) -> Bookmark? {
        guard var b = bookmarks.first(where: { $0.id == id }) else { return nil }
        b.id = UUID()
        b.name = Self.uniqueName(b.name, among: bookmarks.map(\.name))
        bookmarks.append(b)
        return b
    }

    static let defaultGroup = "Main"

    /// Renames a group; if the new name matches another existing group (ignoring case),
    /// both are merged.
    func renameGroup(_ old: String, to newName: String) {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != old else { return }
        let target = groups.first { $0 != old && $0.caseInsensitiveCompare(name) == .orderedSame } ?? name
        for i in bookmarks.indices where bookmarks[i].group == old {
            bookmarks[i].group = target
        }
    }

    /// Deletes a group; its connections move to "Main".
    func deleteGroup(_ group: String) {
        guard group != Self.defaultGroup else { return }
        for i in bookmarks.indices where bookmarks[i].group == group {
            bookmarks[i].group = Self.defaultGroup
        }
    }

    func delete(_ id: UUID) {
        bookmarks.removeAll { $0.id == id }
    }

    /// Imports bookmarks of the predecessor app; duplicates (same name, host, user) are skipped.
    func importLegacy() throws -> Int {
        addImported(try LegacyImporter.load())
    }

    /// Imports the host entries from ~/.ssh/config; duplicates are skipped.
    func importSSHConfig() -> Int {
        addImported(SSHConfig.bookmarks())
    }

    private func addImported(_ imported: [Bookmark]) -> Int {
        let existing = Set(bookmarks.map { "\($0.name)|\($0.host)|\($0.user)" })
        var new = imported.filter { !existing.contains("\($0.name)|\($0.host)|\($0.user)") }
        var names = bookmarks.map(\.name)
        for i in new.indices {
            new[i].name = Self.uniqueName(new[i].name, among: names)
            names.append(new[i].name)
        }
        bookmarks.append(contentsOf: new)
        return new.count
    }
}
