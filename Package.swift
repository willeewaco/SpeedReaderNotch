// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SpeedReaderNotch",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "SpeedReaderNotch",
            path: "Sources/SpeedReaderNotch"
        ),
        .testTarget(
            name: "SpeedReaderNotchTests",
            dependencies: ["SpeedReaderNotch"],
            path: "Tests/SpeedReaderNotchTests"
        ),
    ]
)
