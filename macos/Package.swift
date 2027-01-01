// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DeepSeekBalance",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DeepSeekBalance", targets: ["DeepSeekBalance"]),
    ],
    targets: [
        .target(
            name: "DeepSeekBalanceCore",
            path: "Sources/DeepSeekBalanceCore"
        ),
        .executableTarget(
            name: "DeepSeekBalance",
            dependencies: ["DeepSeekBalanceCore"],
            path: "Sources/DeepSeekBalance"
        ),
        .testTarget(
            name: "DeepSeekBalanceCoreTests",
            dependencies: ["DeepSeekBalanceCore"],
            path: "Tests/DeepSeekBalanceCoreTests"
        ),
    ],
    swiftLanguageVersions: [.v5]
)
