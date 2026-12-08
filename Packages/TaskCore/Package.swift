// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TaskCore",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
        .watchOS(.v11),
    ],
    products: [
        .library(
            name: "TaskCore",
            targets: ["TaskCore"]
        ),
        .executable(
            name: "civictask",
            targets: ["CivicTaskCLI"]
        ),
    ],
    targets: [
        .target(
            name: "TaskCore",
            swiftSettings: [
                .enableUpcomingFeature("ExistentialAny"),
            ]
        ),
        .executableTarget(
            name: "CivicTaskCLI",
            dependencies: ["TaskCore"]
        ),
        .testTarget(
            name: "TaskCoreTests",
            dependencies: ["TaskCore"]
        ),
    ]
)
