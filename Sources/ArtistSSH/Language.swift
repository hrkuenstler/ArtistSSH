import AppKit
import SwiftUI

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

/// Gemeinsamer Zustand für die Sprachauswahl im Menü "ArtistSSH" und in der Seitenleiste.
@MainActor
final class LanguageState: ObservableObject {
    static let shared = LanguageState()

    @Published private(set) var selection = AppLanguage.current

    /// Speichert die Sprache und bietet einen Neustart an.
    func select(_ language: AppLanguage) {
        guard language != selection else { return }
        selection = language
        language.apply()

        let alert = NSAlert()
        alert.messageText = String(localized: "Change Language")
        alert.informativeText = String(localized: "The new language is used after ArtistSSH restarts.")
        alert.addButton(withTitle: String(localized: "Restart Now"))
        alert.addButton(withTitle: String(localized: "Later"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            AppLanguage.relaunch()
        }
    }
}

/// Untermenü "Sprache" für das Menü "ArtistSSH".
struct LanguageMenu: View {
    @ObservedObject private var language = LanguageState.shared

    var body: some View {
        Menu("Language") {
            ForEach(AppLanguage.allCases) { lang in
                Button {
                    language.select(lang)
                } label: {
                    if lang == language.selection {
                        Label(lang.displayName, systemImage: "checkmark")
                    } else {
                        Text(verbatim: lang.displayName)
                    }
                }
            }
        }
        // Im Modus mit eigenem Datenordner kommt die Sprache aus den Startargumenten
        .disabled(AppEnvironment.isCustomDataDir)
    }
}
