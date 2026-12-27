import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

struct ManagerView: View {
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow
    @StateObject private var ui = ManagerUIState()

    var body: some View {
        NavigationSplitView {
            List(selection: $ui.selection) {
                ForEach(store.groups, id: \.self) { group in
                    Section(group) {
                        ForEach(store.bookmarks(in: group)) { b in
                            Label(b.name, systemImage: "server.rack")
                                .tag(b.id)
                                .contextMenu {
                                    Button("Verbinden") { store.connect(b) }
                                    Button("Duplizieren") { ui.selection = store.duplicate(b.id)?.id }
                                    Divider()
                                    Button("Löschen", role: .destructive) { delete(b.id) }
                                }
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 240)
            .onDeleteCommand { if let id = ui.selection { delete(id) } }
            .safeAreaInset(edge: .bottom) { SettingsFooter() }
        } detail: {
            if let id = ui.selection, let binding = store.binding(for: id) {
                BookmarkEditor(bookmark: binding)
                    .id(id)
            } else {
                ContentUnavailableView("Keine Verbindung ausgewählt",
                                       systemImage: "terminal",
                                       description: Text("Wähle links eine Verbindung oder lege mit + eine neue an."))
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button { ui.selection = store.add(group: currentGroup).id } label: {
                    Label("Neu", systemImage: "plus")
                }
                .help("Neue Verbindung")
                Button { if let id = ui.selection { ui.selection = store.duplicate(id)?.id } } label: {
                    Label("Duplizieren", systemImage: "plus.square.on.square")
                }
                .disabled(ui.selection == nil)
                .help("Duplizieren")
                Button { if let id = ui.selection { delete(id) } } label: {
                    Label("Löschen", systemImage: "trash")
                }
                .disabled(ui.selection == nil)
                .help("Löschen")
                Button {
                    openWindow(id: "designs")
                } label: {
                    Label("Designs", systemImage: "paintpalette")
                }
                .help("Terminal-Designs verwalten")
                Button { importLegacy() } label: {
                    Label("Bookmarks importieren", systemImage: "square.and.arrow.down")
                }
                .help("Vorhandene Bookmarks übernehmen")
                Button {
                    if let b = store.bookmarks.first(where: { $0.id == ui.selection }) { store.connect(b) }
                } label: {
                    Label("Verbinden", systemImage: "play.fill")
                }
                .disabled(ui.selection == nil)
                .keyboardShortcut(.return, modifiers: .command)
                .help("Verbinden (⌘↩)")
            }
        }
        .alert("Import", isPresented: Binding(get: { ui.importMessage != nil },
                                              set: { if !$0 { ui.importMessage = nil } })) {
            Button("OK") { ui.importMessage = nil }
        } message: {
            Text(ui.importMessage ?? "")
        }
    }

    private var currentGroup: String? {
        store.bookmarks.first(where: { $0.id == ui.selection })?.group
    }

    private func delete(_ id: UUID) {
        store.delete(id)
        if ui.selection == id { ui.selection = nil }
    }

    private func importLegacy() {
        do {
            let n = try store.importLegacy()
            ui.importMessage = n == 0 ? "Keine neuen Verbindungen gefunden." : "\(n) Verbindung(en) importiert."
        } catch {
            ui.importMessage = error.localizedDescription
        }
    }
}

struct SettingsFooter: View {
    @AppStorage(TerminalApp.defaultsKey) private var terminal = TerminalApp.terminal.rawValue
    @StateObject private var login = LoginItemState()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Picker("Öffnen in", selection: $terminal) {
                ForEach(TerminalApp.allCases) { Text($0.rawValue).tag($0.rawValue) }
            }
            Toggle("Bei Anmeldung starten", isOn: $login.enabled)
                .onChange(of: login.enabled) { _, on in
                    do {
                        if on { try SMAppService.mainApp.register() }
                        else { try SMAppService.mainApp.unregister() }
                    } catch {
                        login.enabled = SMAppService.mainApp.status == .enabled
                    }
                }
        }
        .controlSize(.small)
        .padding([.horizontal, .bottom], 10)
    }
}

struct BookmarkEditor: View {
    @Binding var bookmark: Bookmark
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Form {
            Section("Verbindung") {
                TextField("Name", text: $bookmark.name)
                TextField("Host", text: $bookmark.host, prompt: Text("hostname oder IP"))
                TextField("Benutzer", text: $bookmark.user, prompt: Text("optional"))
                TextField("Port", value: $bookmark.port, format: .number.grouping(.never))
                HStack {
                    TextField("Gruppe", text: $bookmark.group)
                    Menu {
                        ForEach(store.groups, id: \.self) { g in
                            Button(g) { bookmark.group = g }
                        }
                    } label: { Image(systemName: "chevron.down") }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
            Section("Authentifizierung") {
                HStack {
                    TextField("Schlüsseldatei", text: $bookmark.identityFile, prompt: Text("optional, z.B. ~/.ssh/id_ed25519"))
                    Button("Auswählen …") { chooseKey() }
                }
            }
            Section("Erweitert") {
                TextField("Port-Forwards", text: $bookmark.forwards,
                          prompt: Text("eine Zeile je Forward: L 8080:localhost:80 · R 9000:localhost:9000 · D 1080"),
                          axis: .vertical)
                    .lineLimit(2...6)
                TextField("Weitere ssh-Optionen", text: $bookmark.extraOptions, prompt: Text("z.B. -A -o ServerAliveInterval=30"))
                TextField("Befehl nach Login", text: $bookmark.remoteCommand, prompt: Text("optional, z.B. tmux attach || tmux"))
            }
            Section("Terminalfenster") {
                Picker("Design", selection: $bookmark.designID) {
                    HStack {
                        ThemeSwatch(background: hexValue(store.defaultDesign.background),
                                    text: hexValue(store.defaultDesign.text))
                        Text("Standard (\(store.defaultDesign.name))")
                    }
                    .tag("")
                    Divider()
                    ForEach(store.allDesigns) { d in
                        HStack {
                            ThemeSwatch(background: hexValue(d.background), text: hexValue(d.text))
                            Text(d.name)
                        }
                        .tag(d.id)
                    }
                }
                DesignPreview(design: store.design(for: bookmark))
                HStack {
                    Spacer()
                    Button("Designs bearbeiten …") {
                        openWindow(id: "designs")
                        NSApp.activate()
                    }
                }
                Toggle("Verbindungsname als Fenstertitel", isOn: $bookmark.titleFromName)
                Toggle("Fenster nach dem Logout schließen", isOn: $bookmark.closeOnExit)
            }
            Section("Befehl") {
                Text(bookmark.commandLine)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                HStack {
                    Spacer()
                    Button("Kopieren") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(bookmark.commandLine, forType: .string)
                    }
                    Button("Verbinden") { store.connect(bookmark) }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func chooseKey() {
        let panel = NSOpenPanel()
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh")
        panel.showsHiddenFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            bookmark.identityFile = url.path.hasPrefix(home) ? "~" + url.path.dropFirst(home.count) : url.path
        }
    }
}

@MainActor
final class ManagerUIState: ObservableObject {
    @Published var selection: UUID?
    @Published var importMessage: String?
}

@MainActor
final class LoginItemState: ObservableObject {
    @Published var enabled = SMAppService.mainApp.status == .enabled
}

struct ThemeSwatch: View {
    let background: UInt32
    let text: UInt32

    var body: some View {
        Text("Aa")
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundStyle(Self.color(text))
            .frame(width: 22, height: 14)
            .background(Self.color(background), in: RoundedRectangle(cornerRadius: 3))
    }

    static func color(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
              blue: Double(hex & 0xff) / 255)
    }
}
