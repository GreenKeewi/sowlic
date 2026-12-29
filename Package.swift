// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sowlic",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SowlicCore"),
        .executableTarget(name: "Sowlic", dependencies: ["SowlicCore"]),
        .testTarget(name: "SowlicCoreTests", dependencies: ["SowlicCore"]),
    ]
)
