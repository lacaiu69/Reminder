// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RemindersOrb",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(
            name: "RemindersOrb",
            targets: ["RemindersOrb"]
        )
    ],
    targets: [
        .target(
            name: "RemindersOrb",
            path: "Sources/RemindersOrb",
            resources: [
                .process("Metal/RemindersShader.metal")
            ]
        )
    ]
)
