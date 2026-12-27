import Foundation

/// Look of a terminal window. Built-in designs (id "builtin.…") are read-only,
/// custom designs are stored in designs.json.
struct TerminalDesign: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var name = String(localized: "New Design")
    /// true: leave the terminal profile unchanged (only the base profile is applied, if set).
    var keepProfile = false
    /// Terminal/iTerm profile applied before the design's own settings (optional).
    var baseProfile = ""
    var background = "#000000"
    var text = "#F2F2F2"
    var bold = "#FFFFFF"
    var cursor = "#BFBFBF"
    var fontName = "Monaco"
    var fontSize = 13
    var columns = 140
    var rows = 40

    var isBuiltIn: Bool { id.hasPrefix("builtin.") }

    static let standardID = "builtin.standard"
    static let profileID = "builtin.profile"

    static let builtIns: [TerminalDesign] = {
        var standard = TerminalDesign()
        standard.id = standardID
        standard.name = String(localized: "ArtistSSH Default")

        var profile = TerminalDesign()
        profile.id = profileID
        profile.name = String(localized: "Terminal Profile (unchanged)")
        profile.keepProfile = true
        profile.background = "#FFFFFF"
        profile.text = "#000000"
        profile.bold = "#000000"
        profile.cursor = "#7F7F7F"
        return [standard, profile]
    }()

    /// Color templates for new custom designs.
    static let templates: [TerminalDesign] = [
        template(String(localized: "Green on Black"), "#000000", "#28FE14", "#28FE14", "#38FE27"),
        template(String(localized: "Ocean"), "#224FBC", "#FFFFFF", "#FFFFFF", "#7F7F7F"),
        template(String(localized: "Grass"), "#13773D", "#FFF0A5", "#FFB03B", "#8E2800"),
        template(String(localized: "Black on White"), "#FFFFFF", "#000000", "#000000", "#7F7F7F"),
        template("Novel", "#DFDBC3", "#3B2322", "#3B2322", "#3A2322"),
        template("Solarized Dark", "#002B36", "#839496", "#93A1A1", "#93A1A1"),
    ]

    private static func template(_ name: String, _ bg: String, _ fg: String, _ bold: String, _ cursor: String) -> TerminalDesign {
        var d = TerminalDesign()
        d.id = "template.\(name)"
        d.name = name
        d.background = bg
        d.text = fg
        d.bold = bold
        d.cursor = cursor
        return d
    }

    func appearance(title: String) -> TerminalAppearance {
        var a = TerminalAppearance(profile: baseProfile, title: title)
        guard !keepProfile else { return a }
        a.colors = (hexValue(background), hexValue(text), hexValue(bold), hexValue(cursor))
        a.fontName = fontName
        a.fontSize = fontSize
        a.columns = columns
        a.rows = rows
        return a
    }
}

/// What the launcher applies to a new terminal window; empty values or 0 = leave unchanged.
struct TerminalAppearance {
    var profile = ""
    var colors: (background: UInt32, text: UInt32, bold: UInt32, cursor: UInt32)? = nil
    var columns = 0
    var rows = 0
    var fontName = ""
    var fontSize = 0
    var title = ""
}

func hexValue(_ hex: String) -> UInt32 {
    UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "# ")), radix: 16) ?? 0
}

func hexString(_ value: UInt32) -> String {
    String(format: "#%06X", value & 0xFFFFFF)
}
