import Foundation
import SwiftUI

/// Hält alle Bookmarks und speichert sie als JSON in
/// ~/Library/Application Support/SSHManager/bookmarks.json
@MainActor
final class BookmarkStore: ObservableObject {
    @Published var bookmarks: [Bookmark] = [] {
        didSet { save() }
    }

    let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SSHManager", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("bookmarks.json")

        if let data = try? Data(contentsOf: fileURL),
           let list = try? JSONDecoder().decode([Bookmark].self, from: data) {
            bookmarks = list
        } else if FileManager.default.fileExists(atPath: JellyfiSSHImporter.defaultURL.path) {
            // Erster Start: vorhandene JellyfiSSH-Bookmarks automatisch übernehmen.
            bookmarks = (try? JellyfiSSHImporter.load()) ?? []
        }
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(bookmarks) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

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
        b.name += " Kopie"
        bookmarks.append(b)
        return b
    }

    func delete(_ id: UUID) {
        bookmarks.removeAll { $0.id == id }
    }

    /// Importiert JellyfiSSH-Bookmarks, Duplikate (gleicher Name, Host, User) werden übersprungen.
    func importJellyfiSSH() throws -> Int {
        let imported = try JellyfiSSHImporter.load()
        let existing = Set(bookmarks.map { "\($0.name)|\($0.host)|\($0.user)" })
        let new = imported.filter { !existing.contains("\($0.name)|\($0.host)|\($0.user)") }
        bookmarks.append(contentsOf: new)
        return new.count
    }
}
