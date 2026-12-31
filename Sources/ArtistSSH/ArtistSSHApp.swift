import SwiftUI

@main
struct ArtistSSHApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = BookmarkStore()

    init() {
        Updater.shared.checkAutomaticallyIfDue()
    }

    var body: some Scene {
        Window("ArtistSSH", id: "manager") {
            ManagerView()
                .environmentObject(store)
                .frame(minWidth: 680, minHeight: 420)
        }
        .defaultSize(width: 1100, height: 700)
        .commands {
            // "Check for Updates…" in the ArtistSSH menu, below "About ArtistSSH"
            CommandGroup(after: .appInfo) { UpdateMenuItems() }
            // Own "Language" menu in the menu bar
            CommandMenu("Language") { LanguageMenuItems() }
        }

        Window("Designs", id: "designs") {
            DesignsView()
                .environmentObject(store)
                .frame(minWidth: 640, minHeight: 480)
        }
        .defaultSize(width: 760, height: 640)
        .defaultLaunchBehavior(.suppressed)

        MenuBarExtra("ArtistSSH", systemImage: "terminal") {
            MenuContent()
                .environmentObject(store)
        }
    }
}

struct MenuContent: View {
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let groups = store.groups
        if store.bookmarks.isEmpty {
            Text("No Connections")
        } else if groups.count == 1 {
            bookmarkButtons(store.bookmarks(in: groups[0]))
        } else {
            ForEach(groups, id: \.self) { group in
                Menu(group) { bookmarkButtons(store.bookmarks(in: group)) }
            }
        }

        let configHosts = SSHConfig.hosts()
        if !configHosts.isEmpty {
            Divider()
            Menu("~/.ssh/config") {
                ForEach(configHosts, id: \.self) { host in
                    Button(host) {
                        store.connectConfigHost(host)
                        showEmbeddedTerminal()
                    }
                }
            }
        }

        Divider()
        Button("Manage Connections…") {
            openWindow(id: "manager")
            NSApp.activate()
        }
        .keyboardShortcut(",")
        Button("Designs…") {
            openWindow(id: "designs")
            NSApp.activate()
        }
        Button("Check for Updates…") {
            Task { await Updater.shared.check(userInitiated: true) }
        }
        Button("Quit ArtistSSH") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    @ViewBuilder
    private func bookmarkButtons(_ list: [Bookmark]) -> some View {
        ForEach(list) { b in
            Button(b.name) {
                store.connect(b)
                showEmbeddedTerminal()
            }
        }
    }

    /// Connections opened in the app need the main window.
    private func showEmbeddedTerminal() {
        guard TerminalApp.current == .embedded else { return }
        openWindow(id: "manager")
        NSApp.activate()
    }
}
