import SwiftUI

extension View {
    /// Clear divider below the toolbar above scrolling content. macOS 26 draws no line there
    /// otherwise (even .hard only shows it while scrolling), hence a fixed divider.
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


/// Optional custom data folder (launch with `--data-dir <path>`), e.g. for screenshots with
/// sample data. Settings are then stored separately as well.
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
