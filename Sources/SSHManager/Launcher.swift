import AppKit

enum TerminalApp: String, CaseIterable, Identifiable {
    case terminal = "Terminal"
    case iterm = "iTerm"
    var id: String { rawValue }

    static let defaultsKey = "terminalApp"
    static var current: TerminalApp {
        TerminalApp(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .terminal
    }
}

/// Startet ssh in Terminal.app oder iTerm2 über AppleScript.
@MainActor
enum Launcher {
    static func connect(_ bookmark: Bookmark) {
        guard !bookmark.host.trimmingCharacters(in: .whitespaces).isEmpty else {
            showError("Für „\(bookmark.name)“ ist kein Host eingetragen.")
            return
        }
        run(bookmark.commandLine, profile: bookmark.terminalProfile)
    }

    static func run(_ command: String, profile: String = "") {
        let cmd = escape(command)
        let prof = escape(profile.trimmingCharacters(in: .whitespaces))
        let source: String

        switch TerminalApp.current {
        case .terminal:
            let setProfile = prof.isEmpty ? "" : """
                try
                    set current settings of t to settings set "\(prof)"
                end try
            """
            source = """
            tell application "Terminal"
                if it is running then
                    set t to do script "\(cmd)"
                else
                    activate
                    delay 0.3
                    set t to do script "\(cmd)" in window 1
                end if
            \(setProfile)
                activate
            end tell
            """
        case .iterm:
            let create = prof.isEmpty
                ? "create window with default profile"
                : "create window with profile \"\(prof)\""
            source = """
            tell application "iTerm"
                activate
                set w to (\(create))
                tell current session of w to write text "\(cmd)"
            end tell
            """
        }

        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let msg = error[NSAppleScript.errorMessage] as? String ?? "\(error)"
            showError("Das Terminal konnte nicht geöffnet werden:\n\(msg)\n\n"
                + "Prüfe unter Systemeinstellungen › Datenschutz & Sicherheit › Automation, "
                + "ob SSH Manager \(TerminalApp.current.rawValue) steuern darf.")
        }
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
         .replacingOccurrences(of: "\"", with: "\\\"")
    }

    static func showError(_ text: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "SSH Manager"
        alert.informativeText = text
        alert.alertStyle = .warning
        alert.runModal()
    }
}
