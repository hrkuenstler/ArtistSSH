// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ArtistSSH",
    platforms: [.macOS(.v15)],
    dependencies: [
        // Terminal emulator for connections opened inside the app
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", exact: "1.21.0")
    ],
    targets: [
        .executableTarget(name: "ArtistSSH",
                          dependencies: [.product(name: "SwiftTerm", package: "SwiftTerm")],
                          path: "Sources/ArtistSSH")
    ],
    swiftLanguageModes: [.v5]
)
