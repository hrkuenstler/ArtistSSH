import AppKit
import SwiftUI

/// App language. Stored like System Settings › Language & Region › Applications does
/// (AppleLanguages in the app's domain); takes effect after a restart.
struct AppLanguage: Hashable, Identifiable {
    /// Language code as in the .lproj folder name; empty = system language.
    let code: String
    var id: String { code }

    static let system = AppLanguage(code: "")

    /// All bundled translations (folders Resources/<code>.lproj).
    static let codes = [
        "bg", "ca", "cs", "da", "de", "el", "en", "es", "et", "fi", "fr", "ga", "hr", "hu",
        "is", "it", "lt", "lv", "mt", "nb", "nl", "pl", "pt-PT", "ro", "sk", "sl", "sv", "uk",
    ]

    /// System language first, then all languages sorted by their own name.
    static let allCases: [AppLanguage] = [.system] + codes.map(AppLanguage.init(code:))
        .sorted { $0.displayName.compare($1.displayName, locale: Locale(identifier: "en")) == .orderedAscending }

    /// Name of the language in that language, e.g. "Deutsch", "Français", "Suomi".
    var displayName: String {
        guard !code.isEmpty else { return String(localized: "System Language") }
        let locale = Locale(identifier: code)
        let name = locale.localizedString(forIdentifier: code) ?? code
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    /// Selected language (only the app's own setting, not the global list).
    static var current: AppLanguage {
        let domain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
        guard let first = (domain["AppleLanguages"] as? [String])?.first else { return .system }
        let wanted = first == "no" || first.hasPrefix("no-") ? "nb" : first
        // Most specific match first: "pt-PT" before "pt", "de-DE" → "de"
        let match = codes.first { $0 == wanted }
            ?? codes.first { wanted.hasPrefix($0 + "-") }
            ?? codes.first { $0.hasPrefix(wanted + "-") }
        return match.map(AppLanguage.init(code:)) ?? .system
    }

    func apply() {
        if code.isEmpty {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        }
    }

    /// Relaunches the app so the new language is loaded.
    @MainActor
    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? process.run()
        NSApp.terminate(nil)
    }
}

/// Shared state of the language selection in the "Language" menu.
@MainActor
final class LanguageState: ObservableObject {
    static let shared = LanguageState()

    @Published private(set) var selection = AppLanguage.current

    /// Stores the language and offers a restart.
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

/// Items of the "Language" menu in the menu bar.
struct LanguageMenuItems: View {
    @ObservedObject private var language = LanguageState.shared

    var body: some View {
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
            // With a custom data folder the language comes from the launch arguments
            .disabled(AppEnvironment.isCustomDataDir)
            if lang == .system {
                Divider()
            }
        }
    }
}
