import AppKit

/// Sprache der App. Gespeichert wird sie wie in Systemeinstellungen › Sprache & Region › Apps
/// (AppleLanguages in der Domain der App); wirksam nach einem Neustart.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, en, de
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: String(localized: "System Language")
        case .en: "English"
        case .de: "Deutsch"
        }
    }

    /// Eingestellte Sprache (nur die app-eigene Einstellung, nicht die globale Liste).
    static var current: AppLanguage {
        let domain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
        guard let first = (domain["AppleLanguages"] as? [String])?.first else { return .system }
        if first.hasPrefix("de") { return .de }
        if first.hasPrefix("en") { return .en }
        return .system
    }

    func apply() {
        if self == .system {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([rawValue], forKey: "AppleLanguages")
        }
    }

    /// Startet die App neu, damit die neue Sprache geladen wird.
    @MainActor
    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? process.run()
        NSApp.terminate(nil)
    }
}

@MainActor
final class LanguageState: ObservableObject {
    @Published var selection = AppLanguage.current
    @Published var askRestart = false
}
