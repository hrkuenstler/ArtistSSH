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
                                    Button("Connect") { store.connect(b) }
                                    Button("Duplicate") { ui.selection = store.duplicate(b.id)?.id }
                                    Divider()
                                    Button("Delete", role: .destructive) { delete(b.id) }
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
                ContentUnavailableView("No Connection Selected",
                                       systemImage: "terminal",
                                       description: Text("Select a connection on the left or create a new one with +."))
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button { ui.selection = store.add(group: currentGroup).id } label: {
                    Label("New", systemImage: "plus")
                }
                .help("New Connection")
                Button { if let id = ui.selection { ui.selection = store.duplicate(id)?.id } } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                }
                .disabled(ui.selection == nil)
                .help("Duplicate")
                Button { if let id = ui.selection { delete(id) } } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(ui.selection == nil)
                .help("Delete")
                Button {
                    openWindow(id: "designs")
                } label: {
                    Label("Designs", systemImage: "paintpalette")
                }
                .help("Manage terminal designs")
                Button { importLegacy() } label: {
                    Label("Import Bookmarks", systemImage: "square.and.arrow.down")
                }
                .help("Import existing bookmarks")
                Button {
                    if let b = store.bookmarks.first(where: { $0.id == ui.selection }) { store.connect(b) }
                } label: {
                    Label("Connect", systemImage: "play.fill")
                }
                .disabled(ui.selection == nil)
                .keyboardShortcut(.return, modifiers: .command)
                .help("Connect (⌘↩)")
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
            ui.importMessage = n == 0 ? String(localized: "No new connections found.") : String(localized: "\(n) connection(s) imported.")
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
            Picker("Open in", selection: $terminal) {
                ForEach(TerminalApp.allCases) { Text($0.rawValue).tag($0.rawValue) }
            }
            Toggle("Launch at login", isOn: $login.enabled)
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
            Section("Connection") {
                TextField("Name", text: $bookmark.name)
                TextField("Host", text: $bookmark.host, prompt: Text("hostname or IP"))
                TextField("User", text: $bookmark.user, prompt: Text("optional"))
                TextField("Port", value: $bookmark.port, format: .number.grouping(.never))
                HStack {
                    TextField("Group", text: $bookmark.group)
                    Menu {
                        ForEach(store.groups, id: \.self) { g in
                            Button(g) { bookmark.group = g }
                        }
                    } label: { Image(systemName: "chevron.down") }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
            Section("Authentication") {
                HStack {
                    TextField("Key file", text: $bookmark.identityFile, prompt: Text("optional, e.g. ~/.ssh/id_ed25519"))
                    Button("Choose…") { chooseKey() }
                }
            }
            Section("Advanced") {
                TextField("Port forwards", text: $bookmark.forwards,
                          prompt: Text("one forward per line: L 8080:localhost:80 · R 9000:localhost:9000 · D 1080"),
                          axis: .vertical)
                    .lineLimit(2...6)
                TextField("Additional ssh options", text: $bookmark.extraOptions, prompt: Text("e.g. -A -o ServerAliveInterval=30"))
                TextField("Command after login", text: $bookmark.remoteCommand, prompt: Text("optional, e.g. tmux attach || tmux"))
            }
            Section("Terminal Window") {
                Picker("Design", selection: $bookmark.designID) {
                    HStack {
                        ThemeSwatch(background: hexValue(store.defaultDesign.background),
                                    text: hexValue(store.defaultDesign.text))
                        Text("Default (\(store.defaultDesign.name))")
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
                    Button("Edit Designs…") {
                        openWindow(id: "designs")
                        NSApp.activate()
                    }
                }
                Toggle("Use connection name as window title", isOn: $bookmark.titleFromName)
                Toggle("Close window after logout", isOn: $bookmark.closeOnExit)
            }
            Section("Command") {
                Text(bookmark.commandLine)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                HStack {
                    Spacer()
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(bookmark.commandLine, forType: .string)
                    }
                    Button("Connect") { store.connect(bookmark) }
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
