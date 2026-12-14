// swift-tools-version: 6.2
// Licensed under the MIT License. See LICENSE and THIRD_PARTY.md.
import PackageDescription

// Both engines declare the same binary target. Build the unmodified Otter
// library against the runtime already supplied by MaiaEmbedded instead.
let package = Package(
    name: "DemoOtter",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "OtterEmbedded", targets: ["OtterEmbedded"])],
    dependencies: [
        .package(path: "../../../SwiftChessTools"),
        .package(url: "https://github.com/Trickfest/MaiaEmbedded.git", exact: "2.2.0"),
    ],
    targets: [
        .target(
            name: "COtterRuntime",
            dependencies: [.product(name: "MaiaEmbedded", package: "MaiaEmbedded")],
            path: "Upstream/Sources/COtterRuntime",
            linkerSettings: [
                .linkedLibrary("c++"),
                .linkedFramework("CoreML"),
                .linkedFramework("Accelerate"),
            ]
        ),
        .target(
            name: "OtterEmbedded",
            dependencies: [
                "COtterRuntime",
                .product(name: "ChessCore", package: "SwiftChessTools"),
            ],
            path: "Upstream/Sources/OtterEmbedded",
            resources: [
                .copy("Resources/Policy.txt"),
                .copy("../../Resources/Models/model_fp16.onnx"),
                .copy("../../Notices/Otter-LICENSE.txt"),
            ]
        ),
    ]
)
