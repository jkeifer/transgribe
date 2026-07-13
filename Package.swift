// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "Transgribe",
    platforms: [
        .macOS("14.2"),
    ],
    products: [
        .executable(name: "gribe", targets: ["Gribe"]),
        .library(name: "TransgribeCore", targets: ["TransgribeCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0"),
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "1.0.0"),
        .package(url: "https://github.com/FluidInference/FluidAudio.git", from: "0.15.5"),
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", from: "0.58.0"),
        .package(url: "https://github.com/nicklockwood/SwiftFormat", from: "0.55.0"),
    ],
    targets: [
        .executableTarget(
            name: "Gribe",
            dependencies: [
                "TransgribeCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "Sources/Gribe",
            plugins: [
                .plugin(name: "GitInfoPlugin"),
                .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins"),
            ]
        ),
        .target(
            name: "TransgribeCore",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit"),
                .product(name: "FluidAudio", package: "FluidAudio"),
            ],
            path: "Sources/TransgribeCore",
            plugins: [
                .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins"),
            ]
        ),
        .testTarget(
            name: "TransgribeCoreTests",
            dependencies: ["TransgribeCore"],
            path: "Tests/TransgribeCoreTests",
            plugins: [
                .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins"),
            ]
        ),
        .plugin(
            name: "GitInfoPlugin",
            capability: .buildTool()
        ),
    ]
)
