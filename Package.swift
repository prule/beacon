// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Beacon",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Beacon", path: "Sources/Beacon")
    ],
    swiftLanguageVersions: [.v5]
)
