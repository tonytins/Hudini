# UIScript Extended

UIScript Extended is a UIScript document as an XML file (`.uix`): one interface's window size, resources, styles,
decorative images, and controls. A reader turns it into a model, and a host builds, updates, and draws an interface
from that model, supplying the live data, actions, images, and localized text. The format describes presentation
only. It extends Maxis' original UIScript format (`.uis`), described in [UIS.md](UIS.md).

This is the official spec, and Hudini keeps it. Hudini's reader, a Swift interface library for raylib games, follows
it; [the documentation site](https://tonytins.github.io/Hudini/documentation/hudini/) covers its Swift API, and [UIS.md](UIS.md) its reader for Maxis' `.uis` files. See
[Readers](#readers) for what it doesn't read yet.

The spec text is in the public domain under [CC0](../LICENSE), so anyone may implement it.

## Status

**Draft.** This spec changes on Hudini's `main` branch as games need it, rather than in numbered releases. Additions
land here once a reader has built and tested them, and the [change log](#change-log) dates each one so other readers
can catch up.

While the format is a draft, `version` stays at `1`. A reader that implements only part of the format refuses a
document that uses the rest, through the [compatibility rules](#compatibility), so a reader never draws an interface
wrong.

Hudini kept this spec until 2026-11-20, and VentureOS from then until 2026-12-10, when it came back to Hudini.
VentureOS's change log is carried over below.

## Files

UIScript Extended documents use the `.uix` extension. The contents are XML, so `.uix` only says which format it is,
and keeps documents apart from Maxis' original `.uis` files ([UIS.md](UIS.md)). A reader must not depend on the
extension: documents named `.xml` still load.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!-- Comments are welcome anywhere. -->
<UIScript version="1">
  <Window width="400" height="255"/>

  <Image name="send" path="ui/send.bmp" stateCount="4"/>
  <Style name="entry" textColor="#FFF99D" backgroundColor="#000000" fontSize="14"/>

  <List name="history" x="40" y="45" width="310" height="150"/>
  <TextField name="message" x="40" y="216" width="299" height="22"
             style="entry" placeholder="Type a message..." maximumLength="120"/>
  <Button name="sendButton" x="345" y="212" image="send"/>
</UIScript>
```

Hudini's demo documents, in `Demo/Sources/hudini-demo/Resources`, are complete examples.

## Document rules

- Documents must be UTF-8 and well-formed XML.
- `DOCTYPE` declarations are not allowed, which also rules out custom entities. The five standard entities, such as
  `&lt;`, work as usual.
- Every element is a direct child of `<UIScript>`, in any order, and holds no children, except where its section
  says it may hold others, as a [`<Menu>`](#menus), a [`<Pane>`](#panes), a [`<Tab>`](#tabs), a
  [`<Form>`](#forms), a [`<Scroll>`](#scrolling-pages), a [`<Grid>`](#grid), and a [stack](#stacks) do. An element anywhere else refuses the document.
- No element holds text. Text goes in attributes.
- Controls draw in document order, with later controls on top, whether they sit in `<UIScript>`, in a pane, in a tab,
  in a form, in a grid, or in a stack. Visuals draw before all controls. What's on a
  [scrolling page](#scrolling-pages) draws in the same order, after everything that isn't on one. An
  [instance](#instances) draws all of its scene, visuals included, in its place among the controls.
- Names are unique among controls, visuals, title bar elements, menus and their items, panes, tabs, forms, scrolling pages, stacks, and instances, and within
  each kind of resource. A control and an image may share a name.
- No name has a `/`, which refuses the document. It's kept for what's in an [instance](#instances), such as `mail/icon`.

## Root

`<UIScript>` takes two optional attributes:

| Attribute | Value |
| --- | --- |
| `version` | The format version, which defaults to `1`. It stays `1` while the format is a draft. |
| `requires` | Space-separated names of parts of the format the document needs. See [Compatibility](#compatibility). |

## Window

Exactly one `<Window>` is required, unless the document describes a [panel](#panel), a [drawer](#drawer),
a [shell](#shell), a [scene](#scene), or a [status item](#status-items) instead. It gives the interface's size in pixels, not counting its title bar or its
[sidebar](#sidebar).

| Attribute | Required | Value |
| --- | --- | --- |
| `width`, `height` | Yes | The size. Both must be positive. |
| `minWidth`, `minHeight` | No | The smallest size the view lays out at. Give both or neither. |
| `resizable` | No | `true` or `false`, which defaults to `false`. The window has a grip in its bottom-right corner that resizes its content, which controls follow by their edge offsets. It never goes below `minWidth` and `minHeight`, or below the window's size without them. A reader that ignores it shows the window at its size. |

## Panel

A document can describe a panel in place of a window: a strip pinned to the top or bottom edge of the screen, with
no title bar. A game's HUD bars are panels, such as the control panel along the bottom of The Sims Online's screen
and the status bar along CityLimits'.

```xml
<UIScript version="1">
  <Panel width="1024" height="40" edge="bottom"/>

  <Button name="home" x="8" y="6" width="80" height="28" text="Home"/>
  <Text name="clock" x="956" y="12" width="60" height="16" edgeOffsetRight="8"
        text="12:00" alignment="right"/>
</UIScript>
```

`<Panel>` takes the place of `<Window>`: a document has exactly one of the two.

| Attribute | Required | Value |
| --- | --- | --- |
| `width`, `height` | Yes | The panel's size, as a window's. Both must be positive. |
| `minWidth`, `minHeight` | No | The smallest size the panel lays out at, as a window's. Give both or neither. |
| `edge` | Yes | `top` or `bottom`, in lowercase: the edge of the screen the panel is pinned to. |
| `style` | No | The name of a `<Style>` for its background. |

Controls lay out in a panel as they do in a window, and edge offsets measure from the panel's size, or the size the
host gives it, such as the screen's width. A panel stretched across the screen uses `minWidth` so its anchored
controls don't run into each other on a narrow one. A reader that ignores `minWidth` and `minHeight` lays the panel
out at any size, which is plainer but still shows it.

With a `style`, the panel is filled with its `backgroundColor`, and a line in its `borderColor` runs along the side
that faces the game. The other sides are against the screen, so they have no line, and the corners are square. Without
one, the host draws whatever is behind the panel. A reader from before ignores `style` and leaves the background to the
host, as it does for any panel. A `<Window>` takes no `style`, since its frame draws its background.

Rules:

- An `edge` other than `top` or `bottom` refuses the document, so a panel never lands somewhere it wasn't meant to.
  Another edge needs a reader that knows it.
- A panel has no title bar and isn't resized by a grip, so `resizable` means nothing on it. Written anyway, it's
  ignored and listed, as unknown attributes are.
- A panel can't have toolbar items, a title field, a sidebar, panes, or tabs. Any of these refuses the document.
- A panel may have menus. How the host shows them is the host's choice.
- A document with both a `<Window>` and a `<Panel>`, or with two panels, refuses the document.
- `<Panel>` holds nothing. Its controls sit in `<UIScript>`, as a window's do, so the rest of a document reads the
  same whichever it has.

A reader from before panels refuses `<Panel>` as an unknown element. That's the right failure: a HUD bar shown as an
ordinary, movable window isn't a working fallback.

A host that shows panels:

- Draws a panel along its edge, above the game or the windows it manages, and doesn't let it be dragged or framed as
  a window.
- Keeps windows clear of the edge a panel is on, or, in a game, keeps the panel above whatever the game draws there.
- Decides where along its edge a panel sits, and how many it allows on each edge.

A panel is where a document's interface goes on the screen. The views a host draws inside it, or inside each other,
are up to the host.

## Drawer

A document can describe a drawer in place of a window: a tall panel that slides in from the left or right of the screen,
over the game, which goes on beside it. A city's milestones, a friends list, or a pause menu can be one.

```xml
<UIScript version="1">
  <Drawer width="300" height="500" edge="left"/>

  <ToolbarItem name="friendsItem" title="Friends" tab="friends"/>
  <ToolbarItem name="requestsItem" title="Requests" tab="requests"/>

  <Tab name="friends">
    <List name="people" x="12" y="12" width="276" height="476"
          edgeOffsetTop="12" edgeOffsetBottom="12"/>
  </Tab>
  <Tab name="requests">
    <Text name="none" x="12" y="12" width="276" height="16" text="Nobody new"/>
  </Tab>
</UIScript>
```

`<Drawer>` takes the place of `<Window>`: a document has exactly one of the two.

| Attribute | Required | Value |
| --- | --- | --- |
| `width`, `height` | Yes | The size it's designed at, as a window's: its bar isn't counted. Both must be positive. The host keeps the width, and makes it as tall as its room. |
| `minWidth`, `minHeight` | No | The smallest size it lays out at, as a window's. Give both or neither. |
| `edge` | Yes | `left` or `right`, in lowercase: the side of the screen it slides in from and stays against. |
| `style` | No | The name of a `<Style>` for its background, and for the line along the side that faces the game. Without one, it has the theme's. |

Rules:

- An `edge` other than `left` or `right` refuses the document.
- A drawer can have toolbar items and [tabs](#tabs), as a window can. They go in a bar of its own, and a drawer without
  toolbar items has none.
- It has no title, sidebar, or menus, so a title field, a sidebar, a pane, or anything of a menu's refuses the document.
- A form in one takes no `default` or `cancel`, as in a panel. The game goes on beside a drawer, and may have opened it
  while the player was busy, so Enter would press something they hadn't read.
- It has no grip, so `resizable` is ignored and listed.
- A document with a `<Drawer>` and any other root, or with two drawers, refuses the document.
- `<Drawer>` holds nothing. Its controls sit in `<UIScript>`, as a window's do.

A reader from before refuses `<Drawer>` as an unknown element. That's the right failure: a panel stuck over the game, with
no way to put it away, isn't a working fallback.

A host that shows drawers:

- Lays one out as tall as the room between the game's own bars, and lays it out again when that changes.
- Slides it in and out, or shows it at once for a player who turned motion off.
- Draws it under any window, and over the game or a [shell](#shell).
- Keeps every click on it from the game, and lets its controls answer only once it has arrived. On its way in and out it
  keeps the whole place it has when it's in, so a second click on its handle doesn't land on the game.
- Gives the player a way to put it away, such as a handle on its outer side.
- Decides where in the drawer its bar goes, and how many drawers it allows.

## Shell

A document can take the whole screen in place of a window: a main menu, a credits screen, a desktop, or a HUD. It's the
window at the very back, as Finder's desktop is. Windows open over it, each from a document of its own.

```xml
<UIScript version="1">
  <Shell width="1280" height="720" minWidth="800" minHeight="600" modal="true"/>
  <Style name="item" backgroundColor="#00000000" borderColor="#00000000" fontSize="24"/>

  <VStack name="menu" x="102" y="212" width="240" spacing="20">
    <Button name="newGame" height="30" style="item" alignment="left" text="New Game"/>
    <Button name="quit" height="30" style="item" alignment="left" text="Quit"/>
  </VStack>
  <Text name="version" x="1100" y="692" width="164" height="12" alignment="right"
        edgeOffsetRight="16" edgeOffsetBottom="16" text="1.0"/>
</UIScript>
```

`<Shell>` takes the place of `<Window>`: a document has exactly one of the two.

| Attribute | Required | Value |
| --- | --- | --- |
| `width`, `height` | Yes | The size it's designed at, as a window's: its bar and sidebar aren't counted. Both must be positive. |
| `minWidth`, `minHeight` | No | The smallest size it lays out at, as a window's. Give both or neither. |
| `modal` | No | `true` or `false`, which defaults to `false`. Whether the game waits for it, as below. |
| `style` | No | The name of a `<Style>` whose `backgroundColor` fills it. Without one, the host draws whatever is behind it. |

`modal` tells a menu from a HUD:

| | `modal="true"`: a main menu, credits | Without it: a desktop, a HUD |
| --- | --- | --- |
| Clicks no window takes | The shell's, wherever they land | The shell's on what it shows, or anywhere with a `style`, and the game's elsewhere |
| Tab | Works at once | The game's, until a control has the keyboard |
| A form's `default` and `cancel` | Work | Refuse the document: a HUD is always there, so it would take Enter and Escape from the game |

Rules:

- A shell can have toolbar items, tabs, a sidebar with panes, and menus, as a window can. The toolbar items and menus go
  in a bar across the top, and the sidebar down the left. A shell with neither toolbar items nor menus has no bar.
- It has no title, so a title field refuses the document.
- It's as large as the screen and has no grip, so `resizable` is ignored and listed.
- A document with a `<Shell>` and any other root, or with two shells, refuses the document.
- `<Shell>` holds nothing. Its controls sit in `<UIScript>`, as a window's do. A `<Window>` never goes inside one: the
  host opens it over the shell from its own document.

A reader from before refuses `<Shell>` as an unknown element. That's the right failure: a main menu in a window the player
can drag or close isn't a working fallback.

A host that shows shells:

- Lays one out at the screen's size, less its bar and sidebar, and never below its smallest size.
- Draws it under every window, with no frame, and doesn't let it be dragged, minimized, or closed by the player. Leaving
  it is up to the document, such as with a Quit button.
- Shows one at a time. A menu that opens the credits puts one in place of the other.
- Leaves clicks and keys to an open window first.
- Decides whether its menus share a bar with the front window's, as for any [menu](#menus).

## Scene

A document can describe a scene in place of a window: a size and what's in it, with no place on the screen. Every other
kind of document is that and a place: a window has a frame, a panel an edge, and a shell the whole screen.

```xml
<UIScript version="1">
  <Scene width="92" height="60"/>
  <Image name="mail" path="art/mail.png"/>

  <Button name="icon" x="26" y="0" width="40" height="40" image="mail"/>
  <Text name="caption" x="0" y="45" width="92" height="14" alignment="center" text="Mail"/>
</UIScript>
```

`<Scene>` takes the place of `<Window>`: a document has exactly one of the two.

| Attribute | Required | Value |
| --- | --- | --- |
| `width`, `height` | Yes | The scene's size, as a window's. Both must be positive. |
| `minWidth`, `minHeight` | No | The smallest size it lays out at, as a window's. Give both or neither. |

Rules:

- A scene has no bar, frame, or sidebar, so toolbar items, tabs, a title field, a sidebar, panes, and anything of a menu's
  refuse the document.
- A form in one takes no `default` or `cancel`: a scene can't know whether Enter and Escape are free where it's shown.
- It has no grip, so `resizable` is ignored and listed. It takes no `style` either: a [`<Box>`](#boxes) behind everything
  fills it.
- A document with a `<Scene>` and any other root, or with two scenes, refuses the document.
- `<Scene>` holds nothing. Its controls sit in `<UIScript>`, as a window's do.

A reader from before refuses `<Scene>` as an unknown element. That's the right failure: a part of an interface in a window of
its own isn't a working fallback.

A host that shows a scene draws it where the host says, with nothing behind it or around it. Another document places one
with an [`<Instance>`](#instances).

## Status items

A document can describe a status item in place of a window: an app's item in a desktop's menu bar, as macOS's menu
extras are, such as a weather reading or a timer. A status item is a button: a click reports `pressed`, with its name.

```xml
<UIScript version="1">
  <Image name="cloud" path="cloud.png"/>
  <StatusItem name="weather" title="72°" image="cloud"/>
</UIScript>
```

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name it's pressed by, shared with the document's other names. |
| `title` | No | The text the bar shows. The host can change it. |
| `image` | No | An `<Image>`, a symbol the bar draws in its text color. A status item needs a title, an image, or both. |

A status item holds nothing, and its document has no menus, controls, or visuals: any of them refuses the document.
It has no title bar or sidebar either, so a toolbar item, a title field, a sidebar, or a tab refuses the document. A
host that wants a panel or a menu under a status item opens its own from the press.

A host that shows status items:

- Draws them on the bar's right, before whatever it keeps there itself, such as a clock, and leaves out those past
  its room.
- Belongs each to the app that opened it, and takes it away when the app ends.

A reader without status items refuses the unknown element, rather than showing one as a window.

## Resources

`<Image>` refers to an image the host loads. It needs a `path`, an `assetID`, or both. The host decides which to
use. An asset ID stays exactly as written.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name other elements use. |
| `path` | One of these | A host-defined path. |
| `assetID` | One of these | A host-defined identifier. |
| `stateCount` | No | `1` (the default), `4`, or `6`. |

A four-state image holds four equal-width slices, left to right: normal, pressed, hovered, and disabled. An image with
one state shows it whatever the button's state. Some Maxis images hold six slices, and readers use the first four.

`<String>` refers to localized text the host supplies.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name other elements use. |
| `table` | Yes | A host-defined string table. |
| `index` | Yes | The string's index in that table. |

Hudini's hosts read The Sims Online's `.cst` string tables with [SwiftCST](https://github.com/tonytins/swift-cst).

## Styles

`<Style>` is a named set of visual properties that controls refer to.

A style should say what a color or size is *for*, not what it is, so a document follows the host's look: light or
dark, any accent, and whatever the host's theme becomes later. The same idea let Mac apps that used semantic colors
take on Dark Mode with no changes. Colors written as hex still work, and each has a `dark` twin for a dark theme.

```xml
<Style name="heading" fontSize="title"/>
<Style name="quiet" textColor="secondaryText"/>
<Style name="display" fontSize="24" backgroundColor="inputBackground"/>
<Style name="brand" textColor="#1E5AA0" darkTextColor="#8CB8F0"/>
```

| Attribute | Value |
| --- | --- |
| `name` | Required. The name controls use. |
| `textColor`, `backgroundColor`, `borderColor` | Colors used when drawing. |
| `selectedTextColor`, `highlightedTextColor`, `disabledTextColor` | Button and checkbox label colors while pressed, hovered, and disabled. |
| `selectedBackgroundColor` | A button's background while it's pressed or selected, and a popup's while it's open. Give it with a `selectedTextColor` that reads on it. |
| `fillColor` | The filled part of a progress bar or a slider, with its thumb, or a checkbox's drawn check. |
| `darkTextColor`, `darkBackgroundColor`, and the rest | A color's `dark` twin: the same attribute with `dark` before it, used in place of it on a dark theme. |
| `fontSize` | A size role, or a positive size in pixels. Without one, text uses the `body` size. |
| `font` | `interface` (the default), `monospace`, a fixed-width typeface for code and terminals, or `title`, the typeface of window titles, which is usually bolder. The host picks the actual fonts. Any other value refuses the document. |

A reader that ignores `font` draws the text in the interface font, which is plainer but still correct.

### Ready-made styles

A document can use these without defining them. They take the host's colors, sizes, and fonts:

| Style | For | Text |
| --- | --- | --- |
| `heading` | What a window or a group is about | `text`, in the title typeface at the `title` size |
| `value` | A figure or an answer beside its label | `text`, in the title typeface |
| `dim` | A note that steps back | `secondaryText` |
| `primary` | The button that leads | `highlightedText` on `accent` |
| `good` | Good news | `good`, in the title typeface |
| `warning` | Bad news | `warning`, in the title typeface |

`good` and `warning` also fill a progress bar or a slider in their color. A document that defines a style with one
of these names uses its own.

One thing should lead: give a window one `primary` button, or none when its form has a `default`, which the host
already marks.

A reader from before refuses a document that uses one without defining it, as an undefined style.

### Colors

A color is one of:

- **A role**, the color the host's theme gives that purpose. Prefer roles: they follow light and dark, the accent,
  and later themes.
- **`#RRGGBB` or `#RRGGBBAA`**, for a color that must be exactly that, such as a brand's. It's the same on every
  theme unless a `dark` twin replaces it.

| Role | For |
| --- | --- |
| `text` | Ordinary text. |
| `secondaryText` | Quieter text, such as a status line. |
| `disabledText` | Text on something turned off. |
| `highlightedText` | Text on the accent color. |
| `accent` | The accent: focus, selection marks, and fills. |
| `panel` | A window's background. |
| `inputBackground` | The inside of text fields and lists. |
| `border` | Lines around controls. |
| `selection` | A selected item's background. |
| `good` | Good news, such as money coming in. |
| `warning` | Bad news, such as money running out. |

`good` and `warning` add to what the words say. Don't leave it to the color alone: write "+$35", not "$35" in green.

### Sizes

| Role | For | Hudini's default |
| --- | --- | --- |
| `caption` | Small text, such as a hint | 12 |
| `body` | Ordinary text, and the size text has without a style | 14 |
| `title` | A heading | 16 |
| `largeTitle` | A large heading | 22 |

A host chooses its own sizes for the roles.

### Rules

- A color that's neither a role nor `#` and six or eight hex digits refuses the document, as does a `fontSize`
  that's neither a role nor a positive whole number.
- A `dark` twin may name a role or a hex color. It's optional, and may be given without its light color, in which
  case a light theme uses the host's default.
- On a light theme, `dark` twins are ignored. On a dark one, each twin that is set replaces its color; the others
  apply as written.
- A reader from before roles refuses a document that uses one as an invalid color or size, which says plainly that
  it needs a newer reader.

A host that implements styles:

- Resolves roles against the theme in use each time it draws, or again when the theme changes, so switching light,
  dark, or the accent reaches every open window without the document changing.
- Keeps the roles readable together: each text role against each background role it's used on, on every theme the
  host offers.
- Uses a document's hex colors exactly as written, `dark` twins included; the document has asked for that color.

## Position and size

Visuals, boxes, and controls share these attributes:

| Attribute | Required | Value |
| --- | --- | --- |
| `x`, `y` | Yes | The position within the window, or on its [scrolling page](#scrolling-pages), which may be negative. |
| `width`, `height` | See below | The size, which must not be negative. |
| `edgeOffsetLeft`, `edgeOffsetRight`, `edgeOffsetTop`, `edgeOffsetBottom` | No | Distances to the window edges. |
| `centerOffsetX`, `centerOffsetY` | No | How far right of the window's center, and below it, the middle of this sits. `0` centers it, and it may be negative. |

An edge offset replaces the position on its axis. `edgeOffsetRight` alone anchors a control to the right edge, and
`edgeOffsetLeft` with `edgeOffsetRight` stretches it between both. Top and bottom work the same way. Offsets measure
from the document's window size until the host gives the view another size, and never from less than `minWidth` and
`minHeight`.

A center offset also replaces the position on its axis, and measures from the same size, so what's centered stays so
as the window grows:

```xml
<Button name="ok" x="150" y="260" width="100" height="24" text="OK" centerOffsetX="0" edgeOffsetBottom="16"/>
```

- It lands on a whole pixel, rounded left and up.
- Something larger than the window runs past both edges alike.
- A center offset and an edge offset on the same axis refuse the document.
- Write the `x` and `y` that center it at the document's own size. A reader from before ignores the offsets and places it
  there: right at that size, and off-center at any other.

A button or visual with an image may leave out `width`, `height`, or both to take them from one slice of the image.
Any other control needs both, a checkbox with images included, since they show only its box. If the host cannot supply the image, it draws a 24-pixel stand-in with a red outline.

A control in a [grid](#grid) takes none of these: the grid places it. What's in a [stack](#stacks) takes no position,
and may leave out its size.

## Visuals

`<Visual>` is a decorative image. It takes `name` and `image`, which names an `<Image>`, plus the position and size
attributes. Without `image`, it's a place for a picture the host supplies, such as a portrait. It then needs a `width`
and `height`, and draws nothing until the host gives it one.

A host may give any visual or button a picture of its own by name, in place of the document's image. It's scaled to
fit, keeping its shape. A button's text doesn't draw while it has one.

A reader from before pictures refuses a visual without `image`, saying the attribute is missing.

## Boxes

A **box** is a filled, outlined rectangle behind everything else, which shows what belongs together: the pale ground
under a group of figures, or behind what someone says.

```xml
<Box name="figures" x="12" y="12" width="396" height="106" style="pale"/>

<Box name="speech" around="words" padding="8" style="pale"/>
<VStack name="words" x="100" y="20" width="184">
  <Text name="plea" overflow="wrap"/>
</VStack>
```

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | What a host shows, hides, styles, and places it by. |
| `style` | No | The name of a `<Style>`, whose `backgroundColor` and `borderColor` it's drawn in. Without them, it takes the host's color for editable fields, and its border. |
| `around` | No | The name of a [stack](#stacks) to go around, in place of a position and size. |
| `padding` | No | Only with `around`: the room between the stack and the box's edges, 0 or more, which defaults to `0`. |

A box without `around` takes the [position and size](#position-and-size) attributes, and needs a `width` and `height`.

Rules:

- Boxes are drawn before every visual and control, in document order, wherever they're written.
- A box takes no input. A click or the wheel reaches what's on it as if it weren't there, though it still counts as part
  of the interface, so a click on it doesn't reach the game.
- With `around`, the box follows the stack as its words and contents change. It's hidden while the stack is, or while
  the stack has no height. A position, size, or edge or center offset beside `around` refuses the document, as does `padding`
  without it.
- A box sits in `<UIScript>`, a tab, a pane, a form, or a scrolling page, never in a stack or grid, and holds nothing. It takes no `tab` or
  `pane`. Any of them refuses the document.

`<Box>` goes inside an interface, in a window or a panel. [`<Panel>`](#panel) or [`<Shell>`](#shell) says where a whole interface sits on the
screen.

A reader from before refuses a box as an unknown element.

## Controls

Every control takes `name` and the position and size attributes. All of these are optional:

| Attribute | Value |
| --- | --- |
| `style` | The name of a `<Style>`. |
| `legacyID` | An integer identifier for host use or for `.uis` conversion. |
| `tooltip` | The name of a `<String>`, shown when the pointer rests on the control. |
| `pane` | The [pane](#panes) the control is in. |

| Element | What it is | Extra attributes |
| --- | --- | --- |
| `<Text>` | Text at its position | `text` or `string`, `alignment`, `overflow` |
| `<FormattedText>` | Text on a background, with an inset | `text` or `string`, `alignment`, `overflow` |
| `<Button>` | A clickable button | `text` or `string`, `image`, `alignment`, `overflow` |
| `<Checkbox>` | A box to check and uncheck, with a label | `text` or `string`, `image` with `checkedImage`. See [Checkboxes](#checkboxes). |
| `<Popup>` | A button that shows one choice and opens a list to pick another | `placeholder` or `placeholderString`. See [Popups](#popups). |
| `<TextField>` | A one-line text entry | `text` or `string`, `placeholder` or `placeholderString`, `maximumLength`, `readOnly`, `secure`, `alignment` |
| `<TextArea>` | A multi-line text entry | `text` or `string`, `placeholder` or `placeholderString`, `maximumLength`, `readOnly`, `follows`, `alignment` |
| `<List>` | A scrollable list the host fills | `text` or `string`, shown as its first item, `selectable` |
| `<ProgressBar>` | A bar filled in proportion to a value | `minValue`, `maxValue` |
| `<Slider>` | A track and a thumb for choosing a value | `minValue`, `maxValue`, `step` |
| `<Region>` | A rectangle the host draws into | None |
| `<Grid>` | Controls in cells of one size, in rows that wrap | `cellWidth`, `cellHeight`, `spacing`. See [Grid](#grid). |

- **`text` and `string`:** `text` is literal, and `string` names a `<String>`. A control takes one or the other, and
  `placeholder` and `placeholderString` work the same way.
- **`image`:** an `<Image>` a button shows, scaled to it, in the slice for its state. Only a button takes
  it, and a [checkbox](#checkboxes), for its box.
- **`alignment`:** `left`, `center`, or `right`, which defaults to `left`, and to `center` on a button. A text area aligns each of its lines, and a
  text field its text while all of it fits; a field's text that doesn't fit fills it from the left and scrolls, as
  before. Either places its caret, selection, and placeholder with the text. A button keeps a gap between its words
  and its side, unless its style's `backgroundColor` and `borderColor` are both fully clear, such as `#00000000`. Its
  words then line up with what's above and below it. A reader from before ignores it on a button and centers the words.
- **`overflow`:** what happens to text wider than its control. `wrap` breaks it between words, and inside a word only
  when the word is wider than a whole line, and keeps the text's own line breaks. Lines past the control's bottom still
  draw. `shorten` cuts each line and ends it with `...`. A `<Text>` and a `<FormattedText>` take either, and a
  `<Button>` only `shorten`; anything else refuses the document. Without it, text runs past the edge. The host still
  reads the whole text. A reader that ignores it shows the same words, running past the edge.
- **`maximumLength`:** the most characters a text field or text area accepts, which defaults to 256 for a field and
  65,536 for an area.
- **`readOnly`:** `true` or `false`, which defaults to `false`. A read-only text field or text area never takes focus
  or typing, and the host can still set its text.
- **`secure`:** `true` or `false`, which defaults to `false`. A secure text field draws `*` in place of each
  character, as a password field does. The host still reads the real text from it.
- **`selectable`:** `true` or `false`, which defaults to `false`. A list without it is a log: it opens on its newest
  items and stays at the end as items arrive. A selectable list is a pick list: it opens on its first items, stays
  where it is when items change, highlights one item, and reports a click on a different item as `selected`.
  Double-clicking an item reports `submitted` with the item's text, after the first click has selected it, so a host
  reads the index from the list's selection. Two presses on the same item count as a double-click when they come
  close enough together; the host picks the time, and 500 ms matches common desktops. A reader that ignored this
  attribute would still show the items.
- **`follows`:** `true` or `false`, which defaults to `false`, and only on a `<TextArea>`. When its text changes
  while it's scrolled to its last line, it stays at the last line, as a log list does. Scrolled back, it stays put. A
  terminal uses it.
- **`minValue` and `maxValue`:** the values a progress bar or slider covers, which default to `0` and `1`. It starts
  at the lowest. `minValue` must be below `maxValue`.
- **`step`:** a positive number, no more than the range, only on a `<Slider>`. The thumb snaps to `minValue` plus
  whole steps, so the host only ever gets those values, such as whole percents. Without it, a slider takes any value
  in its range.

### Checkboxes

A `<Checkbox>` turns one setting on or off:

```xml
<Checkbox name="fullscreen" x="16" y="16" width="200" height="24" string="fullscreenLabel"/>
<Checkbox name="sound" x="16" y="44" width="200" height="24" text="Sound" image="boxOff" checkedImage="boxOn"/>
```

- The box sits at the control's left, centered down it, with the label to its right. A label too long for the
  control's width is cut short.
- A click anywhere in the control, box or label, checks or unchecks it and reports `toggled` with whether it's now
  checked. With the keyboard, which a click gives it, Space does the same.
- It starts unchecked. The host reads and sets it by name, as it marks a button selected, and setting it reports
  nothing. A disabled one looks it and reports nothing.
- `image` names the box's `<Image>` while it's unchecked, and `checkedImage` while it's checked, each in the slice for
  its state, as a button's is. The image draws at its own size, or smaller to fit. Naming only one refuses the
  document, as does `checkedImage` on any other control. Without them, the host draws a plain box and check.

A reader from before refuses `<Checkbox>` as an unknown element. That's deliberate: a setting that isn't shown can't
be changed.

### Popups

A `<Popup>` shows one choice, and opens a list to pick another, such as a level or a difficulty:

```xml
<Popup name="level" x="16" y="16" width="156" height="20" placeholder="Choose a level"/>
```

- The host supplies the rows and says which is picked, by name. A document can't list them. Each row has a name, a
  title, and any of a smaller second line, a figure at its right, such as a price, and a style for the figure's color.
- Its button shows the picked row's title, or `placeholder` while nothing's picked.
- The list opens under its button. Without room there it opens above, and without room above either, as near as fits.
  It isn't held to its window, but stays in the part of the screen the host gives it. Past a dozen rows, or fewer when
  that part is short, it scrolls.
- It's as wide as its widest row, and never narrower than its button or wider than the room it has.
- Picking a different row reports `selected` with its index and name. Picking the same one, or the host setting it,
  reports nothing.
- A disabled row is shown and can't be picked. A popup with no rows is disabled.
- While it's open, the list takes all input. A press beside it only closes it, and never reaches what's underneath,
  the game included.
- With the keyboard, which a press gives it, the up and down arrows and Space open it. The arrows, Page Up, Page Down,
  Home, End, and a letter move through the rows, Enter or Space picks, and Escape or Tab closes it.
- The list closes when its button is hidden or disabled, or left without rows, or its window leaves the front.
- In a [form](#forms), its pick isn't among the submitted texts. The host reads it by name.

A reader from before refuses `<Popup>` as an unknown element. That's deliberate: a choice that isn't shown can't be made.

### Sliders

A `<Slider>` chooses a value from its range, such as a volume or a tax rate:

```xml
<Slider name="volume" x="16" y="40" width="200" height="20" minValue="0" maxValue="100"/>
<Slider name="taxes" x="16" y="70" width="200" height="20" minValue="0" maxValue="20" step="1"/>
```

- It runs along its longer side: wider than tall, left to right; taller than wide, bottom to top; square, left to
  right. It takes no `orientation`, which a reader ignores and lists.
- Dragging the thumb, or a click on the track, moves it, and reports `changed` with each new value; letting go reports
  `committed` once, with the value it ended on. A value that doesn't change reports nothing.
- With the keyboard, once it has focus, the arrow keys move it by a step, or a tenth of its range without one, and
  Home and End move it to its ends. Each key reports `changed`, then `committed`.
- The host reads and sets its value by name. Setting it keeps it in the range and on a step, and reports nothing.

A slider chooses a value only. A `<List>` and a `<TextArea>` scroll by themselves, with the wheel and a scroll bar
the host draws, so a document places nothing beside them to scroll them. Before 2026-11-24 a `<Slider>`, or a
`<Button>` with `scrolls` and `direction`, did; a reader refuses either one with `scrolls` or `direction`, saying so,
rather than draw a control that does nothing.

A reader from before `step` ignores it and lists it, giving a slider that doesn't snap: plainer, but still correct,
since the values stay in the range. A reader from before `committed` never sends it, so a host that must work there
listens for `changed`.

### Text areas

A `<TextArea>` takes typing across several lines. Enter adds a line break rather than submitting, and the starting
`text` may hold line breaks, written `&#10;`. It wraps at spaces, scrolls with the wheel and its scroll bar, and keeps
the caret in view. `secure` and `selectable` refuse the document on it.

The host reads and sets an area's text by name. A reader may also report typing, such as with `changed` and the
text, but hosts shouldn't rely on it: Hudini doesn't report it.

It's an element rather than a `multiline` attribute on `<TextField>` because an older reader ignores unknown
attributes. It would show a one-line field where Enter submits, which silently changes behavior. An unknown element
refuses the document instead.

### Grid

A **grid** lays out the controls it holds in cells of one size, in rows that wrap to its width, as a palette of tools
or a row of color swatches does.

```xml
<Grid name="tools" x="12" y="40" width="356" height="60" cellWidth="80" cellHeight="24" spacing="12">
  <Button name="road" text="Road"/>
  <Button name="park" text="Park"/>
  <Button name="bulldoze" string="bulldozeName"/>
</Grid>
```

`<Grid>` is a control, and follows the rules for controls. It also takes:

- **`cellWidth` and `cellHeight`:** required, above 0. Every cell is this size, and the control in it fills it.
- **`spacing`:** the room between cells, across and down, 0 or more, which defaults to `8`.

A grid holds controls, any but another grid, and [instances](#instances), and nothing else: a `<Visual>` or a grid in a grid refuses the
document. The cells run from the grid's top-left corner, in as many columns as fit, row after row, in document
order. A control in a grid takes its position and size from its cell, so it takes no `x`, `y`, `width`, `height`,
or edge or center offset, and names no `tab` or `pane`: one that does refuses the document. A grid in a tab or pane takes its
controls with it.

A grid doesn't scroll. One whose controls need more cells than fit in its size refuses the document. When a grid
shrinks, as its edge offsets follow the window, the controls whose cells no longer fit aren't shown.

A grid draws nothing of its own and chooses nothing. Its controls draw, take input, and report events as they do
anywhere else, and show only while the grid does. A host chooses one of a grid's buttons the way it marks any choice,
by selecting it, and may draw a button's face itself, such as a swatch of a color it picks.

A reader without grids refuses the document, as it does any unknown element, by design. Before 2026-12-10 a grid held
`<Item>`s instead; a reader from before refuses a grid of controls, and a reader since refuses `<Item>` as an unknown
element.

## Stacks

A **stack** places what it holds one after another: `<VStack>` in a column, and `<HStack>` in a row. It's for a window
whose words the document can't know the length of.

```xml
<VStack name="page" x="12" y="12" width="356" spacing="10">
  <HStack name="plea" spacing="12">
    <Visual name="portrait" width="80" height="100"/>
    <Text name="words" overflow="wrap"/>
  </HStack>
  <HStack name="answers">
    <Button name="agree" width="100" height="24" text="Agree"/>
    <HStack name="gap"/>
    <Button name="ask" width="130" height="24" text="Ask An Advisor"/>
  </HStack>
</VStack>
```

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | What a host shows, hides, and places it by. |
| `spacing` | No | The room between its contents, 0 or more, which defaults to `8`. |
| `align` | No | Only on an `<HStack>`: `top`, `center`, or `bottom`, which defaults to `top`. How its shorter contents sit beside its tallest. |
| `x`, `y` | Outermost only | Its position. |
| `width` | See below | How wide it is. |
| `edgeOffsetLeft`, `edgeOffsetRight`, `edgeOffsetTop`, `edgeOffsetBottom` | No | Outermost only, as for [any control](#position-and-size). |
| `centerOffsetX`, `centerOffsetY` | No | Outermost only, as for [any control](#position-and-size). `centerOffsetY` centers the height its contents come to. |

Widths go from the outside in, and heights from the inside out:

- **Width:** the outermost stack needs a `width`, or both `edgeOffsetLeft` and `edgeOffsetRight`. In a `<VStack>`,
  anything without a `width` is as wide as the stack. In an `<HStack>`, everything without one shares the room the rest
  leave, equally.
- **Height:** a `<Text>` or `<FormattedText>` without a `height` is as tall as its lines, wrapped ones included, a
  `<Grid>` as tall as the row of its last shown control, and a stack as tall as its contents. Everything else needs a
  `height`.
- A button or visual with an `<Image>` still takes a missing `width` or `height` from the image.
- A stack takes no `height`, which a reader ignores and lists. With `edgeOffsetBottom` alone it grows upward from there,
  and with `edgeOffsetTop` too it keeps to the top.

Rules:

- A stack holds controls, visuals, [instances](#instances), and other stacks, up to 16 deep. It sits in `<UIScript>`, a tab, a pane, a form,
  or a scrolling page. A form in a stack, a stack in a grid, or anything else in a stack refuses the document.
- What's in a stack takes no `x`, `y`, or edge or center offset, and stacks only nest, so neither takes a `tab` or `pane`. Any of
  them refuses the document.
- Something hidden gives up its room and the spacing beside it, and so does a stack or grid with everything in it hidden.
  A stack that holds nothing keeps its room: in an `<HStack>` it's a spacer, which pushes what's after it to the far end.
- A stack draws nothing of its own, and doesn't scroll. What doesn't fit runs past its edge, so a text that could be
  longer than the screen belongs in a `<TextArea>`, and a stack that could be on a [scrolling page](#scrolling-pages).

A reader from before refuses a stack as an unknown element. That's deliberate: it couldn't know where anything goes.

## Instances

An `<Instance>` places a [scene](#scene) from a document of its own, so a part that's used more than once, or that's easier
to work on alone, is written once:

```xml
<Instance name="mail" scene="parts/dock-icon.uix" x="8" y="8"/>
<Instance name="news" scene="parts/dock-icon.uix" x="108" y="8"/>
```

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | What a host shows, hides, disables, and places it by, and what its events begin with. |
| `scene` | Yes | The scene's path, from the document it's written in, with `/` between folders. |
| `x`, `y` | Yes | Its position. |
| `width`, `height` | No | Its size. Each defaults to the scene's. |
| `edgeOffsetLeft`, `edgeOffsetRight`, `edgeOffsetTop`, `edgeOffsetBottom` | No | As for [any control](#position-and-size). |
| `centerOffsetX`, `centerOffsetY` | No | As for [any control](#position-and-size). |
| `repeats` | No | `true` for one that's placed once for each [row](#repeating) a host gives it, which defaults to `false`. |

Positions and offsets in the scene are measured from the instance's corner and size, as a window's are from the window, and
never from less than the scene's `minWidth` and `minHeight`. An instance draws nothing of its own, and doesn't cut off or
shrink what's in it: something past its edge still shows.

An instance goes wherever a control does:

- In a [stack](#stacks) it takes no position. Without a `width`, it's as wide as the stack makes it, or shares a row, as a
  button does. Without a `height`, it has the scene's, and doesn't grow with the words in it.
- In a [grid](#grid) it takes its position and size from its cell.
- On a [scrolling page](#scrolling-pages) it scrolls with the rest, and in a [form](#forms) its fields are the form's.

A scene is private. What's in it has a name that begins with the instance's, such as `mail/icon`, or `card/badge/icon` for an
instance in a scene that's placed too. Events carry those names, so a host knows what was pressed and where, but it can't
change what's inside by them, apart from the scene's [properties](#properties). A scene can then be rearranged without breaking what uses it. Hiding, disabling, or placing
the instance does so for everything in it.

A scene's images, strings, and styles are its own too. A document and the scenes in it may use the same name for different
things, and neither sees the other's. The `path` of an image in a scene starts from the scene's own file.

Rules:

- The document at `scene` has a `<Scene>`. A window, or any other kind of document, can't be placed. A reader that also reads
  Maxis' files can place a path that ends in `.uis`, and [nothing in one is private](UIS.md#placing-a-uis-file). One that
  doesn't refuses it.
- A path that starts with `/`, or has a `:` or a `\`, refuses the document, so a document works wherever its folder goes.
- A scene that's inside itself, through others or not, refuses the document. So do scenes more than 16 deep, and a document
  with more than 10,000 parts once its scenes are in it.
- A page on a page, and a form in a form, refuse the document through an instance too.
- A scene that's missing, or breaks a rule of its own, refuses the document that places it. The error names the scene's file.
- An instance holds [`<Set>`](#properties)s and nothing else. It takes no `tab` or `pane`, which refuse the document: put it
  in the `<Tab>` or `<Pane>`.

A reader from before refuses `<Instance>` as an unknown element. That's deliberate: ignoring it would leave a hole.

### Properties

A scene says what can be changed from outside with `<Property>`, and whatever places it gives each a value with `<Set>`:

```xml
<!-- parts/dock-icon.uix -->
<UIScript version="1">
  <Scene width="92" height="60"/>
  <Property name="title" sets="caption.text"/>
  <Property name="picture" sets="icon.image"/>
  <Image name="blank" path="art/blank.png"/>
  <Button name="icon" x="26" y="0" width="40" height="40" image="blank"/>
  <Text name="caption" x="0" y="45" width="92" height="14" alignment="center" text="Untitled"/>
</UIScript>

<!-- in another document -->
<Image name="mail" path="art/mail.png"/>
<Instance name="mail" scene="parts/dock-icon.uix" x="8" y="8">
  <Set property="title" value="Mail"/>
  <Set property="picture" value="mail"/>
</Instance>
```

`<Property>` sits in `<UIScript>`, in a document with a `<Scene>`:

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | What it's set by. |
| `sets` | Yes | What it changes: the name of something in the scene, a `.`, and one of these. |

| `sets` ends in | On | Takes |
| --- | --- | --- |
| `text` | A text, formatted text, button, checkbox, text field, or text area | Words |
| `image` | A button or visual | The name of an `<Image>` |
| `style` | A box, or a control apart from a grid or region | The name of a `<Style>` |
| `value` | A slider or progress bar | A number, kept in its range and on its step |
| `shown` | A control, visual, box, stack, scrolling page, form, or instance | `true` or `false` |
| `enabled` | A button, checkbox, popup, slider, or instance | `true` or `false` |
| `selected` | A button or checkbox | `true` or `false`; a selected checkbox is checked |
| `rows` | An instance that [repeats](#repeating) | Rows, which only a host gives, so a `<Set>` can't |

For an instance in the scene, it can end in one of that one's properties, such as `badge.title`. That's how a value gets
to a scene inside a scene.

`<Set>` sits in an `<Instance>`:

| Attribute | Required | Value |
| --- | --- | --- |
| `property` | Yes | The property's name. |
| `value`, `string` | One of these | The value, or for words, the name of a `<String>`. |

- A `<Set>` names the images, styles, and strings of the document it's in, or its appearance's. It can't see the scene's.
- A property with no `<Set>` leaves what the scene has.
- Every instance has `shown` and `enabled` without its scene declaring them. They hide and disable all of it.
- A host sets and reads properties while it runs, by the instance's name and the property's. It supplies pictures itself.
- An instance's properties are for what places it. A host can't set those of an instance inside another, unless the outer
  one has a property for it.

These refuse the document:

- A `<Property>` in a document that isn't a scene, or whose `sets` names something that isn't there or doesn't have that
  part.
- Two properties with one name, or one named `shown` or `enabled`, or with a `.` in it.
- A `<Set>` for a property the scene doesn't have, two for the same one, or a value it doesn't take.

A list's items and a popup's rows aren't properties, so a host can't fill one inside a scene.

### Repeating

An instance with `repeats="true"` is placed once for each row a host gives it, such as a list of saved games or the icons on
a desktop:

```xml
<Scroll name="page" x="12" y="12" width="340" height="300">
  <VStack name="list" x="0" y="0" width="320" spacing="4">
    <Instance name="saves" scene="parts/save.uix" repeats="true">
      <Set property="picture" value="blank"/>
    </Instance>
    <Button name="new" height="28" text="New Save"/>
  </VStack>
</Scroll>
```

It sits in a [stack](#stacks) or a [grid](#grid), which gives each row a place. The rows go where the instance is, in the host's
order, and what's after them moves along. Until a host gives it any, there are none.

- **Names:** a host names each row, such as `tuesday`. What's in it is then `saves/tuesday/load`, in events too. A name isn't
  empty, has no `/`, and is the only one like it in the list.
- **Values:** a row gives values to the scene's [properties](#properties), and to `shown` and `enabled`. One it leaves out starts
  as the `<Set>` or the scene has it, and then stays as it is.
- **Changing them:** a row is the same one as long as its name is. It keeps what's typed, chosen, and focused in it wherever
  it moves to. One that goes is forgotten, and starts afresh if it comes back.
- **All at once:** hiding or disabling `saves` does so to every row, those that come later too, and so does a `<Set>` for `shown` or
  `enabled`. A host can also hide, disable, or change one by its name, `saves/tuesday`.
- **Inside a scene:** a repeating instance is as private as the rest. A `<Property>` whose `sets` ends in `rows`, such as
  `saves.rows`, lets whatever places the scene give it rows. That works for a row's own rows too.

A grid with a `height` shows the rows that have a cell in it, and no more. A list that could be long goes in a stack, or a grid
without a `height` in one, on a [scrolling page](#scrolling-pages). A stack or grid that's waiting for rows takes no room in
the stack it's in.

`repeats` outside a stack or grid refuses the document. Everything else about the scene is checked as the document is read,
rows or not. Rows that can't be shown, such as two with one name, a value a property doesn't take, or more than the document
has room for, change nothing, and the host is told.

A reader that has `<Instance>` but not `repeats` shows one row, with the scene's own values. No release was like that.

A reader from before refuses `<Property>` and `<Set>` as unknown.

## Scrolling pages

A `<Scroll>` is a page of controls that can be longer than the room it has, and scrolls up and down under it:

```xml
<Scroll name="settingsPage" x="0" y="0" width="470" height="360">
  <VStack name="rows" x="12" y="14" width="430" spacing="10">
    <Checkbox name="fires" height="20" text="Fires"/>
    <Text name="firesAbout" overflow="wrap" text="Now and then, a building catches fire."/>
  </VStack>
</Scroll>
```

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | What a host shows, hides, and scrolls it by. |
| `x`, `y`, `width`, `height` | Yes | The room it has. |
| `edgeOffsetLeft`, `edgeOffsetRight`, `edgeOffsetTop`, `edgeOffsetBottom` | No | As for [any control](#position-and-size). Both on an axis replace that size. |
| `centerOffsetX`, `centerOffsetY` | No | As for [any control](#position-and-size). |

- Positions on the page are measured from the room's top-left corner while the page is at its top. `edgeOffsetLeft`,
  `edgeOffsetRight`, and `edgeOffsetTop` measure from the page's edges, and `centerOffsetX` from its middle.
  `edgeOffsetBottom` and `centerOffsetY` refuse the document, since a page is as long as its contents.
- The page ends as far below its lowest content that shows as its highest is from the top.
- A page that's longer than its room has a scroll bar down its right edge, as a list does, and is narrower by the bar's
  width. Leave room for it beside what has a place and size of its own. A page that fits has no bar.
- What's outside the room isn't drawn and takes no input.
- The wheel scrolls a list or text area under the pointer while it has more to show that way, and the page otherwise.
  Page Up and Page Down scroll the page that the control with the keyboard is on, or the one under the pointer.
- A control reached with Tab, or worked by a key after the page was scrolled away from it, is brought into view.
- A page holds controls, visuals, boxes, stacks, [instances](#instances), and forms. It sits in `<UIScript>`, a tab, a pane, or a form, and one in
  a form can't hold another. A page on a page, in a stack, or in a grid refuses the document.
- A box `around` a stack is on the same page as the stack, or both are on none.
- It takes no `tab` or `pane`, and draws nothing of its own but its bar.

A reader from before refuses it as an unknown element. That's deliberate: ignoring it would run the page over the rest
of the window.

## Forms

A **form** is a set of controls submitted together: the player fills them in, and Enter or the form's button sends
them all at once.

```xml
<Form name="joinForm" submit="join">
  <TextField name="address" x="12" y="12" width="200" height="24" placeholder="Address"/>
  <TextField name="invite" x="12" y="44" width="200" height="24" placeholder="Invite code"/>
  <Button name="join" x="12" y="80" width="90" height="26" text="Join"/>
  <Button name="cancel" x="110" y="80" width="90" height="26" text="Cancel"/>
</Form>
```

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name its submission reports. |
| `submit` | No | The `<Button>` in the form that submits it. Without one, only the keyboard and lists do. |
| `default` | No | The `<Button>` in the form that Enter presses. See [Enter and Escape](#enter-and-escape). |
| `cancel` | No | The `<Button>` in the form that Escape presses. |
| `clears` | No | `true` or `false`, which defaults to `false`: whether submitting empties the form's text, as a chat does. |

Rules:

- A form holds controls, visuals, stacks, [instances](#instances), and [scrolling pages](#scrolling-pages), and sits in `<UIScript>`, a tab, a
  pane, or a scrolling page. A form in a form, a grid, or a stack, or one that holds anything else, refuses the document.
- `submit`, `default`, and `cancel` each name a button in the form, or in one of its grids, stacks, or scrolling pages.
  Anything else refuses the document. They can name the same one.
- A form in a [`<Scene>`](#scene), a `<Panel>`, a [`<Drawer>`](#drawer), or a [`<Shell>`](#shell) that isn't modal takes no `default` or
  `cancel`, which refuse the document: the game goes on around it, so it would take the keys from the game.
- Forms only nest. A form takes no `tab` or `pane`, and a control in one takes no `pane`: any of them refuses the
  document.
- Positions in a form are the window's content's, as for any control: a form is a set of controls, not a box. It draws
  nothing of its own, and hiding it by name hides what it holds.

A form is submitted by Enter in one of its text fields, a press on its `submit` button, or a double-click on an item in
one of its selectable lists, after the first click has selected it. A host that submits forms:

- Reports one `submitted` with the form's name and the text of each of its text fields and text areas, by name. The
  field's or list's own `submitted`, and the button's `pressed`, aren't reported as well. Every other button in the
  form reports `pressed` as it does anywhere.
- Submits a form whose fields are empty, since only the app knows which ones it needs.
- Submits nothing while the `submit` button is disabled, whichever way the player tries, so an app can hold back a form
  that isn't ready.
- With `clears`, empties the form's text fields and text areas after taking their text, except read-only ones, and
  leaves the keyboard with the one being typed in, even when the button submits, ready for the next. Without it, they
  keep their text, so a player whose form is turned down can correct it.

Enter in a text area adds a line, in a form or out of one. A text field in no form reports `submitted` itself, as it
always has.

A reader from before refuses `<Form>` as an unknown element. That's deliberate: ignoring it would leave a button that
submits nothing.

### Enter and Escape

`default` and `cancel` name the buttons Enter and Escape press, so a window can be answered from the keyboard:

```xml
<Form name="question" default="keep" cancel="keep">
  <Button name="delete" x="12" y="80" width="90" height="26" text="Delete"/>
  <Button name="keep" x="110" y="80" width="90" height="26" text="Keep"/>
</Form>
```

- The key does what a click on the button does: it reports `pressed`, or submits the form if it's the `submit` button.
- A window can have several forms. The key goes to the form of the control with the keyboard, and otherwise to the only
  such button that's shown. With several shown and none of their forms in use, it does nothing.
- Enter in a text field or text area is still theirs, and a button that has the [keyboard](#keyboard) is pressed in
  place of the default. Escape cancels while someone's typing, too.
- An open menu or [popup](#popups) and a title being edited take both keys first.
- Only the window in front answers. A disabled button uses the key up and reports nothing, and a hidden one is passed
  over.
- A host may show the keys on the buttons. Hudini does once the player uses the keyboard, and stops at the next press
  of the mouse.
- The host marks the default button when the document gives it no `style` or `image`; Hudini fills it with the
  accent. A styled one looks as its style
  says, so style it as the one to press.

Don't make a button that loses work the `default`. Leave both off a window that stays open beside a game that uses
those keys.

A reader from before ignores both and lists them: the buttons still work, and the keys do nothing.

## Keyboard

Tab moves the keyboard through a window's controls in the order the document lists them, and Shift+Tab goes back. A
document says nothing more about it, so list controls in the order someone would fill them in.

- Tab stops at buttons, checkboxes, sliders, popups with rows, selectable lists with items, and text
  fields and areas that aren't `readOnly`. It
  passes over what's hidden or disabled, and goes around at the ends.
- Tab also stops at what can only be scrolled, while it has more to show: a list that isn't selectable, a `readOnly`
  text area, and a [scrolling page](#scrolling-pages) with nothing else on it to stop at. Up, Down, Home, and End
  scroll it. A click doesn't give it the keyboard.
- Before the controls, Tab stops once at the row of [tabs](#tabs) and once at the [sidebar](#sidebar), at the page that
  shows. On the tabs, Left and Right switch to the one beside it, and in the sidebar Up and Down do. Home and End go to
  the first and last. They pass over a disabled tab, stop at the ends, and report what a click does. Tab passes by a row
  with no other page to go to, and a click on one doesn't give it the keyboard. Other toolbar items aren't stops.
- Space or Enter presses a button with the keyboard.
- In a selectable list, once clicked or reached, Up, Down, Home, and End move the choice, which reports `selected` as a
  click does. Enter submits the chosen item as a double-click does, in place of the `default` button.
- Every other control keeps the keys it has when it's clicked.
- The host marks the control Tab reached, whatever its style or image.
- In a modal window or shell, Tab always works. In any other, it's the game's until a control has the keyboard. After that, a
  click elsewhere gives it back, and so does Escape when no `cancel` button takes it.
- Clicking a button doesn't give it the keyboard, so the next Space is still the game's.

## Title bar

A document can describe what goes in its window's title bar. The host's window frame draws the bar: its height, its
close and minimize buttons, the title, and dragging. Positions in the document are still the content's, below the
bar, so adding these moves nothing.

```xml
<UIScript version="1">
  <Window width="480" height="300"/>
  <ToolbarItem name="back" title="Back"/>
  <ToolbarItem name="go" title="Go"/>
  <TitleField name="address" placeholder="Path"/>
  ...
</UIScript>
```

`<ToolbarItem>` is a button on the bar.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name the host uses for it, as for a control. |
| `title` | Yes | The item's text. |
| `tab` | No | A `<Tab>` the item shows, which makes the item that tab's. See [Tabs](#tabs). |

Items sit at the bar's right end in document order, the last at the right edge. A click reports `pressed` with its
name, as a button does. A host decides whether that happens on the press or the release, as it does for its buttons;
Hudini reports both on the press. A host can dim an item, and show it held down. An item that names a
[`<Tab>`](#tabs) works as one with no code of the app's.

`<TitleField>` makes the title editable, as an address bar is. It takes `name`, which is required, and
`placeholder`. A document has at most one. While the title field is empty, the bar shows the placeholder in place of
a title.

The `title` and `placeholder` of these elements are literal text. They don't take string references yet.

A host that draws a title bar:

- Places the items at the bar's right end. A host may leave a window's title out.
- For the title field: a click starts an edit. Enter reports `submitted` with the text, and Esc or a click elsewhere
  puts the old text back. A click on one of the same window's toolbar items keeps the edit, so an item such as Go
  acts on what was typed. The host reads and sets it by name, as it does a text field; while an edit is under way,
  reading it gives what has been typed so far. A disabled title field can't be edited.

A host that shows a document without a title bar doesn't draw the bar's elements. They aren't errors there.

## Menus

A document can describe the menus its interface puts in a menu bar: a global one, as a desktop shows the focused
app's menus along the top of the screen, or one inside its window, as the host chooses.

```xml
<UIScript version="1">
  <Window width="400" height="300"/>

  <Menu name="notesMenu" title="Notes" hotkey="N">
    <MenuItem name="newNote" title="New Note" hotkey="N" shortcut="Ctrl+N"/>
    <Menu name="sortMenu" title="Sort By" hotkey="S">
      <MenuItem name="sortByDate" title="Date" hotkey="D"/>
      <MenuItem name="sortByTitle" title="Title" hotkey="T"/>
    </Menu>
    <MenuSeparator/>
    <MenuItem name="clearAll" title="Clear All Notes" hotkey="C"/>
  </Menu>

  <List name="notes" x="10" y="10" width="380" height="250" selectable="true"/>
</UIScript>
```

A menu holds its items, separators, and submenus. A `<Menu>` directly inside `<UIScript>` goes in the menu bar, and a
`<Menu>` inside another is a submenu: an entry in its parent that opens another menu beside it. Submenus nest to any
depth. Menus appear in the bar in document order, and everything in a menu appears in the order it's written.

A menu's items and separators may instead sit directly in `<UIScript>`, each naming its menu with `menu`, as a control
names its pane with `pane`. This is the form menus had before they nested, and it still reads the same:

```xml
<Menu name="notesMenu" title="Notes" hotkey="N"/>
<MenuItem menu="notesMenu" name="newNote" title="New Note" hotkey="N" shortcut="Ctrl+N"/>
<MenuSeparator menu="notesMenu"/>
<MenuItem menu="notesMenu" name="clearAll" title="Clear All Notes" hotkey="C"/>
```

A menu uses one form or the other. One that holds anything can't also be named by a `menu` attribute, and a submenu
only nests, so a menu with submenus holds all of its contents.

`<Menu>` is one drop-down menu, or a submenu.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name a flat item uses to join it. |
| `title` or `string` | Yes, one | The text in the menu bar, or a submenu's entry in its parent, literal or a `<String>`. |
| `hotkey` | No | One letter or digit. With Alt held, it opens a menu in the bar. On a submenu, it opens the submenu while its parent is open. |
| `role` | No | `file`, `edit`, `view`, or `help`: the host's standard menu this one adds to. Only a menu in the bar takes it. |

`<MenuItem>` is a choice in a menu.

| Attribute | Required | Value |
| --- | --- | --- |
| `menu` | Only when flat | The name of the `<Menu>` it joins. An item inside a menu must not have it. |
| `name` | Yes | The name the host uses for it, as for a control. |
| `title` or `string` | Yes, one | The text in the menu, literal or a `<String>`. |
| `hotkey` | No | One letter or digit that picks it while its menu is open. |
| `shortcut` | No | A key combination that picks it from anywhere, such as `Ctrl+N` or `Ctrl+Shift+S`. |

`<MenuSeparator>` is a line between groups of items. It takes `menu` when flat, and nothing when nested.

Rules:

- A menu may be empty, and so may a submenu.
- A menu or item takes `title` or `string`, not both. A `string` that names no `<String>` refuses the document.
- Menus in the bar use different `hotkey`s from each other. Within one menu, its items and submenus use different
  `hotkey`s from each other. Both ignore case.
- A `<MenuItem>` or `<MenuSeparator>` inside a menu that also has a `menu` attribute, a `role` on a submenu, a flat
  item naming a menu that holds anything, or a menu element inside anything other than `<UIScript>` or a `<Menu>`,
  refuses the document.
- `name`s stay unique across the whole document, however deep they nest.
- A `shortcut` is `Ctrl`, `Alt`, and `Shift` in any combination, each at most once and joined with `+`, then one
  letter or digit. It needs `Ctrl` or `Alt`, so typing into a text field never triggers it. No two items in a
  document use the same shortcut, ignoring case.
- An item that names an undeclared menu refuses the document.
- A `role` the reader doesn't know is ignored and listed, so the menu shows as the document's own.

A host that shows menus:

- Shows the focused interface's menus in the bar, after any menus of its own, or a window's menus in a bar of its
  own under its title bar.
- Reports a chosen item as `pressed` with the item's name, however deep its submenu. Opening a menu or submenu
  reports nothing.
- Opens a submenu from its entry, such as on hover or with the right arrow, and marks the entry so it reads as a
  submenu rather than an item. A host that can't show a submenu beside its parent may show it in place of the parent,
  with a way back.
- Treats a disabled submenu's entry as it does a disabled item: it can't be opened, and nothing in it can be picked,
  shortcuts included.
- Lets the host disable and check items, as for controls.
- Draws `hotkey` and `shortcut` in the menu so people can learn them.
- May keep shortcuts for its own menus, such as Ctrl+Q to quit. Those win over a document's, so a host should list
  the ones it keeps.
- If it has standard menus, merges a document's menu into the one its `role` names, the document's items first. A
  menu without a `role` whose title is exactly `File`, `Edit`, `View`, or `Help` merges the same way. A standard item
  yields to a document's item with the same shortcut.

## Sidebar

A document can give its window a sidebar down its left: a list of [panes](#panes), as GNOME Settings has, where
choosing a row shows that pane's controls.

```xml
<UIScript version="1">
  <Window width="380" height="200"/>

  <Sidebar name="panes" width="130"/>
  <Pane name="general" title="General">
    <TextField name="name" x="96" y="10" width="200" height="26"/>
  </Pane>
</UIScript>
```

`<Sidebar>` takes `name` and `width`, both required, and a document has at most one. It has no position: it sits
beside the content rather than in it, so `<Window>`'s size and every control's position are the content's, and adding
a sidebar moves nothing. A second `<Sidebar>`, or a width that isn't positive, refuses the document.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name a selection is reported with. |
| `width` | Yes | How wide it is, a positive number. |

Rules:

- A sidebar's rows are its panes. A sidebar with no panes, or one that holds anything, refuses the document.
- Panes need a sidebar: panes without one refuse the document.

A host that shows sidebars:

- Draws it down the window's left, the window's full height, and makes the window wider by its width. When a
  resizable window resizes, the sidebar keeps its width, and the content takes the rest.
- Sets it apart from the content, such as with its own shade, and marks the selected row.

## Panes

Each of a sidebar's rows is a **pane**, and choosing a row shows that pane's controls in place of the others'. The
document says which controls and visuals each pane holds, so the host shows one pane at a time with no code of the
app's, and a designer that runs no code shows them the same way.

```xml
<UIScript version="1">
  <Window width="380" height="200"/>

  <Sidebar name="panes" width="130"/>
  <Pane name="general" title="General">
    <Text name="nameLabel" x="12" y="12" width="80" height="20" text="Name"/>
    <TextField name="name" x="96" y="10" width="200" height="26"/>
  </Pane>
  <Pane name="advanced" title="Advanced">
    <Button name="reset" x="12" y="10" width="120" height="26" text="Reset"/>
  </Pane>
</UIScript>
```

A pane holds its controls and visuals, and one directly in `<UIScript>` shows on every pane. A visual's `<Image>`
stays in `<UIScript>`, with the other resources, so any pane's visuals can show it.

A pane's controls may instead sit directly in `<UIScript>`, each naming its pane with `pane`, as menu items can name
their menu. This is the form panes had before they nested, and it still reads the same. Visuals have no such form: one
in a pane is always inside it.

```xml
<Pane name="general" title="General"/>
<Text name="nameLabel" x="12" y="12" width="80" height="20" text="Name" pane="general"/>
```

A pane uses one form or the other: one that holds anything can't also be named by a control's `pane`.

`<Pane>` is one of the sidebar's rows, in document order.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name controls use for it. |
| `title` | Yes | The row's text. |

Rules:

- A pane holds controls, visuals, and [forms](#forms) only, not resources, other panes, or anything else, and a control in a pane takes
  no `pane` of its own. Either refuses the document.
- A `pane` that names no pane, or a pane that holds anything, refuses the document.
- Positions in a pane are the window's content's, as for any control: a pane is a set of controls, not a box.
- The first pane starts selected.

A host that shows panes:

- Shows each pane's `title` as a sidebar row, in order, and shows a control or visual in a pane only while that pane's
  row is selected, as well as when the host hasn't hidden it. A host hiding one and a pane hiding it are separate:
  switching panes never shows what the host hid.
- Reports a row's selection as `selected`, with the row's index and the pane's name, so an app can follow it, such as
  by retitling its window.
- With no row selected, shows only the controls and visuals in no pane.

A reader without panes refuses `<Pane>` as an unknown element. That's deliberate: a reader that drew the document
without them would draw every pane's controls over each other.

## Tabs

A window's toolbar items can switch **tabs**, as a game's city panel switches between its figures, its ordinances,
and its neighbours: each tab is a set of controls, and choosing its item shows them in place of the other tabs'.
Tabs are panes' twin for the title bar. A sidebar switches panes and the toolbar switches tabs, and they're separate
elements so that the two can never switch the same set of controls.

```xml
<UIScript version="1">
  <Window width="300" height="180"/>

  <ToolbarItem name="cityTab" title="City" tab="city"/>
  <ToolbarItem name="ordinancesTab" title="Ordinances" tab="ordinances"/>
  <ToolbarItem name="refresh" title="Refresh"/>

  <Tab name="city">
    <Text name="populationLabel" x="12" y="14" width="120" height="14" text="Population"/>
    <Text name="population" x="140" y="14" width="148" height="14"/>
  </Tab>
  <Tab name="ordinances">
    <Button name="curfew" x="12" y="10" width="140" height="26" text="Curfew"/>
  </Tab>
</UIScript>
```

A tab holds its controls and visuals, and one directly in `<UIScript>` shows on every tab. A visual's `<Image>`
stays in `<UIScript>`, with the other resources. A tab has no title: its toolbar item gives its text.

| Attribute | Required | Value |
| --- | --- | --- |
| `name` | Yes | The name toolbar items use for it. |

Rules:

- Exactly one `<ToolbarItem>` names each tab with `tab`. A tab no item names, two items naming the same tab, or a
  `tab` that names no tab refuses the document. A toolbar item without `tab` stays an ordinary item.
- A tab holds controls, visuals, and [forms](#forms) only, not resources, panes, other tabs, or anything else. Anything else refuses
  the document.
- Tabs only nest. A control takes no `tab`: one that does refuses the document, rather than being read as a control
  on every tab.
- A tab may hold nothing, for a tab whose content the host draws.
- A document may have both tabs and panes. A control or visual sits in one of them at most, and one in a tab shows
  whichever pane is selected.
- Positions in a tab are the window's content's, as for any control: a tab is a set of controls, not a box.
- The first tab, in document order, starts selected.

A host that shows tabs:

- Shows a control or visual in a tab only while that tab's item is selected, as well as when the host hasn't hidden
  it. A host hiding one and a tab hiding it are separate: switching tabs never shows what the host hid.
- Shows the selected tab's item held down, and the others not.
- Selects a tab when its item is clicked, unless the item is disabled, and still reports `pressed` with the item's
  name, so an app can follow it, such as by retitling its window. Setting an item's selection by name selects its
  tab, and reports no event.
- Reports nothing for a click on the selected tab's item, which has nothing to do. A host whose windows move by their
  title bars moves the window from there too, so a bar full of tabs can still be grabbed.

A reader without tabs refuses `<Tab>` as an unknown element. That's deliberate: a reader that drew the document
without them would draw every tab's controls over each other. A reader that knows toolbar items but not `tab` never
sees one alone, since a document with `tab` has a `<Tab>` too.

## Events

Controls report what the person does as events carrying the control's name.

| Event | Reported when |
| --- | --- |
| `pressed` | A button, toolbar item, menu item, or status item is chosen. Opening a menu or submenu reports nothing. |
| `toggled` | A checkbox is checked or unchecked, with whether it's now checked. |
| `submitted` | Enter is pressed in a text field or title field, with its text, or an item in a selectable list is double-clicked, with the item's text. In a [form](#forms), either one, or the form's button, reports the form's name with its fields' text instead. |
| `changed` | A text area's text changes by typing or an edit, with its text, where the reader reports it; or a slider moves, with its value. |
| `committed` | A slider is let go, or a key moves it, with the value it ended on. |
| `selected` | A selectable list, sidebar, or popup has a different row picked, with its index, and a sidebar's with its pane's name or a popup's with its row's. |

A handler checks the kind, so `submitted` from a list and from a field are told apart by name.

## Compatibility

Every element and attribute in this spec is part of one format. A reader may implement part of it, as Hudini doesn't
read submenus yet, so the rules below make a partial reader safe: a document that uses what a reader lacks is
refused, or drawn plainer but still correct, never drawn wrong.

A reader treats documents it doesn't fully understand like this:

| What the reader finds | What it does |
| --- | --- |
| A `version` newer than it supports | Refuses the document. |
| A `requires` name it does not know | Refuses the document. |
| An element it does not know | Refuses the document. |
| An attribute it does not know | Ignores it and lists it. |

These rules set how the format grows:

- A new attribute must be safe for an older reader to ignore, giving a plainer but still correct interface. If
  ignoring it would silently change behavior, add an element instead.
- New elements always stop older readers, because skipping one could leave an interface silently incomplete.
- An element's section says what it may hold. Letting an element hold others is a change older readers can't follow,
  so where an element already exists flat, the flat form keeps working, as menus' does.
- `version` only increases when existing documents or meanings change, which the draft avoids.

`requires` names parts of the format a document needs, for an addition that an unknown element alone wouldn't stop
an older reader from misreading. None are defined today. Before 2026-11-20, menus, sidebars, shelves, and panes were
modules named `menus`, `sidebar`, `shelf`, and `panes`; a reader accepts those four names and they mean nothing, so
documents written then still read. New documents leave them out.

A misspelled attribute also lands in the reader's list of ignored attributes rather than failing, so hosts should log
that list during development.

## Errors

Loading a document gives a complete, valid model or an error explaining the problem, with the line number when it
relates to one element. There is no partial result.

## Host responsibilities

The format leaves to the host everything about live data and drawing. A host:

- Supplies the [scenes](#instances) a document places, by path.
- Supplies images and strings, and reports which it couldn't. A missing string shows its table and index instead.
- Shows and hides controls, disables buttons, checkboxes, popups, and items, and marks toggles or choices, by name.
- Sets text at runtime, the value of a progress bar, a list's items and selection, and a popup's rows and pick. A host's own items
  are the source of what a selection's index means, and setting a selection reports no event.
- Gives an instance that [repeats](#repeating) its rows, and names them so each stays itself as the list changes.
- Gives the view a new size when the space around anchored controls changes, and never below the document's
  minimum on either axis.
- Places what the document leaves to it, such as a region's contents.
- Keeps a click on the interface from also reaching whatever is behind it, and decides which view gets the pointer
  when views overlap.
- Draws any window frame or background behind the view.
- Chooses the fonts, default text sizes, and corners. A document sets sizes through `<Style>`, and asks for a
  fixed-width font with `font="monospace"` and the titles' with `font="title"`, but can't name a font file.

## Readers

### Hudini

Hudini reads version 1, all of this spec but submenus, which it refuses (`UIScriptError.unsupportedSubmenu`) until it
shows them. A host can also read a game's windows with an [appearance](https://tonytins.github.io/Hudini/documentation/hudini/themes-and-appearances/): a separate
document of images, styles, fonts, themes, and scroll bar art they share, which a window uses by name without
declaring. It isn't part of this spec, and no element of it appears in a window. [The documentation site](https://tonytins.github.io/Hudini/documentation/hudini/) says
how a Swift host uses Hudini, and [UIS.md](UIS.md) how it reads `.uis` files into the same model.

## Change log

Newest first. Hudini kept the spec before 2026-11-20 and again since 2026-12-10, and VentureOS kept it in between.
Changes before the draft are in Hudini's history.

- **2027-01-01:** A `<Property>` can set a box's `style`. `version` stays `1`.
- **2027-01-01:** An `<Instance>` can place a `.uis` file, for a reader that reads them. `version` stays `1`.
- **2027-01-01:** `repeats` on an `<Instance>`, which places it once for each row a host gives, and `rows`, for a `<Property>`
  that passes them on. `version` stays `1`.
- **2027-01-01:** `<Property>`, for what a scene lets whatever places it change, and `<Set>`, which an `<Instance>` holds to
  give one a value. A reader from before refuses them; `version` stays `1`.
- **2027-01-01:** `<Instance>`, which places a scene from a document of its own. A reader from before refuses it as an
  unknown element; `version` stays `1`. A `/` in a name refuses the document, where it was allowed before.
- **2027-01-01:** `<Scene>`, a root in place of `<Window>`, for a size and what's in it with no place on the screen. A
  reader from before refuses it as an unknown element; `version` stays `1`.
- **2026-12-26:** Tab stops at tabs and the sidebar, and the arrow keys switch them. Nothing in the format changed;
  `version` stays `1`.
- **2026-12-26:** `<Drawer>`, a root in place of `<Window>`, for a panel that slides in from the side of the screen. A
  reader from before refuses it as an unknown element; `version` stays `1`.
- **2026-12-24:** `<Shell>`, a root in place of `<Window>`, for an interface that takes the whole screen. A reader from
  before refuses it as an unknown element; `version` stays `1`.
- **2026-12-24:** `centerOffsetX` and `centerOffsetY`, which center something across or down its window. A reader from
  before ignores and lists them, and places it at its `x` and `y`; `version` stays `1`.
- **2026-12-24:** `alignment` on `<Button>`. A reader from before ignores it and centers the words; `version` stays `1`.
- **2026-12-24:** `heading`, `value`, `dim`, `primary`, `good`, and `warning` are styles a document can use without
  defining them. A reader from before refuses one that does, as an undefined style; `version` stays `1`.
- **2026-12-24:** `font="title"` on `<Style>`. A reader from before refuses it as an invalid value; `version` stays `1`.
- **2026-12-24:** `selectedBackgroundColor` on `<Style>`, with its `dark` twin. A reader from before ignores it and
  lists it, and a selected button keeps its background: if its `selectedTextColor` was picked for the fill, its words
  may be hard to read there. `version` stays `1`.
- **2026-12-24:** `good` and `warning` color roles. A reader from before refuses a document that uses one, as an invalid
  color; `version` stays `1`.
- **2026-12-24:** `<Scroll>`, a page of controls longer than its room. A reader from before refuses it as an unknown
  element; `version` stays `1`. Tab also stops at a list or `readOnly` text area that can
  only be scrolled.
- **2026-12-24:** Tab moves the keyboard between controls. Nothing in the format changed; `version` stays `1`. A selectable
  list takes the arrow keys and Enter.
- **2026-12-24:** `default` and `cancel` on `<Form>`, the buttons Enter and Escape press. A reader from before ignores
  them and lists them, and the keys do nothing; `version` stays `1`.
- **2026-12-24:** `<Popup>`, a button that opens a list the host fills, reporting `selected` with the row's name. A
  reader from before refuses it as an unknown element; `version` stays `1`.
- **2026-12-24:** `<Box>`, a filled, outlined rectangle behind everything else, with a place of its own or `around` a
  stack. A reader from before refuses it as an unknown element; `version` stays `1`.
- **2026-12-24:** `style` on `<Panel>`, for its background and the line along the side that faces the game. A reader
  from before ignores it and lists it, and the host draws the background; `version` stays `1`.
- **2026-12-22:** `<VStack>` and `<HStack>`, which place what they hold in a column or row, sized by its words. A
  reader from before refuses them as unknown elements; `version` stays `1`.
- **2026-12-22:** `image` is optional on `<Visual>`, for a picture the host supplies. A reader from before refuses a
  visual without one; `version` stays `1`.
- **2026-12-22:** `overflow` on `<Text>`, `<FormattedText>`, and `<Button>`, which wraps or shortens text wider than
  its control. A reader from before ignores it and lists it, and the text runs past the edge; `version` stays `1`.
- **2026-12-22:** `<Form>`, a set of controls submitted together by Enter, a button it names with `submit`, or a
  double-click in a list, with `clears` to empty its text afterward. A reader from before refuses it as an unknown
  element; `version` stays `1`.
- **2026-12-22:** `<Checkbox>`, a box and its label that a click or Space checks and unchecks, reporting `toggled`,
  with `image` and `checkedImage` for its box. A reader from before refuses it as an unknown element; `version` stays
  `1`.
- **2026-12-22:** A click on the selected tab's item reports nothing, where it reported `pressed`, and a host may move
  the window by it. Documents don't change.
- **2026-12-10:** Hudini keeps the spec again, as VentureOS is archived, and the spec describes what Hudini reads,
  with submenus kept for Hudini to show later. Gone with VentureOS, which alone read them: `<Shelf>`; a sidebar that
  holds controls or whose rows the host fills, and its `edge`; status items that hold menus, controls, or visuals,
  and their `width` and `height`; a window's `subtitle`; toolbar items' `image` and `placement`; and `default` and
  `tone` on `<Button>`. A document with an element from that list is refused as an unknown or invalid element; an
  attribute from it is ignored and listed, as any unknown attribute is. `version` stays `1`.
- **2026-12-10:** A `<Grid>` holds controls in cells of one size, `cellWidth` by `cellHeight`, in place of `<Item>`s,
  which are gone with `itemWidth`, `itemHeight`, and `titles`. A grid lays its controls out and chooses nothing, so
  `selected` and `submitted` no longer come from grids, and it doesn't scroll: one whose controls don't fit refuses
  the document. Hudini reads it first; VentureOS still reads grids of items until it's converted. A reader from
  before refuses a grid of controls, since a grid held only items; `version` stays `1`, as the draft allows.
- **2026-12-04:** `string` on `<Menu>` and `<MenuItem>`, in place of `title`, names a `<String>` for the title, so
  menus are translated with the rest of an interface's text. Hudini reads it first. A reader from before ignores
  `string` and refuses the menu for its missing `title`; `version` stays `1`.
- **2026-12-03:** `default` and `tone` on `<Button>`, from VentureOS: the button Return presses, drawn apart, and
  `tone="alternate"`, a button's other neutral look. A window has one default at most. A reader from before ignores
  both and lists them, giving plain buttons; `version` stays `1`.
- **2026-11-25:** `<Tab>`, a set of controls and visuals that a toolbar item switches, as a sidebar switches panes,
  and `tab` on `<ToolbarItem>`, which names the item's tab. Tabs only nest, and a control with `tab` is refused.
  Hudini shows them first; VentureOS refuses them for now. A reader from before refuses `<Tab>` as an unknown
  element; `version` stays `1`.
- **2026-11-25:** `<StatusItem>`, a root in place of `<Window>` or `<Panel>`: an app's item in a menu bar, a button,
  a drop-down of its menus, or a panel of its controls, after the sidebar's logic. A reader from before refuses it as
  an unknown element; `version` stays `1`.
- **2026-11-25:** `<Slider>` is back with one job, choosing a value from `minValue` to `maxValue`, as Hudini reads it,
  with an optional `step` it snaps to, and `committed` when it's let go beside `changed` as it moves. It runs along
  its longer side. One with `scrolls` or `direction` is still refused. A reader from before `step` ignores it and
  gives a slider that doesn't snap; `version` stays `1`.
- **2026-11-24:** `<Grid>`, items of one size, pictures, colors, or plain tiles, in rows that wrap and scroll, one of
  them chosen, and `<Item>`, which a grid holds. `selected` and `submitted` carry a grid item's name. A reader from
  before refuses a grid as an unknown element.
- **2026-11-24:** `<Slider>` is gone, with `scrolls` and `direction` on `<Button>` and `orientation`: lists and text
  areas scroll by themselves, with a bar the host draws. `changed` is a text area's alone. `version` stays `1`, since
  the spec is a draft; a reader refuses a document that still has a slider or a scroll button, with what to do, and
  ignores `orientation` like any unknown attribute. A level to show is a `<ProgressBar>`; the format has no control
  for choosing a value now.
- **2026-11-24:** `<TextArea>` and `<TextField>` list `alignment`: an area aligns each line, and a field its text
  while it fits. Readers already accepted it there; one that draws them on the left is plainer but still correct.
- **2026-11-24:** A `<Sidebar>` may hold controls and visuals in place of rows, placed from its own corner. One that
  does has no rows and no panes. A reader from before refuses it.
- **2026-11-24:** `<Sidebar>` takes `edge`, `left` or `right`, the window's edge it runs down; left is the default. A
  reader from before ignores it and draws the sidebar on the left.
- **2026-11-24:** A `<Pane>` may hold visuals as well as controls; their `<Image>`s stay in `<UIScript>`. Visuals
  have no flat form. A reader from before refuses a visual in a pane.
- **2026-11-24:** A host may leave a window's title out of its title bar, and a subtitle then takes the title's
  place. The format is unchanged: the title was never the document's.
- **2026-11-20:** A `<Pane>` may hold its controls, which then take no `pane`. The flat form, with `pane` on each
  control, still reads the same, and a pane uses one form or the other.

- **2026-11-20:** VentureOS keeps the spec, and Hudini reads a subset of it. Modules are gone: menus, sidebars,
  shelves, and panes are ordinary elements, and a subset reader refuses them as unknown elements, as it would any
  other. `requires` stays, and accepts the old module names, which mean nothing. The rule that only modules' elements
  nest becomes each element's section saying what it may hold. Added from VentureOS's drafts: `<Shelf>`, `<Pane>`
  and `pane` on controls, a window's `subtitle`, and toolbar items' `image` and `placement`.
- **2026-11-20:** Modules may let their elements nest, while core elements stay flat, so nesting needs no new
  `version`. `menus` nests first: a `<Menu>` holds its items, separators, and submenus, and the flat form with `menu`
  still reads the same. Submenus are new, and nest only.
- **2026-11-20:** `<Panel>` in place of `<Window>`, from VentureOS: a strip pinned to the top or bottom of the
  screen, such as a HUD bar, a dock, or a menu bar. It's core, needing no `requires`, as VentureOS wrote it. Unlike
  VentureOS's draft, it takes `minWidth` and `minHeight`, for a panel stretched across the screen.
- **2026-11-12:** `resizable` on `<Window>`, from VentureOS: a grip in the corner resizes the window within its
  smallest size.
- **2026-11-12:** Styles take color roles, size roles, and `dark` twins, from VentureOS's draft. Hex colors and pixel
  sizes work as before.
- **2026-11-12:** A toolbar item's click follows the host's buttons, on the press or the release, rather than always
  on the release. The title bar's `title` and `placeholder` are literal text for now.
- **2026-11-12:** Added from VentureOS, which built and tested each of them first: `<TextArea>` and `follows`, `font`
  on `<Style>`, double-clicking a selectable list, the title bar's `<ToolbarItem>` and `<TitleField>`, the `menus`
  and `sidebar` modules, and an Events section.
- **2026-11-12:** Marked the format as a draft that changes on `main`, with `version` frozen at `1`. Documents use
  `.uix`. `requires` now names optional modules a host may never implement, rather than features newer than the
  reader.
