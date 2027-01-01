// swift-tools-version: 6.3

// Hudini's demos, a package of their own so that games depending on Hudini never see or build them.
// It uses the Hudini checkout it sits in. Run it from the repository's root with
// `swift run --package-path Demo hudini-demo`.

import PackageDescription

let package = Package(
    name: "HudiniDemo",
    platforms: [.macOS(.v15)],
    dependencies: [
        // The name keeps the product reference below working whatever the checkout's folder is called.
        .package(name: "Hudini", path: ".."),
        .package(url: "https://github.com/tonytins/raylib-swift", branch: "main"),
        .package(url: "https://github.com/tonytins/swift-cst.git", from: "0.3.2"),
    ],
    targets: [
        .executableTarget(
            name: "hudini-demo",
            dependencies: [
                .product(name: "Hudini", package: "Hudini"),
                .product(name: "Raylib", package: "raylib-swift"),
                .product(name: "SwiftCST", package: "swift-cst"),
            ],
            resources: [
                .copy("Resources/appearance.xml"),
                .copy("Resources/chatdialog.uix"),
                .copy("Resources/city"),
                .copy("Resources/controlpanel.uix"),
                .copy("Resources/debugbar.uis"),
                .copy("Resources/fonts"),
                .copy("Resources/lemonadestand.uis"),
                .copy("Resources/menu.uix"),
                .copy("Resources/menuentry.uix"),
                .copy("Resources/modes.uix"),
                .copy("Resources/movelot.uix"),
                .copy("Resources/opal"),
                .copy("Resources/panel"),
                .copy("Resources/pearos"),
                .copy("Resources/stand"),
                .copy("Resources/standwindow.uix"),
                .copy("Resources/station"),
                .copy("Resources/uitext")
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        // Checks of the demo's own content and rules, such as its text and the station's timetable, which don't need a
        // window.
        .testTarget(
            name: "DemoTests",
            dependencies: [
                "hudini-demo",
                .product(name: "Hudini", package: "Hudini"),
                .product(name: "SwiftCST", package: "swift-cst"),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
