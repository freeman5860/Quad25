// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Quad25",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "Quad25Core", targets: ["Quad25Core"]),
        .executable(name: "Quad25", targets: ["Quad25App"])
    ],
    targets: [
        .target(
            name: "Quad25Core",
            path: "Sources/Quad25Core"
        ),
        .executableTarget(
            name: "Quad25App",
            dependencies: ["Quad25Core"],
            path: "Sources/Quad25App"
        ),
        .testTarget(
            name: "Quad25Tests",
            dependencies: ["Quad25Core"],
            path: "Tests/Quad25Tests"
        )
    ]
)
