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
    static func connect(_ bookmark: Bookmark, design: TerminalDesign) {
        guard !bookmark.host.trimmingCharacters(in: .whitespaces).isEmpty else {
            showError(String(localized: "No host is set for “\(bookmark.name)”."))
            return
        }
        run(bookmark.commandLine, appearance: design.appearance(title: bookmark.titleFromName ? bookmark.name : ""))
    }

    static func run(_ command: String, appearance a: TerminalAppearance = TerminalAppearance()) {
        let cmd = escape(command)
        let prof = escape(a.profile.trimmingCharacters(in: .whitespaces))
        let source: String

        switch TerminalApp.current {
        case .terminal:
            var settings: [String] = []
            if !prof.isEmpty { settings.append("set current settings of t to settings set \"\(prof)\"") }
            if let c = a.colors {
                settings.append("set background color of t to \(rgb(c.background))")
                settings.append("set normal text color of t to \(rgb(c.text))")
                settings.append("set bold text color of t to \(rgb(c.bold))")
                settings.append("set cursor color of t to \(rgb(c.cursor))")
            }
            let font = a.fontName.trimmingCharacters(in: .whitespaces)
            if !font.isEmpty { settings.append("set font name of t to \"\(escape(font))\"") }
            if a.fontSize > 0 { settings.append("set font size of t to \(a.fontSize)") }
            if a.columns > 0 { settings.append("set number of columns of t to \(a.columns)") }
            if a.rows > 0 { settings.append("set number of rows of t to \(a.rows)") }
            if !a.title.isEmpty {
                settings.append("set custom title of t to \"\(escape(a.title))\"")
                settings.append("set title displays custom title of t to true")
            }
            // Jede Einstellung einzeln in try, damit ein Fehler die übrigen nicht verhindert.
            let block = settings.map { "    try\n        \($0)\n    end try" }.joined(separator: "\n")
            source = """
            tell application "Terminal"
                if it is running then
                    set t to do script "\(cmd)"
                else
                    activate
                    delay 0.3
                    set t to do script "\(cmd)" in window 1
                end if
            \(block)
                activate
            end tell
            """
        case .iterm:
            let create = prof.isEmpty
                ? "create window with default profile"
                : "create window with profile \"\(prof)\""
            var settings: [String] = []
            if let c = a.colors {
                settings.append("set background color to \(rgb(c.background))")
                settings.append("set foreground color to \(rgb(c.text))")
                settings.append("set bold color to \(rgb(c.bold))")
                settings.append("set cursor color to \(rgb(c.cursor))")
            }
            if a.columns > 0 { settings.append("set columns to \(a.columns)") }
            if a.rows > 0 { settings.append("set rows to \(a.rows)") }
            if !a.title.isEmpty { settings.append("set name to \"\(escape(a.title))\"") }
            let block = settings.map { "        try\n            \($0)\n        end try" }.joined(separator: "\n")
            source = """
            tell application "iTerm"
                activate
                set w to (\(create))
                tell current session of w
            \(block)
                    write text "\(cmd)"
                end tell
            end tell
            """
        }

        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let msg = error[NSAppleScript.errorMessage] as? String ?? "\(error)"
            let app = TerminalApp.current.rawValue
            showError(String(localized: "The terminal could not be opened:\n\(msg)\n\nCheck System Settings › Privacy & Security › Automation to make sure ArtistSSH is allowed to control \(app)."))
        }
    }

    /// 0xRRGGBB → AppleScript-Farbe {r, g, b} mit 16 Bit je Kanal.
    private static func rgb(_ hex: UInt32) -> String {
        let r = (hex >> 16) & 0xff, g = (hex >> 8) & 0xff, b = hex & 0xff
        return "{\(r * 257), \(g * 257), \(b * 257)}"
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
         .replacingOccurrences(of: "\"", with: "\\\"")
    }

    static func showError(_ text: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "ArtistSSH"
        alert.informativeText = text
        alert.alertStyle = .warning
        alert.runModal()
    }
}
