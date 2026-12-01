// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Barkley",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(name: "Barkley", path: "Sources/Barkley"),
    ]
)
