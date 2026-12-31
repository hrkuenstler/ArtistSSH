import AppKit
import SwiftTerm

/// A connection running in the app: an ssh process in a pseudo-terminal plus its terminal view.
/// The session owns the view, so output continues while another connection is selected.
@MainActor
final class SSHSession: NSObject, Identifiable {
    /// ID of the bookmark, or an own ID for sessions without one (~/.ssh/config, design test).
    let id: UUID
    let hasBookmark: Bool
    let name: String
    let command: String
    let closeOnExit: Bool
    let usesNameAsTitle: Bool
    let view: TerminalView

    private(set) var isRunning = true { willSet { changed() } }
    /// Title set by the remote side (OSC 0/2).
    private(set) var remoteTitle = "" { willSet { changed() } }
    /// true: the connection settings are shown instead of the terminal.
    var showsSettings = false { willSet { changed() } }
    /// Set when connecting: the terminal takes the keyboard focus as soon as it is visible.
    var wantsFocus = true

    private lazy var process = LocalProcess(delegate: self)
    private var started = false
    /// Log file; nil if logging was off when the session started.
    private(set) var log: SessionLog? { willSet { changed() } }
    private unowned let manager: SessionManager

    init(id: UUID, hasBookmark: Bool, name: String, command: String, design: TerminalDesign,
         closeOnExit: Bool, usesNameAsTitle: Bool, manager: SessionManager) {
        self.id = id
        self.hasBookmark = hasBookmark
        self.name = name
        self.command = command
        self.closeOnExit = closeOnExit
        self.usesNameAsTitle = usesNameAsTitle
        self.manager = manager
        view = TerminalView(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
        super.init()
        view.terminalDelegate = self
        // Option types characters such as @ [ ] | on many European keyboards
        view.optionAsMetaKey = false
        apply(design)
    }

    var title: String { usesNameAsTitle || remoteTitle.isEmpty ? name : remoteTitle }

    private func changed() { manager.objectWillChange.send() }

    /// Colors and font of the design; the size follows the window.
    func apply(_ design: TerminalDesign) {
        let size = CGFloat(design.fontSize)
        let font = NSFont(name: design.fontName, size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
        if view.font != font { view.font = font }
        view.nativeBackgroundColor = ThemeSwatch.nsColor(hexValue(design.background))
        view.nativeForegroundColor = ThemeSwatch.nsColor(hexValue(design.text))
        view.caretColor = ThemeSwatch.nsColor(hexValue(design.cursor))
        // Clears the colors cached for text already on screen
        view.colorChanged(source: view.getTerminal(), idx: nil)
        view.needsDisplay = true
    }

    /// Starts ssh; called once the view has its real size.
    func startIfNeeded() {
        guard !started else { return }
        started = true
        if SessionLog.isEnabled {
            do {
                log = try SessionLog(name: name)
            } catch {
                let message = String(localized: "The log file could not be created:\n\(error.localizedDescription)")
                DispatchQueue.main.async { Launcher.showError(message) }
            }
        }
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        // Interactive login shell as in Terminal, so PATH, SSH_AUTH_SOCK etc. from .zshrc apply
        process.startProcess(executable: shell, args: ["-ilc", command], environment: Self.environment,
                             currentDirectory: NSHomeDirectory())
        if process.shellPid == 0 { isRunning = false }
    }

    /// Ends the process like closing a terminal window does (SIGHUP).
    func hangUp() {
        guard started, isRunning, process.shellPid > 0 else { return }
        let pid = process.shellPid
        let foreground = process.childfd >= 0 ? tcgetpgrp(process.childfd) : -1
        if foreground > 1, foreground != pid { killpg(foreground, SIGHUP) }
        kill(pid, SIGHUP)
        // Keeps the session alive until the process has been reaped
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if self.isRunning { kill(pid, SIGKILL) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { _ = self }
        }
    }

    private static let environment: [String] = {
        var env = ProcessInfo.processInfo.environment
        env["TERM"] = "xterm-256color"
        env["COLORTERM"] = "truecolor"
        env["TERM_PROGRAM"] = "ArtistSSH"
        env["TERM_PROGRAM_VERSION"] = nil
        if env["LANG"] == nil {
            // Apps started from the Finder have no LANG. Combinations such as en_DE do not exist.
            let locale = Locale.current
            let wanted = "\(locale.language.languageCode?.identifier ?? "en")_\(locale.region?.identifier ?? "US").UTF-8"
            let exists = FileManager.default.fileExists(atPath: "/usr/share/locale/\(wanted)")
            env["LANG"] = exists ? wanted : "en_US.UTF-8"
        }
        return env.map { "\($0.key)=\($0.value)" }
    }()
}

extension SSHSession: @preconcurrency LocalProcessDelegate {
    func processTerminated(_ source: LocalProcess, exitCode: Int32?) {
        isRunning = false
        // The last output may arrive just after the exit
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.log?.finish() }
        // exitCode is the raw wait status. 255 = ssh error, 127 = ssh not found:
        // keep the terminal so the message can be read.
        let status = exitCode ?? -1
        let exitedNormally = status >= 0 && status & 0x7f == 0
        let code = (status >> 8) & 0xff
        if closeOnExit, exitedNormally, code != 255, code != 127 {
            manager.remove(self)
        }
    }

    func dataReceived(slice: ArraySlice<UInt8>) {
        view.feed(byteArray: slice)
        log?.append(slice)
    }

    func getWindowSize() -> winsize {
        let terminal = view.getTerminal()
        return winsize(ws_row: UInt16(terminal.rows), ws_col: UInt16(terminal.cols), ws_xpixel: 0, ws_ypixel: 0)
    }
}

extension SSHSession: @preconcurrency TerminalViewDelegate {
    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        guard started, process.running, process.childfd >= 0 else { return }
        var size = getWindowSize()
        _ = PseudoTerminalHelpers.setWinSize(masterPtyDescriptor: process.childfd, windowSize: &size)
    }

    func setTerminalTitle(source: TerminalView, title: String) { remoteTitle = title }

    func send(source: TerminalView, data: ArraySlice<UInt8>) { process.send(data: data) }

    /// Links come from the server: only open web and mail addresses, no files or other apps.
    func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
        guard let url = URL(string: link),
              ["http", "https", "mailto"].contains(url.scheme?.lowercased() ?? "") else { return }
        NSWorkspace.shared.open(url)
    }

    // Servers may neither read nor write the clipboard (OSC 52)
    func clipboardRead(source: TerminalView) -> Data? { nil }
    func clipboardCopy(source: TerminalView, content: Data) {}

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func scrolled(source: TerminalView, position: Double) {}
    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
}

/// All connections open in the app, at most one per bookmark.
@MainActor
final class SessionManager: ObservableObject {
    static let shared = SessionManager()

    @Published private(set) var sessions: [SSHSession] = []
    /// Session the main window should select; reset by the window.
    @Published var revealed: UUID?

    var runningCount: Int { sessions.filter(\.isRunning).count }

    /// Sessions that do not belong to a saved connection.
    var otherSessions: [SSHSession] { sessions.filter { !$0.hasBookmark } }

    func session(for id: UUID?) -> SSHSession? { sessions.first { $0.id == id } }

    func open(_ bookmark: Bookmark, design: TerminalDesign) {
        open(id: bookmark.id, hasBookmark: true, name: bookmark.name, command: bookmark.commandLine,
             design: design, closeOnExit: bookmark.closeOnExit, usesNameAsTitle: bookmark.titleFromName)
    }

    /// Opens a command without a saved connection.
    func open(name: String, command: String, design: TerminalDesign, closeOnExit: Bool) {
        let id = otherSessions.first { $0.name == name && $0.command == command }?.id ?? UUID()
        open(id: id, hasBookmark: false, name: name, command: command,
             design: design, closeOnExit: closeOnExit, usesNameAsTitle: true)
    }

    /// Shows the session if it is still running, otherwise starts it (again).
    private func open(id: UUID, hasBookmark: Bool, name: String, command: String, design: TerminalDesign,
                      closeOnExit: Bool, usesNameAsTitle: Bool) {
        if let running = session(for: id), running.isRunning {
            running.wantsFocus = true
            running.showsSettings = false
        } else {
            let new = SSHSession(id: id, hasBookmark: hasBookmark, name: name, command: command, design: design,
                                 closeOnExit: closeOnExit, usesNameAsTitle: usesNameAsTitle, manager: self)
            if let i = sessions.firstIndex(where: { $0.id == id }) {
                sessions[i] = new
            } else {
                sessions.append(new)
            }
        }
        revealed = id
    }

    /// Disconnects if necessary and removes the terminal.
    func close(_ id: UUID) {
        guard let session = session(for: id) else { return }
        session.hangUp()
        remove(session)
    }

    func finishLogs() { sessions.forEach { $0.log?.finish() } }

    func remove(_ session: SSHSession) {
        sessions.removeAll { $0 === session }
    }
}

/// Asks before quitting while connections are open in the app.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let count = SessionManager.shared.runningCount
        guard count > 0 else {
            SessionManager.shared.finishLogs()
            return .terminateNow
        }
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "ArtistSSH"
        alert.informativeText = String(localized: "\(count) connection(s) are still open and will be closed.")
        alert.addButton(withTitle: String(localized: "Quit ArtistSSH"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return .terminateCancel }
        SessionManager.shared.finishLogs()
        return .terminateNow
    }
}
