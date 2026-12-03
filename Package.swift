// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LatRu",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "LatRu", targets: ["LatRu"])
    ],
    targets: [
        .target(name: "LatRuCore"),
        .executableTarget(name: "LatRu", dependencies: ["LatRuCore"]),
        .testTarget(name: "LatRuCoreTests", dependencies: ["LatRuCore"])
    ]
)
