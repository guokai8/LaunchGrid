// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "LaunchGrid",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LaunchGrid", targets: ["LaunchGrid"])
    ],
    targets: [
        .executableTarget(
            name: "LaunchGrid",
            path: "Sources/LaunchGrid"
        ),
        .testTarget(
            name: "LaunchGridTests",
            dependencies: ["LaunchGrid"],
            path: "Tests/LaunchGridTests"
        )
    ]
)
