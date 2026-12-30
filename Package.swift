// swift-tools-version:6.0
// The app's rules (SlabWatch/Core) as a small package, so `swift test` can check them without a simulator.
// The iPhone app compiles the same files.
import PackageDescription

let package = Package(
    name: "SlabCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(name: "SlabCore", path: "SlabWatch/Core", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "SlabCoreTests", dependencies: ["SlabCore"], path: "Tests/SlabCoreTests",
                    swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
