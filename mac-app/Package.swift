// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Aer",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "AerCore"),
        .executableTarget(name: "Aer", dependencies: ["AerCore"]),
        .testTarget(name: "AerCoreTests", dependencies: ["AerCore"]),
        .testTarget(name: "AerTests", dependencies: ["Aer", "AerCore"]),
    ]
)
