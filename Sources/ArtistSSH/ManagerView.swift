import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

struct ManagerView: View {
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow
    @ObservedObject private var sessions = SessionManager.shared
    @StateObject private var ui = ManagerUIState()

    var body: some View {
        NavigationSplitView {
            List(selection: $ui.selection) {
                ForEach(store.groups, id: \.self) { group in
                    Section {
                        ForEach(store.bookmarks(in: group)) { b in
                            sidebarRow(b.name, session: sessions.session(for: b.id))
                                .tag(b.id)
                                .contextMenu {
                                    Button("Connect") { store.connect(b) }
                                    if sessions.session(for: b.id)?.isRunning == true {
                                        Button("Disconnect") { sessions.close(b.id) }
                                    }
                                    Button("Duplicate") { ui.selection = store.duplicate(b.id)?.id }
                                    Divider()
                                    Button("Delete", role: .destructive) { delete(b.id) }
                                }
                        }
                    } header: {
                        Text(verbatim: group)
                            .contextMenu { GroupActionButtons(group: group) }
                    }
                }
                // Open without a saved connection: hosts from ~/.ssh/config, design test
                if !sessions.otherSessions.isEmpty {
                    Section("Sessions") {
                        ForEach(sessions.otherSessions) { s in
                            sidebarRow(s.name, session: s)
                                .tag(s.id)
                                .contextMenu { Button("Close") { sessions.close(s.id) } }
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: SettingsFooter.minimumWidth, ideal: SettingsFooter.minimumWidth, max: 420)
            .toolbar(removing: .sidebarToggle)
            .sidebarCannotCollapse(minimumWidth: SettingsFooter.minimumWidth)
            .onDeleteCommand { if let b = selectedBookmark { delete(b.id) } }
            .safeAreaInset(edge: .bottom) { SettingsFooter() }
            .environmentObject(ui)
        } detail: {
            if let session = sessions.session(for: ui.selection) {
                VStack(spacing: 0) {
                    SessionBar(session: session) { connectSelected() }
                    if session.showsSettings, let binding = store.binding(for: session.id) {
                        editor(binding)
                    } else {
                        Divider()
                        TerminalPane(session: session, design: selectedBookmark.map(store.design(for:)))
                            .id(ObjectIdentifier(session))
                    }
                }
            } else if let id = ui.selection, let binding = store.binding(for: id) {
                editor(binding)
            } else {
                ContentUnavailableView("No Connection Selected",
                                       systemImage: "terminal",
                                       description: Text("Select a connection on the left or create a new one with +."))
            }
        }
        // When the selection changes, number a duplicate name of the previous connection
        .onChange(of: ui.selection) { old, _ in
            if let old { store.ensureUniqueName(old) }
        }
        // A new connection was opened (also from the menu bar while the window was closed)
        .onChange(of: sessions.revealed, initial: true) { _, id in
            guard let id else { return }
            ui.selection = id
            sessions.revealed = nil
        }
        .onChange(of: sessions.otherSessions.map(\.id)) { old, new in
            if let id = ui.selection, old.contains(id), !new.contains(id) { ui.selection = nil }
        }
        .onDisappear {
            if let id = ui.selection { store.ensureUniqueName(id) }
        }
        .toolbar(removing: .title)
        .toolbar {
            // Title drawn manually so "Connect" sits right next to "ArtistSSH"
            if #available(macOS 26.0, *) {
                ToolbarItem(placement: .navigation) { toolbarTitle }
                    .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .navigation) { toolbarTitle }
            }
            ToolbarItem(placement: .navigation) { connectButton }
            // Flexible space: remaining buttons on the right
            if #available(macOS 26.0, *) {
                ToolbarSpacer(.flexible)
            } else {
                ToolbarItem { Spacer() }
            }
            ToolbarItemGroup {
                Button { ui.selection = store.add(group: currentGroup).id } label: {
                    Label("New", systemImage: "plus")
                        .imageScale(.large)
                }
                .controlSize(.large)
                .help("New Connection")
                Button { if let b = selectedBookmark { ui.selection = store.duplicate(b.id)?.id } } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                        .imageScale(.large)
                }
                .disabled(selectedBookmark == nil)
                .controlSize(.large)
                .help("Duplicate")
                Button { if let b = selectedBookmark { delete(b.id) } } label: {
                    Label("Delete", systemImage: "trash")
                        .imageScale(.large)
                }
                .disabled(selectedBookmark == nil)
                .controlSize(.large)
                .help("Delete")
                Button {
                    openWindow(id: "designs")
                } label: {
                    Label("Designs", systemImage: "paintpalette")
                        .imageScale(.large)
                }
                .controlSize(.large)
                .help("Manage terminal designs")
                Menu {
                    Button("From ~/.ssh/config") { runImport { store.importSSHConfig() } }
                        .disabled(!SSHConfig.isAvailable)
                    if LegacyImporter.isAvailable {
                        Button("Older Bookmarks") { runImport { try store.importLegacy() } }
                    }
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                        .imageScale(.large)
                }
                .controlSize(.large)
                .help("Import connections")
            }
        }
        .alert("Import", isPresented: Binding(get: { ui.importMessage != nil },
                                              set: { if !$0 { ui.importMessage = nil } })) {
            Button("OK") { ui.importMessage = nil }
        } message: {
            Text(ui.importMessage ?? "")
        }
        .confirmationDialog(
            Text("Delete “\(store.bookmarks.first { $0.id == ui.pendingDelete }?.name ?? "")”?"),
            isPresented: Binding(get: { ui.pendingDelete != nil },
                                 set: { if !$0 { ui.pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let id = ui.pendingDelete { performDelete(id) }
                ui.pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { ui.pendingDelete = nil }
        } message: {
            Text("This cannot be undone.")
        }
        .alert("Rename Group", isPresented: Binding(get: { ui.renamingGroup != nil },
                                                    set: { if !$0 { ui.renamingGroup = nil } })) {
            TextField("Name", text: $ui.groupNameInput)
            Button("Rename") {
                if let old = ui.renamingGroup { store.renameGroup(old, to: ui.groupNameInput) }
                ui.renamingGroup = nil
            }
            Button("Cancel", role: .cancel) { ui.renamingGroup = nil }
        } message: {
            Text("Enter a new name for “\(ui.renamingGroup ?? "")”.")
        }
        .confirmationDialog(
            Text("Delete group “\(ui.deletingGroup ?? "")”?"),
            isPresented: Binding(get: { ui.deletingGroup != nil },
                                 set: { if !$0 { ui.deletingGroup = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete Group", role: .destructive) {
                if let g = ui.deletingGroup { store.deleteGroup(g) }
                ui.deletingGroup = nil
            }
            Button("Cancel", role: .cancel) { ui.deletingGroup = nil }
        } message: {
            Text("Its \(store.bookmarks(in: ui.deletingGroup ?? "").count) connection(s) will be moved to “\(BookmarkStore.defaultGroup)”.")
        }
    }

    private var toolbarTitle: some View {
        Text(verbatim: "ArtistSSH")
            .font(.title3)
            .fontWeight(.semibold)
            .fixedSize()
            .padding(.trailing, 6)
    }

    private var connectButton: some View {
        Button {
            if isConnected, let id = ui.selection { sessions.close(id) } else { connectSelected() }
        } label: {
            Label(isConnected ? LocalizedStringKey("Disconnect") : LocalizedStringKey("Connect"),
                  systemImage: isConnected ? "stop.fill" : "play.fill")
                .labelStyle(.titleAndIcon)
        }
        // Plain bordered button: borderedProminent looks different per SDK (blue accent color
        // with Xcode 26.3, uncolored with the Command Line Tools)
        .buttonStyle(.bordered)
        .controlSize(.large)
        .disabled(ui.selection == nil)
        // No shortcut for "Disconnect", so ⌘↩ never ends a connection by accident
        .keyboardShortcut(isConnected ? nil : KeyboardShortcut(.return, modifiers: .command))
        .help(isConnected ? LocalizedStringKey("Disconnect") : LocalizedStringKey("Connect (⌘↩)"))
    }

    private var selectedBookmark: Bookmark? {
        store.bookmarks.first { $0.id == ui.selection }
    }

    private var currentGroup: String? { selectedBookmark?.group }

    /// true if the selected connection is running inside the app.
    private var isConnected: Bool {
        sessions.session(for: ui.selection)?.isRunning == true
    }

    private func connectSelected() {
        if let b = selectedBookmark {
            store.connect(b)
        } else if let s = sessions.session(for: ui.selection) {
            sessions.open(name: s.name, command: s.command, design: store.defaultDesign, closeOnExit: s.closeOnExit)
        }
    }

    private func editor(_ binding: Binding<Bookmark>) -> some View {
        BookmarkEditor(bookmark: binding)
            .environmentObject(ui)
            .id(binding.wrappedValue.id)
    }

    private func sidebarRow(_ name: String, session: SSHSession?) -> some View {
        HStack {
            Label(name, systemImage: "server.rack")
            if let session {
                Spacer()
                SessionDot(isRunning: session.isRunning)
            }
        }
    }

    /// Asks before deleting (see confirmationDialog).
    private func delete(_ id: UUID) {
        ui.pendingDelete = id
    }

    private func performDelete(_ id: UUID) {
        sessions.close(id)
        store.delete(id)
        if ui.selection == id { ui.selection = nil }
    }

    private func runImport(_ action: () throws -> Int) {
        do {
            let n = try action()
            ui.importMessage = n == 0 ? String(localized: "No new connections found.") : String(localized: "\(n) connection(s) imported.")
        } catch {
            ui.importMessage = error.localizedDescription
        }
    }
}

struct SettingsFooter: View {
    @AppStorage(TerminalApp.defaultsKey, store: AppEnvironment.defaults) private var terminal = TerminalApp.embedded.rawValue
    @AppStorage(SessionLog.defaultsKey, store: AppEnvironment.defaults) private var logSessions = false
    @StateObject private var login = LoginItemState()
    @StateObject private var sshInfo = SSHClientInfo()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            VStack(alignment: .leading, spacing: 3) {
                Text("Open in")
                    .foregroundStyle(.secondary)
                Picker("Open in", selection: $terminal) {
                    ForEach(TerminalApp.installed) { Text(verbatim: $0.displayName).tag($0.rawValue) }
                }
                .labelsHidden()
                // The small picker's intrinsic width is too narrow on macOS 26 → set it explicitly
                .frame(width: Self.popupWidth(for: TerminalApp(rawValue: terminal)?.displayName ?? "Terminal"))
            }
            .help("Only installed terminals are listed. Supported: Terminal, iTerm2, Ghostty, kitty, WezTerm, Alacritty.")
            .onAppear {
                // Saved terminal no longer installed → open in the app
                terminal = TerminalApp.current.rawValue
            }
            if let path = sshInfo.path {
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "ssh: \(path)")
                        .truncationMode(.middle)
                    if let version = sshInfo.version {
                        Text(verbatim: version)
                            .truncationMode(.tail)
                    }
                }
                .lineLimit(1)
                .font(.caption)
                .foregroundStyle(.secondary)
                .help([path, sshInfo.version].compactMap { $0 }.joined(separator: "\n"))
            } else if sshInfo.checked {
                Label("No ssh client found", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack(spacing: 6) {
                Toggle("Log sessions", isOn: $logSessions)
                    .fixedSize()
                    // Other terminals run outside the app, their output is not available here
                    .disabled(terminal != TerminalApp.embedded.rawValue)
                    .help("Saves the output of each new session opened in ArtistSSH to its own file.")
                Button {
                    do {
                        try SessionLog.createDirectory()
                        NSWorkspace.shared.open(SessionLog.directory)
                    } catch {
                        Launcher.showError(error.localizedDescription)
                    }
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.borderless)
                .help("Show Logs")
                .accessibilityLabel(Text("Show Logs"))
            }
            Toggle("Launch at login", isOn: $login.enabled)
                .fixedSize()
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
        .padding([.horizontal, .bottom], Self.padding)
    }

    private static let padding: CGFloat = 10

    private static let smallFont = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)

    private static func textWidth(_ s: String) -> CGFloat {
        ceil((s as NSString).size(withAttributes: [.font: smallFont]).width)
    }

    /// Picker width: text of the selected item plus margins and arrows.
    static func popupWidth(for title: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        return ceil((title as NSString).size(withAttributes: [.font: font]).width) + 30
    }

    /// Width the footer needs without wrapping – computed from the texts of the active language
    /// (checkbox or picker plus margins).
    static let minimumWidth: CGFloat = {
        func width(_ s: String) -> CGFloat { textWidth(s) }
        let toggle = width(String(localized: "Launch at login")) + 22
        let picker = max(width(String(localized: "Open in")), TerminalApp.installed.map { popupWidth(for: $0.displayName) }.max() ?? 0)
        let log = width(String(localized: "Log sessions")) + 22 + 26
        return max(170, max(toggle, picker, log) + 2 * padding + 16)
    }()
}

struct BookmarkEditor: View {
    @Binding var bookmark: Bookmark
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow
    @StateObject private var groupPrompt = GroupPromptState()

    var body: some View {
        Form {
            Section("Connection") {
                TextField("Name", text: $bookmark.name)
                if store.isNameTaken(bookmark.name, except: bookmark.id) {
                    Label("This name is already in use. A number will be added.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                TextField("Host", text: $bookmark.host, prompt: Text("hostname or IP"))
                TextField("User", text: $bookmark.user, prompt: Text("optional"))
                if bookmark.hasUnsafeTarget {
                    Label("Host and user must not start with “-”.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                TextField("Port", value: $bookmark.port, format: .number.grouping(.never))
                LabeledContent("Group") {
                    Menu {
                        ForEach(store.groups, id: \.self) { g in
                            Button {
                                bookmark.group = g
                            } label: {
                                if g == bookmark.group {
                                    Label(g, systemImage: "checkmark")
                                } else {
                                    Text(verbatim: g)
                                }
                            }
                        }
                        Divider()
                        Button("New Group…") {
                            groupPrompt.name = ""
                            groupPrompt.isPresented = true
                        }
                        Divider()
                        GroupActionButtons(group: bookmark.group)
                    } label: {
                        Text(verbatim: bookmark.group)
                    }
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
                TextField("Additional ssh options", text: $bookmark.extraOptions, prompt: Text("e.g. -o ServerAliveInterval=30"))
                TextField("Command after login", text: $bookmark.remoteCommand, prompt: Text("optional, e.g. tmux attach || tmux"))
            }
            Section("Terminal Window") {
                Picker("Design", selection: $bookmark.designID) {
                    // Menu items can only show text and images → color swatch as an image
                    Label {
                        Text("Default (\(store.defaultDesign.name))")
                    } icon: {
                        Image(nsImage: ThemeSwatch.image(background: hexValue(store.defaultDesign.background),
                                                         text: hexValue(store.defaultDesign.text)))
                    }
                    .tag("")
                    Divider()
                    ForEach(store.allDesigns) { d in
                        Label {
                            Text(verbatim: d.name)
                        } icon: {
                            Image(nsImage: ThemeSwatch.image(background: hexValue(d.background), text: hexValue(d.text)))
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
                }
            }
        }
        .formStyle(.grouped)
        .alert("New Group", isPresented: $groupPrompt.isPresented) {
            TextField("Name", text: $groupPrompt.name)
            Button("Create") { createGroup() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The connection will be moved to the new group.")
        }
        .hardTopEdge()
    }

    /// Moves the connection to a new group; an existing name (ignoring case)
    /// is reused.
    private func createGroup() {
        let name = groupPrompt.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        bookmark.group = store.groups.first { $0.caseInsensitiveCompare(name) == .orderedSame } ?? name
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
    /// Group that is about to be renamed or deleted
    @Published var renamingGroup: String?
    @Published var groupNameInput = ""
    @Published var deletingGroup: String?
    @Published var pendingDelete: UUID?
    @Published var selection: UUID?
    @Published var importMessage: String?
}

/// Determines via the login shell which ssh client is used (path and version).
@MainActor
final class SSHClientInfo: ObservableObject {
    @Published var path: String?
    @Published var version: String?
    @Published var checked = false

    init() {
        Task.detached {
            let result = Self.detect()
            await MainActor.run {
                self.path = result?.path
                self.version = result?.version
                self.checked = true
            }
        }
    }

    nonisolated private static func detect() -> (path: String, version: String?)? {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let p = Process()
        p.executableURL = URL(fileURLWithPath: shell)
        p.arguments = ["-lc", "command -v ssh && ssh -V 2>&1"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe()
        do { try p.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { return nil }
        let lines = String(decoding: data, as: UTF8.self)
            .split(whereSeparator: \.isNewline).map(String.init)
        guard let path = lines.first(where: { $0.hasPrefix("/") }) else { return nil }
        let version = lines.last(where: { !$0.hasPrefix("/") })?
            .split(separator: ",").first.map(String.init)
        return (path, version)
    }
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

    static func nsColor(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }

    /// Color swatch as an image, e.g. for menu items (which cannot show custom views).
    static func image(background: UInt32, text: UInt32) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 14), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 3, yRadius: 3)
            nsColor(background).setFill()
            path.fill()
            NSColor.separatorColor.setStroke()
            path.lineWidth = 0.5
            path.stroke()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 9, weight: .bold),
                .foregroundColor: nsColor(text),
            ]
            let label = "Aa" as NSString
            let size = label.size(withAttributes: attrs)
            label.draw(at: NSPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2),
                       withAttributes: attrs)
            return true
        }
        image.isTemplate = false
        return image
    }
}

@MainActor
final class GroupPromptState: ObservableObject {
    @Published var isPresented = false
    @Published var name = ""
}

/// Menu items "Rename Group…" / "Delete Group…" for the sidebar and the editor.
struct GroupActionButtons: View {
    let group: String
    @EnvironmentObject private var ui: ManagerUIState

    var body: some View {
        Button("Rename Group…") {
            ui.groupNameInput = group
            ui.renamingGroup = group
        }
        Button("Delete Group…", role: .destructive) {
            ui.deletingGroup = group
        }
        .disabled(group == BookmarkStore.defaultGroup)
    }
}
