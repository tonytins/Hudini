// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "LemonadeStand",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/tonytins/Hudini", branch: "main"),
        .package(url: "https://github.com/tonytins/raylib-swift", branch: "main"),
    ],
    targets: [
        .executableTarget(
            name: "LemonadeStand",
            dependencies: [
                .product(name: "Hudini", package: "Hudini"),
                .product(name: "Raylib", package: "raylib-swift"),
            ],
            resources: [.copy("Windows")],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
