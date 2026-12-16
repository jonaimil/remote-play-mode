// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "RemotePlayMode",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "RemotePlayModeCore"),
        .executableTarget(name: "RemotePlayMode", dependencies: ["RemotePlayModeCore"]),
        .testTarget(name: "RemotePlayModeCoreTests", dependencies: ["RemotePlayModeCore"]),
    ]
)
