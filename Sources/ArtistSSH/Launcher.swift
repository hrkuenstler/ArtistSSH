import AppKit

enum TerminalApp: String, CaseIterable, Identifiable {
    /// Terminal inside the main window, to the right of the connections
    case embedded = "ArtistSSH"
    case terminal = "Terminal"
    case iterm = "iTerm"
    case ghostty = "Ghostty"
    case kitty = "kitty"
    case wezterm = "WezTerm"
    case alacritty = "Alacritty"
    var id: String { rawValue }

    var displayName: String {
        switch self {
        // The app only provides the terminal; the connection is made by the ssh client of the Mac
        case .embedded: "macOS SSH"
        case .iterm: "iTerm2"
        default: rawValue
        }
    }

    private var bundleIDs: [String] {
        switch self {
        case .embedded: []
        case .terminal: ["com.apple.Terminal"]
        case .iterm: ["com.googlecode.iterm2"]
        case .ghostty: ["com.mitchellh.ghostty"]
        case .kitty: ["net.kovidgoyal.kitty"]
        case .wezterm: ["com.github.wez.wezterm"]
        case .alacritty: ["org.alacritty", "io.alacritty"]
        }
    }

    /// Installed app, found via its bundle ID; nil = not installed.
    var appURL: URL? {
        bundleIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }

    var isInstalled: Bool { self == .embedded || self == .terminal || appURL != nil }

    /// Only the installed terminals (ArtistSSH itself and Terminal.app are always included).
    static var installed: [TerminalApp] {
        allCases.filter(\.isInstalled)
    }

    /// Not the key "terminalApp" of versions up to 1.2.4: they always stored a value there, which
    /// would keep the terminal inside the app from becoming the default.
    static let defaultsKey = "openIn"

    /// Selected terminal; falls back to the app itself if it is not (or no longer) installed.
    static var current: TerminalApp {
        if let saved = TerminalApp(rawValue: AppEnvironment.defaults.string(forKey: defaultsKey) ?? ""),
           saved.isInstalled {
            return saved
        }
        return .embedded
    }
}

/// Starts ssh in the app itself (SessionManager), in Terminal.app/iTerm2 (AppleScript) or in Ghostty, kitty, WezTerm, Alacritty (command line).
@MainActor
enum Launcher {
    static func connect(_ bookmark: Bookmark, design: TerminalDesign) {
        guard !bookmark.host.trimmingCharacters(in: .whitespaces).isEmpty else {
            showError(String(localized: "No host is set for “\(bookmark.name)”."))
            return
        }
        guard !bookmark.hasUnsafeTarget else {
            showError(String(localized: "Host and user must not start with “-”."))
            return
        }
        if TerminalApp.current == .embedded {
            SessionManager.shared.open(bookmark, design: design)
            return
        }
        run(bookmark.commandLine, appearance: design.appearance(title: bookmark.titleFromName ? bookmark.name : ""),
            keepOpen: !bookmark.closeOnExit)
    }

    /// Runs a command that does not belong to a saved connection.
    static func run(_ command: String, name: String, design: TerminalDesign, keepOpen: Bool = false) {
        if TerminalApp.current == .embedded {
            let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
            SessionManager.shared.open(name: name,
                                       command: keepOpen ? command + "; exec \(shellQuote(shell)) -l" : command,
                                       design: design, closeOnExit: true)
            return
        }
        run(command, appearance: design.appearance(title: name), keepOpen: keepOpen)
    }

    /// keepOpen: only for terminals without AppleScript – starts a login shell after the command
    /// so the window stays open.
    private static func run(_ command: String, appearance a: TerminalAppearance, keepOpen: Bool = false) {
        let app = TerminalApp.current
        if app != .terminal && app != .iterm {
            launchDirect(app, command: command, appearance: a, keepOpen: keepOpen)
            return
        }
        let cmd = escape(command)
        let prof = escape(a.profile.trimmingCharacters(in: .whitespaces))
        let source: String

        switch app {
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
            // Each setting in its own try so one failure does not block the others.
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
        default:
            return
        }

        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let msg = error[NSAppleScript.errorMessage] as? String ?? "\(error)"
            let appName = app.displayName
            showError(String(localized: "The terminal could not be opened:\n\(msg)\n\nCheck System Settings › Privacy & Security › Automation to make sure ArtistSSH is allowed to control \(appName)."))
        }
    }

    /// Starts terminals without AppleScript via `open -na <App> --args …`.
    private static func launchDirect(_ app: TerminalApp, command: String, appearance a: TerminalAppearance, keepOpen: Bool) {
        guard let url = app.appURL else { return }
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let script = keepOpen ? command + "; exec \(shellQuote(shell)) -l" : command
        let run = [shell, "-lc", script]
        let font = a.fontName.trimmingCharacters(in: .whitespaces)
        let family = font.isEmpty ? "" : (NSFont(name: font, size: 12)?.familyName ?? font)
        var args: [String] = []

        switch app {
        case .ghostty:
            if !a.title.isEmpty { args.append("--title=\(a.title)") }
            if let c = a.colors {
                args += ["--background=\(hexString(c.background))", "--foreground=\(hexString(c.text))",
                         "--cursor-color=\(hexString(c.cursor))"]
            }
            if !family.isEmpty { args.append("--font-family=\(family)") }
            if a.fontSize > 0 { args.append("--font-size=\(a.fontSize)") }
            if a.columns > 0 { args.append("--window-width=\(a.columns)") }
            if a.rows > 0 { args.append("--window-height=\(a.rows)") }
            args += ["-e"] + run
        case .kitty:
            if !a.title.isEmpty { args += ["--title", a.title] }
            if let c = a.colors {
                args += ["-o", "background=\(hexString(c.background))", "-o", "foreground=\(hexString(c.text))",
                         "-o", "cursor=\(hexString(c.cursor))"]
            }
            if !family.isEmpty { args += ["-o", "font_family=\(family)"] }
            if a.fontSize > 0 { args += ["-o", "font_size=\(a.fontSize)"] }
            if a.columns > 0 && a.rows > 0 {
                args += ["-o", "remember_window_size=no",
                         "-o", "initial_window_width=\(a.columns)c", "-o", "initial_window_height=\(a.rows)c"]
            }
            args += run
        case .alacritty:
            if !a.title.isEmpty { args += ["--title", a.title] }
            if let c = a.colors {
                args += ["-o", "colors.primary.background=\"\(hexString(c.background))\"",
                         "-o", "colors.primary.foreground=\"\(hexString(c.text))\"",
                         "-o", "colors.cursor.cursor=\"\(hexString(c.cursor))\""]
            }
            if !family.isEmpty { args += ["-o", "font.normal.family=\"\(family)\""] }
            if a.fontSize > 0 { args += ["-o", "font.size=\(a.fontSize).0"] }
            if a.columns > 0 && a.rows > 0 {
                args += ["-o", "window.dimensions.columns=\(a.columns)", "-o", "window.dimensions.lines=\(a.rows)"]
            }
            args += ["-e"] + run
        case .wezterm:
            if let c = a.colors {
                args += ["--config", "colors={background=\"\(hexString(c.background))\",foreground=\"\(hexString(c.text))\",cursor_bg=\"\(hexString(c.cursor))\"}"]
            }
            if a.fontSize > 0 { args += ["--config", "font_size=\(a.fontSize).0"] }
            if a.columns > 0 { args += ["--config", "initial_cols=\(a.columns)"] }
            if a.rows > 0 { args += ["--config", "initial_rows=\(a.rows)"] }
            args += ["start", "--"] + run
        case .embedded, .terminal, .iterm:
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-na", url.path, "--args"] + args
        do {
            try process.run()
        } catch {
            showError(String(localized: "\(app.displayName) could not be started:\n\(error.localizedDescription)"))
        }
    }

    /// 0xRRGGBB → AppleScript color {r, g, b} with 16 bits per channel.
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
