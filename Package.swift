// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "Hudini",
    // macOS 15 is raylib-swift's floor, for the Mutex that guards SetTraceLogCallback.
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "Hudini", targets: ["Hudini"]),
    ],
    dependencies: [
        .package(url: "https://github.com/tonytins/raylib-swift", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.5.0"),
    ],
    targets: [
        .target(
            name: "Hudini",
            dependencies: [
                .product(name: "Raylib", package: "raylib-swift"),
            ]
        ),
        .testTarget(
            name: "HudiniTests",
            dependencies: [
                "Hudini",
                .product(name: "Raylib", package: "raylib-swift"),
            ],
            // Most tests drive the main-actor drawing types, so the whole target runs there.
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
