# Hudini 🪄

Hudini (HUD + Houdini) is a Swift interface library for games built with
[raylib-swift](https://github.com/tonytins/raylib-swift). It provides reusable
window frames, text controls, modal panels, a 2D viewport camera, and lightweight
form layout.

![A city game from the demo: a map under a palette of tools, a status bar, and a budget window in front.](Sources/Hudini/Hudini.docc/Resources/demo-city.png)

## Features

- Draggable and resizable windows with merged title bars and selectable toolbar items, which drag by their selected tab too
- Tabs that toolbar items switch, and a sidebar of panes, with no code of the game's
- A window manager with stacking, modal windows that stack and dim what's behind
  them, sheets over one window while the game goes on, minimizing, a work area that keeps windows clear of panels, and a handler for
  each window
- Main menus, desktops, and a game's own panels from one document that takes the whole screen, with windows over it
- A global menu bar, as a desktop has, showing the host's menus and those of the
  window in front, with hotkeys, shortcuts, checks, and disabled items, or a menu
  bar inside each window instead, as Windows has, whichever the host chooses, and
  status items at the global bar's right end
- Bottom-left icon toolbar with host-owned selection and custom icon drawing
- Editable window titles with optional validation
- Single-line and multiline text fields, with paste, copy, and cut
- Scrollable plain-text lists and text areas, with their own scroll bars, and lists to
  choose from with the mouse or arrow keys
- Forms that Enter, a button, or a double-click submits as one, with their fields' text
- Default and cancel buttons that Enter and Escape press, and Tab to move between controls
- Grids that lay out controls in cells of one size, such as a palette of buttons,
  with buttons the host can draw itself
- Pop-up lists to pick from, which can leave their window and work from the keyboard
- Pages of controls longer than their window, which scroll with the wheel, a bar, or the keyboard
- The whole interface drawn larger, from 100% to 300%, for people who can't read small text
- Boxes that group what belongs together, and follow a stack as its words change
- Stacks that lay out rows and columns by their words, with text that wraps or
  shortens, and pictures from the game's own data
- Appearances: one document holding the images, styles, fonts, scroll bar art, and light and dark themes a game's windows share, which any window can override
- Tooltips, checkboxes, value sliders with steps and the keyboard, and progress bars
- Panels that swap by mode, sit inside each other, or open in their own window
- Confirmation and notice panels
- Button rows with hit testing and enabled states
- Snapshots of what windows and views show: each control's name, kind, place on the screen, text, and state, and where a list's rows are, for a script or an agent checking a game without reading pixels
- A 2D camera with pointer-centered zoom and coordinate conversion
- Declarative, vertically stacked form layout
- Per-interface themes with colors, a font, text sizes, rounded corners, and glossy title bars
- A reader for [UIScript](docs/uiscript/README.md), a draft XML format (`.uix`) describing resources, styles, visuals, and controls. Hudini keeps its [spec](docs/uiscript/UIX.md), and reads all of it but submenus
- `UIView`, which builds, updates, and draws a document's controls. It was called
  `UIScriptView`, a name that still works but is deprecated. A game that also imports
  UIKit writes `Hudini.UIView`.
- A reader for Maxis' `.uis` interface files, whose `.cst` text tables
  [SwiftCST](https://github.com/tonytins/swift-cst) reads

## Requirements

- Swift 6.3 or later
- macOS 15 or later on a Mac, which raylib-swift requires
- [raylib-swift](https://github.com/tonytins/raylib-swift)

Building raylib-swift requires the native development libraries for raylib's
selected platform backend. On Linux, running a program that uses UIScript also
requires `libxml2.so.2`, which `FoundationXML` links at runtime.

## Installation

New to Hudini? [Getting Started](https://tonytins.github.io/Hudini/documentation/hudini/getting-started/)
goes from an empty package to a working window, and
[Build a Lemonade Stand](https://tonytins.github.io/Hudini/tutorials/hudini/) makes a small game, a step at a time.

Add Hudini and raylib-swift to your package dependencies. Add both products to
the target that uses the library:

```swift
let package = Package(
    name: "Game",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/tonytins/Hudini.git", branch: "main"),
        .package(url: "https://github.com/tonytins/raylib-swift", branch: "main"),
    ],
    targets: [
        .executableTarget(
            name: "Game",
            dependencies: [
                .product(name: "Hudini", package: "hudini"),
                .product(name: "Raylib", package: "raylib-swift"),
            ],
            // Puts the game's code on the main actor, where raylib and Hudini draw.
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
    ]
)
```

Once Hudini publishes versioned releases, prefer a version requirement over
tracking the `main` branch.

## Example

Prefer describing screens in [UIScript](docs/uiscript/README.md) over hardcoding them. The
layout stays out of your game code, so moving a control means changing one
attribute in one file, and your code only deals with what the controls mean.

Describe the screen in a UIScript document, such as `settings.uix`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<UIScript version="1">
  <Window width="360" height="130"/>

  <Text name="nameLabel" x="12" y="14" width="336" height="14" text="Player name"/>
  <TextField name="playerName" x="12" y="34" width="336" height="32"
             text="Player" maximumLength="24" placeholder="Your name"/>
  <Button name="save" x="268" y="84" width="80" height="30" text="Save"/>
</UIScript>
```

Then load it and handle what it reports. Create the raylib window before
constructing or drawing the interface, and use one theme value across the
components in a screen:

```swift
import Foundation
import Hudini
import Raylib

InitWindow(800, 600, "Game")
SetExitKey(.null)

// Hudini's own look is slate with an amber accent, .standard, or its light twin,
// .standardLight. This is the dark one with a blue accent.
let theme = InterfaceTheme(
    accent: Color(r: 120, g: 180, b: 240, a: 255)
)
let script = try UIScript(contentsOf: URL(fileURLWithPath: "settings.uix"))
let view = UIView(script: script, theme: theme)
// The frame wraps the view: it drags, draws its title bar, and drives the view below it.
let window = WindowFrame(view: view, title: "Settings")

// Open ready for typing, without a click on the field first.
view.textField(named: "playerName")?.setFocused(true)

var isOpen = true
while isOpen && !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 40, y: 40))
    for event in window.updateWindow(in: bounds) {
        switch event {
        case .view(.pressed(control: "save")):
            print("Saved \(view.text(named: "playerName") ?? "")")
        case .closeRequested:
            isOpen = false
        default:
            break
        }
    }

    BeginDrawing()
    ClearBackground(Color(r: 54, g: 84, b: 120, a: 255))
    window.draw(in: bounds)
    window.drawTooltip(in: bounds)
    EndDrawing()
}

CloseWindow()
```

raylib closes the window on Escape by default. `SetExitKey(.null)` turns that off
so Escape can cancel title edits and dismiss panels instead of quitting the game.

### Where to go next

The [documentation](https://tonytins.github.io/Hudini/documentation/hudini/) has guides to everything above and below, such as:

- [How a frame works](https://tonytins.github.io/Hudini/documentation/hudini/how-a-frame-works/), and how to keep a click on a window out of the game's world
- [Controls](https://tonytins.github.io/Hudini/documentation/hudini/using-controls/), [forms](https://tonytins.github.io/Hudini/documentation/hudini/asking-with-forms/), [laying things out](https://tonytins.github.io/Hudini/documentation/hudini/laying-things-out/), and [parts you write once and place many times](https://tonytins.github.io/Hudini/documentation/hudini/reusing-parts-with-scenes/)
- [Several windows](https://tonytins.github.io/Hudini/documentation/hudini/managing-windows/), [main menus and desktops](https://tonytins.github.io/Hudini/documentation/hudini/taking-the-whole-screen/), and [menus](https://tonytins.github.io/Hudini/documentation/hudini/menus-and-status-items/)
- [Designing a good interface](https://tonytins.github.io/Hudini/documentation/hudini/designing-a-good-interface/), and [colors and appearances](https://tonytins.github.io/Hudini/documentation/hudini/themes-and-appearances/)
- [Sample code](https://tonytins.github.io/Hudini/documentation/hudini/sample-citylimits-style/), a page for each demo with what it teaches
- [Working without a mouse](https://tonytins.github.io/Hudini/documentation/hudini/working-without-a-mouse/) and [larger text](https://tonytins.github.io/Hudini/documentation/hudini/making-text-larger/)

## The demo

The demo in [`Demo`](Demo) opens on a menu with six runnable demos. It's a package
of its own, so games that depend on Hudini don't build it. From the repository's
root, run it with `swift run --package-path Demo hudini-demo`, or skip the menu with
`--demo sims`, `--demo city`, `--demo pearos`, `--demo opal`, `--demo lemonade`, or
`--demo station`. The menu is in Hudini's default look, and its Look buttons switch between the dark one and its light twin.

- **The Sims style:** a property chat window over a control panel with live,
  statistics, and options modes, made of `<Scene>` documents. Click the lemonade
  stand on the lot to open its panel, an original `.uis` file that the control panel
  and a window of its own each place. An auto-hiding debug bar, also from a `.uis`
  file, waits at the top of the screen.
- **CityLimits style:** a city map under a tool palette, an overview, and a status
  bar, with windows run by a `WindowManager`. The budget is a modal window that pauses
  the city, a confirm window stacks over it, an advisor's opinion opens as a sheet over
  a petition picked from a list while the city goes on, and the city, demand, and help windows
  stay open and minimize to icons. Two `<Drawer>` documents slide in from the sides:
  milestones the city works toward, over a skyline the demo paints, and who the mayor
  can meet, in tabs. The city window's City, Ordinances, and Neighbours tabs switch from
  its toolbar by themselves, and pop-up lists pick how far an ordinance goes. Its
  settings draw the windows and panels larger, and leave the map alone. Each window is a
  small class with its own handler. It opens on a main menu, with credits in tabs, both
  `<Shell>` documents that take the whole screen.
- **PearOS:** a pretend desktop with a global menu bar. The desktop is a
  `<Shell>` document with windows over it. PearOS's own menus come
  first, then the menus of the window in front, read from its document: Notes, whose
  Help menu merges into PearOS's by its role, and Lamp, whose lights are checked
  items. The Window menu lists the open windows and brings back minimized ones. Inbox,
  a status item read from its own document, carries a badge until it's opened.
  PearOS > Dark Mode switches between the light and dark themes of its appearance.
  [Menus and Status Items](https://tonytins.github.io/Hudini/documentation/hudini/menus-and-status-items/) shows the loop.
- **Opal 3.1:** a pretend desktop with a menu bar inside each window instead, from
  the `WindowManager`'s `showsMenusInWindows`. A launcher opens Jotter, Tally, and
  Clock, each with menus of its own whose shortcuts work while its window is in
  front, and minimized windows wait as icons along the bottom.
- **Lemonade Stand:** the tutorial's finished game, with a pause menu that slides in
  from the side. Closing the stand's window puts it away while customers keep coming,
  and the pause menu brings it back to the middle.
- **Departure Board:** a railway station's screen, and you're the stationmaster. Each train is
  a `<Scene>` in a row of its own, which comes, goes, and moves down the board when you hold it.

The demo hosts own all the game state and images, and they generate placeholder art
because Hudini ships no game assets.

## Documentation

The [guides and API reference](https://tonytins.github.io/Hudini/documentation/hudini/) are published from
`main` to GitHub Pages. Their source is the DocC catalog in `Sources/Hudini/Hudini.docc`, the
programs in [`Snippets`](Snippets) that the guides show, the tutorial's steps, and each public symbol's comment.
Build them, or preview them in a browser, with:

```sh
swift package generate-documentation --target Hudini
swift package --disable-sandbox preview-documentation --target Hudini
```

[`docs`](docs/README.md) has the UIScript format, the roadmap, and where Hudini came from.

## Supported Versions

| Hudini | Minimum Swift version | Minimum macOS version |
| --- | --- | --- |
| Current | 6.3 | 15 |

## License

I license the source code under the BSD-3-Clause license. See [LICENSE](LICENSE)
for details.

The [UIScript specs](docs/uiscript/README.md) are in the public domain under
[CC0](docs/LICENSE), so anyone may implement them.

Hudini includes [Figtree](https://github.com/erikdkennedy/figtree), by Erik Kennedy,
under the SIL Open Font License 1.1. Games may ship and sell with it. Its license is in
[`Licenses/Figtree-OFL.txt`](Licenses/Figtree-OFL.txt).

The demo includes [Comic Neue](https://github.com/crozynski/comicneue), by Craig
Rozynski and Hrant Papazian, under the SIL Open Font License 1.1. Its license is in
[`Demo/Sources/hudini-demo/Resources/fonts/OFL.txt`](Demo/Sources/hudini-demo/Resources/fonts/OFL.txt).
It also includes a copy of Figtree with
a few icons added for CityLimits, under the same license, in
[`Demo/Sources/hudini-demo/Resources/fonts/Figtree-OFL.txt`](Demo/Sources/hudini-demo/Resources/fonts/Figtree-OFL.txt).
