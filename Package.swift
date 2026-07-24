// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "fridge-node",
    products: [
        .library(
            name: "FridgeCore",
            targets: ["FridgeCore"]
        ),
    ],
    targets: [
        .target(
            name: "FridgeCore"
        ),
        .testTarget(
            name: "FridgeCoreTests",
            dependencies: ["FridgeCore"]
        ),
    ]
)
