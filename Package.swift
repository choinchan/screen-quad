// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "screen-quad",
    products: [
        .library(name: "ScreenQuad", targets: ["ScreenQuad"]),
    ],
    targets: [
        .target(name: "ScreenQuad"),
        .testTarget(name: "ScreenQuadTests", dependencies: ["ScreenQuad"]),
    ]
)
