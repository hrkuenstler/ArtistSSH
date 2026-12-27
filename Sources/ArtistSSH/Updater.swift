import AppKit
import SwiftUI

/// Checks GitHub for a newer release. Only the public "latest release" API is called;
/// nothing is downloaded or installed automatically, the user gets a link to the download.
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    private static let latestAPI = URL(string: "https://api.github.com/repos/hrkuenstler/ArtistSSH/releases/latest")!
    private static let autoKey = "checkForUpdatesAutomatically"
    private static let lastCheckKey = "lastUpdateCheck"

    /// Automatic check at launch, at most once a day (default: on).
    @Published var automatic: Bool {
        didSet { AppEnvironment.defaults.set(automatic, forKey: Self.autoKey) }
    }
    @Published private(set) var isChecking = false

    private init() {
        automatic = AppEnvironment.defaults.object(forKey: Self.autoKey) as? Bool ?? true
    }

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Called at launch; silent unless a newer version exists.
    func checkAutomaticallyIfDue() {
        // Not with a custom data folder (demo, screenshots)
        guard automatic, !AppEnvironment.isCustomDataDir else { return }
        let last = AppEnvironment.defaults.object(forKey: Self.lastCheckKey) as? Date ?? .distantPast
        guard Date().timeIntervalSince(last) > 24 * 60 * 60 else { return }
        Task {
            // Give the app time to finish launching before an alert may appear
            try? await Task.sleep(for: .seconds(3))
            await check(userInitiated: false)
        }
    }

    /// userInitiated: also reports "up to date" and errors.
    func check(userInitiated: Bool) async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        do {
            let release = try await fetchLatest()
            AppEnvironment.defaults.set(Date(), forKey: Self.lastCheckKey)
            let latest = release.tagName.hasPrefix("v") ? String(release.tagName.dropFirst()) : release.tagName
            if Self.isNewer(latest, than: Self.currentVersion) {
                showUpdate(version: latest, page: release.htmlURL)
            } else if userInitiated {
                inform(String(localized: "ArtistSSH Is Up to Date"),
                       String(localized: "Version \(Self.currentVersion) is the newest version."))
            }
        } catch {
            if userInitiated {
                inform(String(localized: "Could Not Check for Updates"), error.localizedDescription)
            }
        }
    }

    private struct Release: Decodable {
        let tagName: String
        let htmlURL: URL
        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }

    private func fetchLatest() async throws -> Release {
        var request = URLRequest(url: Self.latestAPI, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ArtistSSH/\(Self.currentVersion)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let release = try JSONDecoder().decode(Release.self, from: data)
        // Only ever open release pages of this repository
        guard release.htmlURL.host == "github.com",
              release.htmlURL.path.hasPrefix("/hrkuenstler/ArtistSSH/releases/") else {
            throw URLError(.badServerResponse)
        }
        return release
    }

    /// Numeric comparison of dotted versions: "1.10.0" > "1.9.2".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private func showUpdate(version: String, page: URL) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Update Available")
        alert.informativeText = String(localized: "ArtistSSH \(version) is available. You have version \(Self.currentVersion).")
        alert.addButton(withTitle: String(localized: "Download"))
        alert.addButton(withTitle: String(localized: "Later"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(page)
        }
    }

    private func inform(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate()
        alert.runModal()
    }
}

/// Menu items "Check for Updates…" and the automatic check toggle.
struct UpdateMenuItems: View {
    @ObservedObject private var updater = Updater.shared

    var body: some View {
        Button("Check for Updates…") {
            Task { await updater.check(userInitiated: true) }
        }
        .disabled(updater.isChecking)
        Toggle("Check for Updates Automatically", isOn: $updater.automatic)
    }
}
