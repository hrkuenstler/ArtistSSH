// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ArtistSSH",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "ArtistSSH", path: "Sources/ArtistSSH")
    ],
    swiftLanguageModes: [.v5]
)
