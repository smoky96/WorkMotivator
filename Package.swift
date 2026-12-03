// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WorkMotivator",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "WorkMotivatorCore", targets: ["WorkMotivatorCore"]),
        .executable(name: "WorkMotivatorApp", targets: ["WorkMotivatorApp"])
    ],
    targets: [
        .target(
            name: "WorkMotivatorCore"
        ),
        .executableTarget(
            name: "WorkMotivatorApp",
            dependencies: ["WorkMotivatorCore"]
        ),
        .testTarget(
            name: "WorkMotivatorCoreTests",
            dependencies: ["WorkMotivatorCore"]
        )
    ]
)
