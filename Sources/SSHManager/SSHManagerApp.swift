import SwiftUI

@main
struct SSHManagerApp: App {
    @StateObject private var store = BookmarkStore()

    var body: some Scene {
        MenuBarExtra("SSH Manager", systemImage: "terminal") {
            MenuContent()
                .environmentObject(store)
        }

        Window("SSH Manager", id: "manager") {
            ManagerView()
                .environmentObject(store)
                .frame(minWidth: 680, minHeight: 420)
        }
        .defaultSize(width: 820, height: 520)
        .defaultLaunchBehavior(.suppressed)
    }
}

struct MenuContent: View {
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let groups = store.groups
        if store.bookmarks.isEmpty {
            Text("Keine Verbindungen")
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
                    Button(host) { Launcher.run("ssh " + shellQuote(host)) }
                }
            }
        }

        Divider()
        Button("Verbindungen verwalten …") {
            openWindow(id: "manager")
            NSApp.activate()
        }
        .keyboardShortcut(",")
        Button("Beenden") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    @ViewBuilder
    private func bookmarkButtons(_ list: [Bookmark]) -> some View {
        ForEach(list) { b in
            Button(b.name) { Launcher.connect(b) }
        }
    }
}
