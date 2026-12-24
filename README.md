# Hudini 🪄

Hudini (HUD + Houdini) is a Swift interface library for games built with
[raylib-swift](https://github.com/tonytins/raylib-swift). It provides reusable
window frames, text controls, modal panels, a 2D viewport camera, and lightweight
form layout.

## Features

- Draggable and resizable windows with merged title bars and selectable toolbar items, which drag by their selected tab too
- Tabs that toolbar items switch, and a sidebar of panes, with no code of the game's
- A window manager with stacking, modal windows that stack and dim what's behind
  them, sheets over one window while the game goes on, minimizing, a work area that keeps windows clear of panels, and a handler for
  each window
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
- A reader for [UIScript](docs/UISCRIPT.md), a draft XML format (`.uix`) describing resources, styles, visuals, and controls. Hudini keeps its [spec](docs/uiscript/UIX.md), and reads all of it but submenus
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

### The main actor

raylib draws and reads input on the thread that opened its window, so raylib-swift
puts its functions on the main actor, and Hudini does the same with everything that
draws or reads input: windows, the window manager, views, controls, panels, and the
theme's drawing and measuring methods. Use them from the main actor. The simplest way
is to make it your game target's default, as in the example below.

The rest isn't tied to a thread. `UIScript`, its `.uis` reader, and `Appearance` are
`Sendable` values that can be read on a background task, and so is `InterfaceTheme`
itself, which can be built and passed anywhere and only draws on the main actor.

## Installation

New to Hudini? [Getting Started](https://tonytins.github.io/Hudini/documentation/hudini/getting-started/)
goes from an empty package to a working window.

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

Prefer describing screens in [UIScript](docs/UISCRIPT.md) over hardcoding them. The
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

### Fonts and text sizes

Hudini carries a font, Figtree, with a medium cut for text and a bold one for titles. A
theme without a font of its own draws in it, so there's nothing to load. To use another,
load it after `InitWindow` and unload it before `CloseWindow`, since your game owns it:

```swift
let font = LoadFontEx("ui.ttf", 32, nil, 0)
guard IsFontValid(font) else {
    fatalError("Couldn't load ui.ttf")
}
SetTextureFilter(font.texture, .bilinear)
let theme = InterfaceTheme(
    font: font,
    textSizes: .init(title: 18, button: 16, input: 16)
)
// ...
UnloadFont(font)
CloseWindow()
```

A theme given a font that failed to load draws in Hudini's instead, so check
it with `IsFontValid` as above. Pass a fixed-width font as `monospaceFont` too, and
text whose UIScript style says `font="monospace"`, such as a terminal or code, draws
in it. Without one, that text uses `font`. Window titles, and text whose style says
`font="title"`, draw in `titleFont`, if you give one, such as a bolder cut. For
raylib's pixel font, pass `GetFontDefault()`.

To draw your game's own text in Hudini's font, use the theme's `drawText`, or load it
with `BuiltInFont.text.load()` and unload it like your own.

A game reading its windows with an [appearance](docs/UISCRIPT.md#fonts) can name its
fonts there instead, so a designer changes them without touching Swift. The game
still loads them, through a `loadFont` closure it gives
`InterfaceTheme.withFonts(from:loadFont:)` and each `UIView`.

The appearance can hold the theme's colors, text sizes, and corners as well, in a
`<Theme>` for every look and one each for light and dark.
`InterfaceTheme.withAppearance(_:mode:loadFont:)` applies them with the fonts; see
[Themes](docs/UISCRIPT.md#themes).

A UIScript document can ask for the theme's colors and sizes by role, such as
`textColor="accent"` or `fontSize="title"`, rather than fixing them. A theme is
dark, which makes a style's `dark` color twins apply, when its `panel` is dark or
`isDark` says so, and its `largeTitle` size is there for the role of that name. A different font changes text widths, so check your
layouts after switching. Use one theme for every component in a screen.

### Colors

Change the accent and the rest of the look stays. Give a theme any other surface or text
color, and the look becomes yours: the colors you leave out follow the ones you give, so
Hudini's amber and slate don't turn up beside them. Set the main ones together, so text
reads on what it's drawn on:

```swift
let theme = InterfaceTheme(
    accent: Color(r: 28, g: 122, b: 60, a: 255),
    inputBackground: Color(r: 244, g: 246, b: 255, a: 255),
    panel: Color(r: 179, g: 188, b: 234, a: 255),
    border: Color(r: 90, g: 100, b: 176, a: 255),
    text: Color(r: 28, g: 34, b: 87, a: 255),
    secondaryText: Color(r: 46, g: 53, b: 118, a: 255),
    titleBar: Color(r: 198, g: 206, b: 243, a: 255)
)
```

Documents can use six styles without defining them: `heading`, `value`, `dim`, `primary`,
`good`, and `warning`. They take the theme's colors, and a style of your own with the same
name takes the place of one.

### Corners and title bars

Corners are rounded by 8 pixels and title bars are flat unless the theme says otherwise:

```swift
SetConfigFlags(.msaa4xHint) // Before InitWindow, for smooth curves.
InitWindow(800, 600, "Game")

let theme = InterfaceTheme(
    titleBar: Color(r: 92, g: 112, b: 142, a: 245),
    titleBarBottom: Color(r: 30, g: 40, b: 58, a: 245),
    cornerRadius: 4
)
```

The radius is in pixels, and a shape too small for it uses the largest radius that
fits. Clicks still land on the whole rectangle, including just outside a corner.

To draw your game's own shapes and text the way the controls do, such as a dock or
a menu bar, use the theme's `fillRectangle`, `outlineRectangle`, `fillTitleBar`,
`drawText`, `textWidth`, `wrappedLines`, and `fitted`.

The window in front has the deepest shadow and the theme's full title bar, and the ones
behind it fade. A `WindowManager` keeps track of that. If your game keeps its own windows, set each
frame's `isInFront`. The theme's `titleText`, `backTitleBar`, `backTitleText`, and
`windowShadow` change how they look, and `panelBottom` fades a window from one color to
another.

### Changing the theme

Every component that keeps a theme lets you set a new one, such as when the player picks
an accent color. Nothing is rebuilt, so text, focus, selections, and where the player
moved each window all stay:

```swift
theme = InterfaceTheme(accent: chosenColor)
window.theme = theme
view.theme = theme // Its lists and fields follow.
notice.theme = theme
```

A view passes the theme to its controls, and a window or panel to its frame, but a
`FormLayout` doesn't own its controls, so set theirs too. Colors and sizes you gave a
control, or a document's styles, still win over the theme.

### Building controls in code

Every control also works on its own, which suits something small or a layout your
game works out at runtime, such as a form with a varying number of fields:

```swift
import Hudini
import Raylib

InitWindow(800, 600, "Game")
SetExitKey(.null)

let theme = InterfaceTheme(
    accent: Color(r: 120, g: 180, b: 240, a: 255)
)
let window = WindowFrame(title: "Settings", theme: theme)
let playerName = TextField(
    text: "Player",
    maximumLength: 24,
    theme: theme
)
let layout = FormLayout(
    fields: [
        .init(label: "Player name", control: playerName),
    ]
)

while !WindowShouldClose() {
    let bounds = window.place(
        size: Vector2(x: 360, y: 180),
        at: Vector2(x: 40, y: 40)
    )
    let content = WindowFrame.content(in: bounds)
    layout.layout(in: content)

    _ = window.followPointer(in: bounds)
    _ = playerName.update()

    BeginDrawing()
    ClearBackground(Color(r: 54, g: 84, b: 120, a: 255))
    window.draw(in: bounds)
    layout.drawLabels(theme: theme)
    playerName.draw()
    EndDrawing()
}

CloseWindow()
```

### Managing windows

A game with several windows gives them to a `WindowManager`, which keeps their
order, brings a clicked window to the front, and gives each frame's input only to the
window in front, so overlapping windows never both react to a click. Each window can
carry its own handler, which keeps its logic with it rather than in one big switch:

```swift
let windows = WindowManager()
windows.open(budget, modal: true) { event in
    switch event {
    case .view(.pressed(control: "done")), .closeRequested:
        windows.close(budget)
    default:
        break
    }
}

// Each frame:
windows.update()                    // runs the handlers, and also returns every event
game.isPaused = windows.hasModal    // a modal window holds the input until it closes
let pointer = GetMousePosition()
let isOverInterface = windows.contains(pointer) || hud.containsPoint(pointer, origin: hudOrigin)
// ...draw the game and any HUD panels, then:
windows.draw()
windows.drawTooltip()
```

Modal windows stay above the rest, the newest on top, and can dim what's behind them.
To ask something about one window and let the game go on, open a sheet over it with
`open(_:over:)`. Its parent waits, apart from its title bar, and the two move, minimize,
and come to the front together.

Close and minimize are requests: the manager closes or minimizes a window only when
the host calls `close(_:)` or `minimize(_:)`. Minimized windows stay open, and
`minimizedWindows` lets the host show them however suits the game, such as a dock or
a row of icons. HUD panels that never stack, like a control panel along the screen's
edge, stay outside the manager. A document can describe one with `<Panel edge="bottom">`
in place of `<Window>`, and `panelOrigin(onScreen:)` gives where its view goes.

Tell the manager the room the panels leave with `workArea`, and set it again when the
screen or a panel changes size. New windows open centered in it, and a window's title
bar stays inside it, so a window can't slide under a menu bar or a status bar and get
stuck there. The rest of a window may hang past the area's sides and bottom, as long
as 40 pixels of its title bar show, and a resize stops at the area's edges. Without a
work area, the whole screen is the area. A `WindowFrame` placed without a manager has
a `workArea` of its own.

```swift
// A 30-pixel menu bar along the top, and a 40-pixel dock along the bottom.
windows.workArea = Rectangle(x: 0, y: 30, width: screenWidth, height: screenHeight - 70)
```

### More examples

The demo in [`Demo`](Demo) opens on a menu with four runnable demos. It's a package
of its own, so games that depend on Hudini don't build it. From the repository's
root, run it with `swift run --package-path Demo hudini-demo`, or skip the menu with
`--demo sims`, `--demo city`, `--demo pearos`, or `--demo opal`. The menu is in Hudini's
default look, and its Look buttons switch between the dark one and its light twin.

- **The Sims style:** a property chat window over a control panel with live,
  statistics, and options modes, all loaded from UIScript XML. Click the lemonade
  stand on the lot to open its panel, read from an original `.uis` file, which can sit
  in the live panel or in its own window. An auto-hiding debug bar, also from a `.uis`
  file, waits at the top of the screen.
- **CityLimits style:** a city map under a tool palette, an overview, and a status
  bar, with windows run by a `WindowManager`. The budget is a modal window that pauses
  the city, a confirm window stacks over it, an advisor's opinion opens as a sheet over
  a petition picked from a list while the city goes on, and the city, demand, and help windows
  stay open and minimize to icons. The city window's City, Ordinances, and Neighbours
  tabs switch from its toolbar by themselves, and pop-up lists pick how far an ordinance
  goes. Its settings draw the windows and panels larger, and leave the map alone. Each
  window is a small class with its own handler.
- **PearOS:** a pretend desktop with a global menu bar. PearOS's own menus come
  first, then the menus of the window in front, read from its document: Notes, whose
  Help menu merges into PearOS's by its role, and Lamp, whose lights are checked
  items. The Window menu lists the open windows and brings back minimized ones. Inbox,
  a status item read from its own document, carries a badge until it's opened.
  PearOS > Dark Mode switches between the light and dark themes of its appearance.
  [Menus](docs/UISCRIPT.md#menus) shows the loop.
- **Opal 3.1:** a pretend desktop with a menu bar inside each window instead, from
  the `WindowManager`'s `showsMenusInWindows`. A launcher opens Jotter, Tally, and
  Clock, each with menus of its own whose shortcuts work while its window is in
  front, and minimized windows wait as icons along the bottom.

The demo hosts own all the game state and images, and they generate placeholder art
because Hudini ships no game assets.

See [the documentation](docs/README.md) for the format, roadmap, and where Hudini
came from.

The [API reference](https://tonytins.github.io/Hudini/documentation/hudini/) is
published from `main` to GitHub Pages. Its source is the DocC catalog in
`Sources/Hudini/Hudini.docc` and each public symbol's comment. Build it, or preview it
in a browser, with:

```sh
swift package generate-documentation --target Hudini
swift package --disable-sandbox preview-documentation --target Hudini
```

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
