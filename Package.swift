// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Quadriday",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "FourQuadrantCore",
            targets: ["FourQuadrantCore"]
        ),
        .executable(
            name: "Quadriday",
            targets: ["Quadriday"]
        )
    ],
    targets: [
        .target(
            name: "FourQuadrantCore"
        ),
        .executableTarget(
            name: "Quadriday",
            dependencies: ["FourQuadrantCore"],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "FourQuadrantCoreTests",
            dependencies: ["FourQuadrantCore"]
        )
    ]
)
