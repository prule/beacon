// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Beacon",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Beacon", path: "Sources/Beacon"),
        // Swift Testing ships with the Command Line Tools, so `swift test`
        // needs no Xcode. Tests `@testable import` the executable target.
        .testTarget(
            name: "BeaconTests",
            dependencies: ["Beacon"],
            path: "Tests/BeaconTests"
        ),
    ],
    swiftLanguageVersions: [.v5]
)
