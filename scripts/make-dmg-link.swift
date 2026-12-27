// Creates the "Privacy & Security" link for the DMG window: a .webloc file that opens
// System Settings › Privacy & Security, where "Open Anyway" unblocks the app on first launch.
// A link instead of a script: Gatekeeper would block an unsigned script as well.
// Usage: swift scripts/make-dmg-link.swift <output-file.webloc>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let target = "x-apple.systempreferences:com.apple.preference.security"
let data = try PropertyListSerialization.data(fromPropertyList: ["URL": target], format: .xml, options: 0)
try data.write(to: out)

// Show the System Settings icon instead of the generic link icon
let icon = NSWorkspace.shared.icon(forFile: "/System/Applications/System Settings.app")
guard NSWorkspace.shared.setIcon(icon, forFile: out.path, options: []) else {
    FileHandle.standardError.write("Could not set the icon of \(out.path)\n".data(using: .utf8)!)
    exit(1)
}
