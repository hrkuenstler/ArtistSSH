// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "SSHManager",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "SSHManager", path: "Sources/SSHManager")
    ],
    swiftLanguageModes: [.v5]
)
