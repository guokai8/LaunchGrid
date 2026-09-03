// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MicaPad",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MicaPad", targets: ["MicaPad"])
    ],
    targets: [
        .executableTarget(
            name: "MicaPad",
            path: "Sources/MicaPad"
        ),
        .testTarget(
            name: "MicaPadTests",
            dependencies: ["MicaPad"],
            path: "Tests/MicaPadTests"
        )
    ]
)
