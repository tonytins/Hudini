# Getting Started

Go from an empty package to a window that asks for a name and answers.

@Metadata {
    @PageImage(purpose: card, source: "getting-started", alt: "A window asking for the player's name.")
}

## Overview

This is what you'll have at the end. It drags by its title bar, takes typing, and answers to Enter
or a click on Save.

![A window titled New Player, which asks: What should we call you? It has a text field and a Save button.](getting-started)

You need Swift 6.3 or later, and on a Mac, macOS 15 or later. On Linux, raylib is compiled from
source, so install the X11 and OpenGL headers first. On Ubuntu:

```sh
sudo apt-get install libx11-dev libxrandr-dev libxinerama-dev \
    libxcursor-dev libxi-dev libxext-dev libgl1-mesa-dev
```

The finished game also needs `libxml2.so.2` there, which Foundation reads documents with.

### Create a package

Make a folder for the game, and a package in it:

```sh
mkdir MyGame
cd MyGame
swift package init --type executable
```

Replace `Package.swift` with this. It adds Hudini, and raylib-swift, which opens the game's window
and draws the rest of the game:

```swift
// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "MyGame",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/tonytins/Hudini", branch: "main"),
        .package(url: "https://github.com/tonytins/raylib-swift", branch: "main"),
    ],
    targets: [
        .executableTarget(
            name: "MyGame",
            dependencies: [
                .product(name: "Hudini", package: "Hudini"),
                .product(name: "Raylib", package: "raylib-swift"),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
```

The last setting puts your code on the main actor, where raylib and Hudini draw. Without it, each
type and function of yours that draws needs `@MainActor`.

### Describe the window

Empty `Sources/MyGame/MyGame.swift`, rename it `main.swift`, and start it with what it needs and a
document:

@Snippet(path: "GettingStarted", slice: "imports")

@Snippet(path: "GettingStarted", slice: "document")

A document says what's in the window and where. Each control has a name, which is how your code
finds it. `heading` is one of the styles that are always there, along with `value`, `dim`,
`primary`, `good`, and `warning`.

The `<Form>` ties the field and the button together, so that Enter in the field does the same as a
click on Save. Being the form's `default`, Save is also filled with the accent color, which tells the
player it's the way on.

> Tip: The document is in the code here so there's one file to copy. In a game, keep each one in a
> file ending in `.uix` and read it with ``UIScript/init(contentsOf:appearance:)``. You can then move
> a button without touching Swift.

### Open it

Next, open the game's window, read the document, and wrap it in a frame:

@Snippet(path: "GettingStarted", slice: "setup")

- ``UIScript`` reads the document, and throws an error that says what's wrong and on which line if
  it can't.
- ``UIView`` makes the controls and keeps what's typed in them.
- ``WindowFrame`` gives them a title bar and a close button, and lets the player drag them.

``UIView/focus(named:)`` gives the field the keyboard, so the player can type at once.
`SetExitKey(.null)` stops raylib from quitting the game when someone presses Escape, which a window
may want for itself.

### Answer the player

Last comes the loop every raylib game has. Each frame, update the window, handle what it reports,
then draw:

@Snippet(path: "GettingStarted", slice: "loop")

``WindowFrame/updateWindow(in:)`` reads the mouse and keyboard, and returns what the player did.
What it means is up to you: here, a submitted form changes the greeting, and the close button ends
the game. Draw the tooltip after everything else, so nothing covers it.

Run it with `swift run`, type a name, and press Enter:

![The same window, now saying: Welcome, Maya! The Save button shows that Enter presses it.](getting-started-welcome)

Save now shows the key that presses it. Hudini does that once someone uses the keyboard.

### Where to go from here

- <doc:/tutorials/Hudini> builds a small game, a step at a time.
- <doc:How-a-Frame-Works> explains the loop, and how to keep a click on a window out of your game's world.
- <doc:Using-Controls> goes through everything you can put in a window.
- <doc:Managing-Windows> is for when there's more than one.
- <doc:Designing-a-Good-Interface> makes them easy to read, and <doc:Themes-and-Appearances> makes them yours.
- To see more of what's possible, run Hudini's demo from
  [its repository](https://github.com/tonytins/Hudini) with
  `swift run --package-path Demo hudini-demo`.
