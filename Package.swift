// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EnvSight",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "EnvSight", targets: ["EnvSight"]),
        .executable(name: "envsight-scan", targets: ["EnvSightScan"])
    ],
    targets: [
        .target(
            name: "EnvSightCore",
            path: "Sources/EnvSightCore"
        ),
        .executableTarget(
            name: "EnvSight",
            dependencies: ["EnvSightCore"],
            path: "Sources/EnvSight"
        ),
        .executableTarget(
            name: "EnvSightScan",
            dependencies: ["EnvSightCore"],
            path: "Sources/EnvSightScan"
        ),
        .executableTarget(
            name: "EnvSightCoreTests",
            dependencies: ["EnvSightCore"],
            path: "Tests/EnvSightCoreTests"
        )
    ]
)
