import SwiftUI

extension View {
    /// Klare Trennlinie unter der Toolbar über scrollbarem Inhalt. macOS 26 zeichnet dort sonst
    /// keine Linie (auch .hard zeigt sie nur beim Scrollen), daher eine feste Trennlinie.
    @ViewBuilder
    func hardTopEdge() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.hard, for: .top)
                .safeAreaInset(edge: .top, spacing: 0) { Divider() }
        } else {
            self
        }
    }
}


/// Optionaler eigener Datenordner (Start mit `--data-dir <Pfad>`), z.B. für Screenshots mit
/// Beispieldaten. Dann werden auch Einstellungen getrennt gespeichert.
enum AppEnvironment {
    static let customDataDir: URL? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "--data-dir"), i + 1 < args.count else { return nil }
        return URL(fileURLWithPath: (args[i + 1] as NSString).expandingTildeInPath, isDirectory: true)
    }()

    static var isCustomDataDir: Bool { customDataDir != nil }

    static let defaults: UserDefaults = {
        if isCustomDataDir, let suite = UserDefaults(suiteName: "io.github.hrkuenstler.artistssh.custom-data") {
            return suite
        }
        return .standard
    }()
}
