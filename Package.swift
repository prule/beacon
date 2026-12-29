// swift-tools-version: 6.0
import PackageDescription

// A warning fails the build, for this package's own targets only.
let strict: [SwiftSetting] = [.unsafeFlags(["-warnings-as-errors"])]

let package = Package(
    name: "Beacon",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Beacon", path: "Sources/Beacon", swiftSettings: strict),
        // Swift Testing ships with the Command Line Tools, so `swift test`
        // needs no Xcode. Tests `@testable import` the executable target.
        .testTarget(
            name: "BeaconTests",
            dependencies: ["Beacon"],
            path: "Tests/BeaconTests",
            swiftSettings: strict
        ),
    ]
)
