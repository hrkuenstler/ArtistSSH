import Foundation

/// Log file of one session: the terminal output as readable text. Every session gets a new file
/// "<name>-<yyyy-MM-dd_HH-mm-ss>.log"; existing files are never overwritten.
@MainActor
final class SessionLog {
    static let defaultsKey = "logSessions"

    static var isEnabled: Bool { AppEnvironment.defaults.bool(forKey: defaultsKey) }

    /// ~/Library/Logs/ArtistSSH
    static let directory: URL = {
        if let custom = AppEnvironment.customDataDir { return custom.appendingPathComponent("Logs", isDirectory: true) }
        return FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/ArtistSSH", isDirectory: true)
    }()

    static func createDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
    }

    let url: URL
    private var file: FileHandle?
    private var text = PlainTextFilter()

    init(name: String) throws {
        try Self.createDirectory()
        let base = "\(Self.fileName(name))-\(Self.timestamp("yyyy-MM-dd_HH-mm-ss"))"
        var candidate = Self.directory.appendingPathComponent(base + ".log")
        var number = 2
        while true {
            // O_EXCL: fails if the file exists. Only the user may read logs.
            let fd = Darwin.open(candidate.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
            if fd >= 0 {
                file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
                break
            }
            guard errno == EEXIST else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            candidate = Self.directory.appendingPathComponent("\(base)-\(number).log")
            number += 1
        }
        url = candidate
        write("# \(name) – \(Self.timestamp("yyyy-MM-dd HH:mm:ss"))\n")
    }

    func append(_ bytes: ArraySlice<UInt8>) {
        guard file != nil else { return }
        write(text.process(bytes))
    }

    func finish() {
        guard file != nil else { return }
        write(text.finish() + "# \(Self.timestamp("yyyy-MM-dd HH:mm:ss"))\n")
        try? file?.close()
        file = nil
    }

    private func write(_ s: String) {
        guard !s.isEmpty else { return }
        try? file?.write(contentsOf: Data(s.utf8))
    }

    private static func timestamp(_ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f.string(from: Date())
    }

    /// Connection name without characters that are not allowed or awkward in file names.
    private static func fileName(_ name: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:").union(.whitespacesAndNewlines).union(.controlCharacters)
        let clean = name.components(separatedBy: bad).filter { !$0.isEmpty }.joined(separator: "_")
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return clean.isEmpty ? "session" : String(clean.prefix(60))
    }
}

/// Turns terminal output into plain text: removes escape sequences and applies the editing within
/// a line (backspace, carriage return, cursor movement), so corrected input appears as on screen.
/// Full-screen programs (vim, htop, tmux) have no meaningful line output and are only noted.
struct PlainTextFilter {
    private enum State { case text, escape, escapeSkip, csi, string, stringEscape }

    static let fullScreenNote = "[full-screen program]"

    private var state = State.text
    private var parameters = ""
    private var line: [Unicode.Scalar] = []
    private var column = 0
    private var utf8: [UInt8] = []
    private var fullScreen = false

    /// Returns the lines completed by these bytes.
    mutating func process(_ bytes: ArraySlice<UInt8>) -> String {
        var out = ""
        for b in bytes { step(b, &out) }
        return out
    }

    /// Returns the unfinished last line.
    mutating func finish() -> String {
        guard !line.isEmpty else { return "" }
        var out = ""
        newLine(&out)
        return out
    }

    private mutating func step(_ b: UInt8, _ out: inout String) {
        switch state {
        case .string:   // OSC, DCS …: up to BEL or ESC \
            if b == 0x07 || b == 0x18 || b == 0x1a { state = .text } else if b == 0x1b { state = .stringEscape }
        case .stringEscape:
            state = .text
            if b != UInt8(ascii: "\\") {
                state = .escape
                step(b, &out)
            }
        case .escape:
            switch b {
            case UInt8(ascii: "["): state = .csi; parameters = ""
            case UInt8(ascii: "]"), UInt8(ascii: "P"), UInt8(ascii: "X"), UInt8(ascii: "^"), UInt8(ascii: "_"): state = .string
            case 0x20...0x2f: state = .escapeSkip   // e.g. ESC ( B
            case 0x1b: break
            default: state = .text
            }
        case .escapeSkip:
            if !(0x20...0x2f).contains(b) { state = .text }
        case .csi:
            switch b {
            case 0x1b: state = .escape
            case 0x20...0x3f: if parameters.count < 64 { parameters.unicodeScalars.append(Unicode.Scalar(b)) }
            case 0x40...0x7e:
                state = .text
                control(b, &out)
            default: break
            }
        case .text:
            switch b {
            case 0x1b: utf8 = []; state = .escape
            case 0x0a: if !fullScreen { newLine(&out) }
            case 0x0d: column = 0
            case 0x08: column = max(0, column - 1)
            case 0x09: put("\t")
            case 0..<0x20, 0x7f: break
            case 0x20..<0x7f: put(Unicode.Scalar(b))
            default: multibyte(b)
            }
        }
    }

    private mutating func multibyte(_ b: UInt8) {
        if b >= 0xc0 { utf8 = [] }
        utf8.append(b)
        let length = utf8[0] >= 0xf0 ? 4 : utf8[0] >= 0xe0 ? 3 : 2
        guard utf8.count == length || utf8[0] < 0xc0 else { return }
        put(String(decoding: utf8, as: UTF8.self).unicodeScalars.first ?? "\u{FFFD}")
        utf8 = []
    }

    private mutating func put(_ c: Unicode.Scalar) {
        guard !fullScreen else { return }
        pad(to: column)
        if column < line.count { line[column] = c } else { line.append(c) }
        column += 1
    }

    private mutating func pad(to count: Int) {
        while line.count < count { line.append(" ") }
    }

    private mutating func newLine(_ out: inout String) {
        while line.last == " " { line.removeLast() }
        out.unicodeScalars.append(contentsOf: line)
        out += "\n"
        line = []
        column = 0
    }

    private mutating func control(_ final: UInt8, _ out: inout String) {
        if parameters.hasPrefix("?") {
            let modes = parameters.dropFirst().split(separator: ";")
            guard modes.contains(where: { ["47", "1047", "1049"].contains($0) }) else { return }
            if final == UInt8(ascii: "h"), !fullScreen {
                if !line.isEmpty { newLine(&out) }
                out += Self.fullScreenNote + "\n"
                fullScreen = true
            } else if final == UInt8(ascii: "l"), fullScreen {
                fullScreen = false
                line = []
                column = 0
            }
            return
        }
        guard !fullScreen else { return }
        let first = Int(parameters.split(separator: ";", omittingEmptySubsequences: false).first ?? "")
        // Limited, so a server cannot make the line arbitrarily long
        let n = min(max(first ?? 1, 1), 1000)
        switch final {
        case UInt8(ascii: "C"): column = min(column + n, 10_000)
        case UInt8(ascii: "D"): column = max(0, column - n)
        case UInt8(ascii: "G"): column = n - 1
        case UInt8(ascii: "K"):
            switch first ?? 0 {
            case 1: for i in 0..<min(column + 1, line.count) { line[i] = " " }
            case 2: line = []
            default: if column < line.count { line.removeSubrange(column...) }
            }
        case UInt8(ascii: "J"): if (first ?? 0) == 0, column < line.count { line.removeSubrange(column...) }
        case UInt8(ascii: "P"): if column < line.count { line.removeSubrange(column..<min(column + n, line.count)) }
        case UInt8(ascii: "X"): for i in column..<max(column, min(column + n, line.count)) { line[i] = " " }
        case UInt8(ascii: "@"): if column < line.count { line.insert(contentsOf: Array(repeating: " ", count: n), at: column) }
        case UInt8(ascii: "H"), UInt8(ascii: "f"):
            // Cursor jumps to another line (e.g. "clear")
            if !line.isEmpty { newLine(&out) }
            column = 0
        default: break
        }
    }
}
