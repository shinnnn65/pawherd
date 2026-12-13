// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PawHerd",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "PawHerd",
            path: "Sources/PawHerd",
            resources: [.copy("Resources")]
        ),
        .testTarget(name: "PawHerdTests", dependencies: ["PawHerd"])
    ]
)
