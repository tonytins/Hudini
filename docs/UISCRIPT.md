# UIScript in Hudini

A UIScript document is an XML file (`.uix`) describing one interface: its window
size, resources, styles, decorative images, and controls. `UIScript` reads it and
`UIView` builds, updates, and draws it. The host game owns live data, actions,
images, and localized text.

**The format's spec is [UIScript Extended](uiscript/UIX.md),** which Hudini keeps.
VentureOS kept it from 2026-11-20 until 2026-12-10, when it came back here; the
spec now describes what Hudini reads. The original Maxis format (`.uis`) is
described in [UIS.md](uiscript/UIS.md).

This page says how a Swift host uses both forms. Hudini reads `.uis` files into
the same model; see [Reading `.uis` in Hudini](uiscript/UIS.md#reading-uis-in-hudini).

## What Hudini reads

Hudini reads version 1 of the spec, all of it but submenus: a `<Menu>` inside
another is refused (`UIScriptError.unsupportedSubmenu`) until Hudini shows them.
Everything else, from the document rules to which values refuse a document, is as
the spec says. Where the spec leaves a choice to the host, Hudini:

- Draws a slim scroll bar in lists and text areas, inside the control. See
  [Scroll bars and sliders](#scroll-bars-and-sliders).
- Reports a button's, checkbox's, and toolbar item's press when the pointer goes down.
- Draws a sidebar on the window's left.
- Accepts `menus`, `sidebar`, `shelf`, and `panes` in `requires`, the names of the
  old modules, which mean nothing (`UIScript.retiredFeatures`). Any other name
  refuses the document.

An element the spec dropped on 2026-12-10, `<Shelf>` or `<Item>`, is refused as an
unknown element whose message says it was removed (`UIScript.retiredElements`
lists them), and an attribute it dropped, such as a window's `subtitle`, is ignored
and listed.

An unknown attribute, such as a misspelled one, lands in
`ignoredAttributes` rather than failing, so hosts should log that list during
development:

```swift
let script = try UIScript(contentsOf: url)
for ignored in script.ignoredAttributes {
    print("Line \(ignored.line): \(ignored.element) ignores '\(ignored.attribute)'.")
}
```

See [`chatdialog.uix`](../Demo/Sources/hudini-demo/Resources/chatdialog.uix) and
[`livepanel1024.uix`](../Demo/Sources/hudini-demo/Resources/livepanel1024.uix) for
complete examples, and
[`city/citypanel.uix`](../Demo/Sources/hudini-demo/Resources/city/citypanel.uix) for
tabs, and [`city/tools.uix`](../Demo/Sources/hudini-demo/Resources/city/tools.uix) for
a grid.

## Using a document

```swift
let view = UIView(
    script: script,
    resolveString: { resource in text(for: resource) }, // See "Reading CST text".
    loadImage: { loadTexture(for: $0) }
)
guard let history = view.list(named: "history") else { /* report it */ }
history.items = messages

// Each frame:
for event in view.update(at: origin) { /* handle .pressed, .toggled, .submitted, .submittedForm, .changed, .committed, and .selected */ }
view.draw(at: origin) { name, bounds in /* draw into regions */ }
view.drawTooltip(at: origin) // After every view, so nothing covers it.
```

- Create the view after `InitWindow` when passing `loadImage`, and keep it. The
  `loadImage` closure receives each `<Image>` and decides whether to use its `path`
  or its `assetID`.
- Own the textures, and unload them before `CloseWindow`.
- Check `view.missingImages` and `view.missingStrings` to find what could not be
  supplied. A missing string shows its table and index instead, and a missing image
  a 24-pixel stand-in with a red outline.
- Show and hide controls with `setHidden(_:named:)`, which also hides everything in a
  grid, tab, or pane hidden by name, disable buttons, checkboxes, and toolbar
  items with `setDisabled(_:named:)`, and mark toggles or choices with
  `setSelected(_:named:)`.
- Set text of any length with `setText(_:named:)`, and let the control's `overflow`
  wrap or shorten it. `text(named:)` still returns the whole text. The view measures
  again only when the text, the control's width, or the theme changes. For text you
  draw yourself, the theme's `wrappedLines` and `fitted` do the same.
- Show a picture from the game's data, such as a portrait, in a `<Button>` or `<Visual>`
  with `setImage(_:named:)`. It keeps its shape, and a selected button gets a border in
  the accent. The game owns the texture: pass `nil` before unloading it.
- Draw a button yourself, such as a swatch of a color the game picks, with
  `drawButton`. Return `true` for the buttons it drew and `false` for the rest,
  which the view draws as usual. It gets the state the button's image would
  show, `.pressed` for a selected one, and the button still reports presses.
- A document's tabs switch themselves: pressing a toolbar item that names a tab
  shows that tab's controls in place of the others', and still reports `.pressed`.
  Pressing the selected tab's item reports nothing, and in a `WindowFrame` drags the
  window, as the rest of the title bar does.
  `selectedTab` says which is showing, and `setSelected(true, named:)` on a tab's
  item switches to it without an event. One tab is always selected, so deselecting
  its item does nothing. Hiding a control with `setHidden(_:named:)` is separate:
  switching tabs never shows what the host hid, and `isHidden(named:)` only reports
  what the host hid.
- Panes switch the same way from a `WindowFrame`'s sidebar: clicking a row shows
  that pane and reports `.selected` with the sidebar's name, the row's index, and
  the pane's name as its `item`.
  `selectedPane` says which is showing, and `setSelected(_:named:)` with a pane's
  name selects it, or, deselecting it, leaves no row selected, which shows only
  what's in no pane. Neither reports an event.
- Call `setWindowSize(_:)` when the space around anchored controls changes, then
  size the window around the view from `windowSize`. A size below the document's
  minimum uses the minimum on that axis.
- Slide or move a whole view by changing the `origin` passed to `update(at:)` and
  `draw(at:)`.
- Read or set a selectable list's choice through its `selectedIndex`. The host's
  own `items` are the source of what the index means, and setting it reports no
  event.
- Change text at runtime with `setText(_:named:)`, and the value of a slider or
  progress bar with `setValue(_:named:)`. Both are cheap enough to call every frame.
  A slider's value is kept in its range and on its `step`.
- Open a window ready for typing with `textField(named:)?.setFocused(true)`, or
  `textArea(named:)?.setFocused(true)`, after taking focus from any other view with
  `clearFocus()`.
- Text fields, text areas, and an edited title paste, copy, and cut with Command on
  macOS and Control elsewhere, with V, C, and X, while they have the keyboard. A
  paste goes at the end of the text, up to the control's `maximumLength`, and leaves
  out what the control doesn't take, such as line breaks in a field. Copy and cut
  take the whole text, and a secure field ignores them.
- Read what was typed in a text area with `text(named:)`, since typing reports no
  event.
- Place something the document leaves to the game with `setBounds(_:named:)`.
- Use `containsPoint(_:origin:)` to keep a click on the interface from also
  reaching the game behind it. It covers visible controls and visuals, so a
  background the host draws itself needs its own check. When views overlap, the
  host decides which one gets the pointer.
- Draw any window frame or background behind the view.
- Choose the fonts, default text sizes, and corners through the `InterfaceTheme`
  passed to the view. A document sets sizes through `<Style>`, and asks for the
  theme's `monospaceFont` with `font="monospace"` and its `titleFont` with
  `font="title"`, but can't name a font file. An
  [appearance](#fonts) can: it names font files, fills the theme's fonts, and gives
  shared styles fonts of their own.

### Scroll bars and sliders

A list or text area draws a slim scroll bar down its right edge once its content
doesn't fit, taking 10 pixels from the text while it shows. Its track scrolls a page,
repeating while held, and its thumb drags. An appearance with a `<ScrollBar>`, even an
empty one, has the classic bar instead: 15 pixels, with arrows that scroll a line. A press on a
bar belongs to it alone: it selects nothing, presses nothing, and leaves keyboard
focus where it was. The host scrolls one itself with `scroll(byLines:)` or
`scroll(toFraction:)` on the control from `list(named:)` or `textArea(named:)`.

A `<Slider>` chooses a value only. It runs along its longer side, so a tall one runs
bottom to top, and it snaps to its `step` when it has one. It reports `.changed` as
it moves, and `.committed` once when a drag ends, even unchanged, or after a key
moves it, so a game that wants only the final value, such as to recompute a budget,
listens for that.

A press on a slider gives it the keyboard, with its thumb outlined: the arrows move
it a step, or a tenth of its range without one, and Home and End move it to its
ends. A press elsewhere, or `clearFocus()`, takes the keyboard away. Hudini can't
keep the game from seeing those keys too, so a game that uses them, such as to pan
its map, checks `focusedControl` first, as [Keyboard](#keyboard) says:

```swift
if windows.frontWindow?.view?.focusedControl == nil {
    panCamera(with: arrowKeys)
}
```

### Checkboxes

A `<Checkbox>` checks and unchecks itself, on a click anywhere in it or on Space once
it's been clicked, and reports `.toggled` with whether it's now checked. Set one with
`setSelected(_:named:)`, such as when a settings window opens, and read it with
`isSelected(named:)`. Setting it reports nothing, so a host that refuses a change puts
it back the same way:

```swift
case let .toggled(control: "fullscreen", isOn: isOn):
    if !setFullscreen(isOn) {
        view.setSelected(!isOn, named: "fullscreen")
    }
```

Hudini draws a plain box and check from the theme, or the document's `image` and
`checkedImage`, which can be images an [appearance](#appearances) shares, so every
window's checkboxes match. As with a slider, the game sees Space too, so one that uses
it checks that `focusedControl` is `nil` first.

### Popups

The game fills a `<Popup>` and says what's picked, by name. The format's rules are in
[UIScript Extended](uiscript/UIX.md#popups). A pick reports
`.selected(control:index:item:)`, with the row's name as `item`.

```swift
view.setRows([
    PopupRow(name: "low", title: "Low", detail: "Crime -5", figure: "-$2"),
    PopupRow(name: "high", title: "High", detail: "Needs 5,000 people", isDisabled: true),
], named: "level")
view.setPicked("low", named: "level")
```

- Setting the same rows every frame costs nothing. What's picked is kept by name, even
  while no row has it, so the pick can be set before the rows.
- `rows(named:)`, `picked(named:)`, and `text(named:)`, the picked row's title, read them
  back. `openPopup` names the popup whose list is open, and `closePopup()` closes it.
- An open list stays in `popupArea`, or on the screen while that's `nil`.
- In a `WindowManager`, the list is drawn over every window, stays in the `workArea`, and
  takes all input while it's open. `contains(_:)` then counts every point as the
  windows', so a click that closes the list never builds on the map.
- `tookInput` says the last update's input was the list's. Check it before closing a window
  on Escape: `if IsKeyPressed(.escape), !windows.tookInput`.
- With a global `MenuBar`, update the windows and leave the bar out while
  `hasOpenPopup` is set.
- Outside a `WindowManager`, call `drawPopup(at:)` after drawing every view, or a frame's
  `drawPopup(in:)`, and update only the view whose `openPopup` is set.
- `focusedPopup` is the popup the arrows and Space open, as `focusedCheckbox` is for
  Space. A game that uses those keys leaves them alone while it's set.
- One list is open at a time, whichever view it's in, and nothing under it lights up.
- The button shows a pick at once. A game that may refuse it, or has to ask a server,
  calls `setPicked` with what really holds.
- A row's `figureStyle` can name any style in the document or its appearance. Only the
  style's text color is used.
- A snapshot lists a popup's rows, and where those in view are while it's open.

The CityLimits demo's Ordinances tab,
[`city/citypanel.uix`](../Demo/Sources/hudini-demo/Resources/city/citypanel.uix), has
three.

### Forms

A `<Form>` sends its controls together. Enter in one of its text fields, its `submit`
button, or a double-click in one of its selectable lists all report one event, with
the text of its fields and areas by name:

```swift
case let .submittedForm(form: "joinForm", texts: texts):
    join(address: texts["address"] ?? "", invite: texts["invite"] ?? "")
```

- The event replaces the field's or list's `.submitted` and the button's `.pressed`.
  Every other button in the form still reports `.pressed`.
- Fields keep their text, so a player can correct a form the game turns down. With
  `clears="true"`, as for a chat, the form empties them itself, after taking the text
  the event carries, and the field the player was typing in keeps the keyboard when
  the button submits, ready for the next message. Take it away with `clearFocus()`.
- An empty form still submits. Check for what the game needs, or disable the `submit`
  button until it's there, which holds back Enter and double-clicks too.
- Read a form's other controls by name, such as a list's `selectedIndex` or a
  checkbox with `isSelected(named:)`.
- A secure field's text is the real text, so keep `texts` out of a log.

Once the player uses the keyboard, those buttons show their key beside their words, if
there's room, until the next mouse press. Give a button about 60 pixels past its words
for "Enter". One the host draws itself, or with an image, shows none.

A form's `default` and `cancel` name the buttons Enter and Escape press, which report as a
click on them does, so a window's handler needs nothing new. The rules are in
[UIScript Extended](uiscript/UIX.md#enter-and-escape). In Swift:

- A game that acts on Enter or Escape itself checks `tookInput` after updating, on
  `WindowManager` or `UIView`, so one key doesn't do two things:
  `if IsKeyPressed(.escape), !windows.tookInput`. It doesn't cover typing: see
  [Keyboard](#keyboard).
- A window that comes to the front between updates leaves that frame's keys alone, so the
  Enter that opened it doesn't answer it too.
- Call `SetExitKey(.null)` after `InitWindow`, or raylib quits the game on Escape.
- Without a `WindowManager`, every view that's updated takes the keys. Update only the one
  the player is answering.

The CityLimits demo's confirm window,
[`city/confirm.uix`](../Demo/Sources/hudini-demo/Resources/city/confirm.uix), answers No
to both.

### Keyboard

Tab and Shift+Tab move the keyboard between a document's controls with no code of the
game's. The rules are in [UIScript Extended](uiscript/UIX.md#keyboard). In Swift:

- `focusedControl` names the control with the keyboard, whichever kind it is. A game that
  uses keys itself reads it before updating, and leaves its own keys alone while it's set:

  ```swift
  let isWindowTyping = windows.frontWindow?.view?.focusedControl != nil
  windows.update()
  if !isWindowTyping, !windows.tookInput, IsKeyPressed(.space) {
      togglePause()
  }
  ```

- `tookInput` is set when a key moved between controls, worked one, or pressed a button. It
  isn't set by typing, which is why the game checks both.
- `WindowManager` gives Tab to a modal window always, and to any other front window once a
  control in it has the keyboard. When a window closes, the one behind it gets back the
  place Tab had reached.
- On its own, a view takes Tab once one of its controls has the keyboard. Give it to one
  with `focus(named:)` when the view is first shown, as the demo's menu does with its first
  row.
- `clearFocus()` takes the keyboard away from every control.
- The ring is in the theme's accent, just outside the control, buttons the game draws
  itself included. Leave 3 pixels around a control so nothing important is under it.
- An arrow key in a selectable list reports `.selected` for each item it passes. A game that
  opens something from a list opens it on `.submitted`, which Enter and a double-click
  report, so the arrows can go past the first item. To open on one click too, check
  `IsMouseButtonPressed(.left)` in the handler, as the CityLimits demo's petitions do.
- Toolbar items, tabs, sidebar rows, and menus can't be reached yet.

### Stacks

`<VStack>` and `<HStack>` place what they hold in a column or row, so a window whose
words have no known length lays itself out. The format's rules are in
[UIScript Extended](uiscript/UIX.md#stacks). In Swift:

- `setText(_:named:)`, `setHidden(_:named:)`, and a new theme or window size move what
  they need to, from the next draw or press. The view works the layout out again only
  when one of them really changed something, so setting the same text every frame costs
  nothing.
- Size the window to its words with `fittingHeight(margin:)`, and keep it on the screen
  with a limit of your own:

  ```swift
  view.setText(plea, named: "words")
  view.setWindowSize(Vector2(x: view.windowSize.x, y: min(view.fittingHeight(margin: 12), 500)))
  ```

- `bounds(named:at:)` and `setHidden(_:named:)` take a stack's name too. A snapshot
  lists what's in a stack, but not the stack.
- `setBounds(_:named:)` on something in a stack takes it out: it goes where you put it,
  and the rest close up. On a stack, it sets the position and width.

The CityLimits demo's petition,
[`city/petition.uix`](../Demo/Sources/hudini-demo/Resources/city/petition.uix), is built
this way.

### Scrolling pages

A `<Scroll>` holds a page longer than its room. The format's rules are in
[UIScript Extended](uiscript/UIX.md#scrolling-pages). The wheel, the bar, and the keyboard scroll it
with no code of the game's. In Swift:

- `scrollToTop(named:)` sends a page back to its top, such as when its window opens again.
  Otherwise it keeps its place, even as its contents change or its tab goes away.
- `scrollIntoView(_:)` scrolls the page a control is on just far enough to show it.
- `bounds(named:at:)` gives a page's room, or where something on it is now, which may be
  outside the room. `setBounds(_:named:)` places something on a page by the page's own
  corner, as the document does.
- `containsPoint(_:origin:)` counts what's on a page only where the page shows it, and all
  of a page that has a bar, so the wheel there isn't also the game's.
- A snapshot's `visibleBounds` is the part of a control in view, which has no size for one
  that's scrolled away. A tool that clicks a control brings it back with
  `scrollIntoView(_:)` first.
- `fittingHeight(margin:)` counts a page as its room, not its length.
- A region or `drawButton` face on a page is cut off at the page's room, and isn't asked for
  while it's wholly out of view. If your drawing calls raylib's `BeginScissorMode`, that
  replaces the page's clipping until your closure returns, so keep it inside the page yourself.

A page in a window that resizes takes edge offsets on all four sides, and a stack on it
takes `edgeOffsetLeft` and `edgeOffsetRight`, so what's on it makes room for the bar by
itself. When the page reaches the window's right edge, use an `edgeOffsetRight` of 1 on the
`<Scroll>`, or its bar covers the window's outline. The CityLimits demo's settings,
[`city/settings.uix`](../Demo/Sources/hudini-demo/Resources/city/settings.uix), are built
this way.

### Grids

A `<Grid>` lays out the controls inside it in cells of one size, `cellWidth` by
`cellHeight`, `spacing` apart (8 by default). They run from its top-left corner in
as many columns as fit, row after row, in document order:

```xml
<Grid name="tools" x="8" y="26" width="88" height="98" cellWidth="42" cellHeight="30" spacing="4">
  <Button name="road" text="Road"/>
  <Button name="park" text="Park"/>
</Grid>
```

- A grid holds any control except another grid. A `<Visual>` or another grid in
  one is refused (`invalidChild`).
- A control in a grid fills its cell, so it takes no `x`, `y`, `width`, `height`,
  or edge offsets (`placedGridControl`). It names no `tab` or `pane` either: a grid
  in a tab or pane takes its controls with it.
- A grid doesn't scroll. A document whose grid holds more controls than its cells
  fit is refused (`gridOverflow`). A grid that shrinks at runtime, by edge offsets
  or `setBounds(_:named:)`, hides the controls whose cells no longer fit.
- A grid draws nothing and chooses nothing. Its controls draw, take input, and
  report events as they would anywhere else, and show only while the grid does.
  Hiding the grid hides them, though `isHidden(named:)` reports only what the host
  hid itself.
- To choose one of a grid's buttons, as a palette does, select it with
  `setSelected(_:named:)` when it's pressed. To give a button a face that comes
  from game data, draw it with `drawButton`.

The CityLimits demo's tool palette,
[`city/tools.uix`](../Demo/Sources/hudini-demo/Resources/city/tools.uix), is a grid
of buttons, and the demo draws the zones' buttons as circles in their map colors.

### Styles

Roles resolve against the `InterfaceTheme` a view draws with: `text`,
`secondaryText`, `accent`, `panel`, `inputBackground`, and `border` are the theme's
properties of those names, `disabledText` is `secondaryText`, `highlightedText` is
`accentText`, `selection` is `selectedItem`, `good` is `good`, and `warning` is `error`. The size roles are the theme's `tooltip`,
`body`, `title`, and `largeTitle` sizes (12, 14, 16, and 22 by default). A theme is
dark when its `isDark` says so, or, unless told, when its `panel` is dark; Hudini's
standard theme is dark. A `UIView` resolves its document's styles again whenever its
theme changes. A game reading colors out of its own document gets what was written
as hex from `Style`'s plain properties, and everything, roles included, from
`Style.resolved(in:)`.

The [ready-made styles](uiscript/UIX.md#ready-made-styles) are
`UIScript.readyMadeStyles`. A document's own styles come first, then its appearance's, then
these, so a game that already has a `heading` keeps it. They're in every document's
`styles`, except those read from `.uis` files.

To change how a control looks while the game runs, give it another style by name. It
can be any the document or its appearance defines, or a ready-made one, whether or not the
document uses it:

```swift
view.setText(balance < 0 ? "-$\(-balance)" : "+$\(balance)", named: "balance")
view.setStyle(balance < 0 ? "warning" : "good", named: "balance")
```

`nil` puts back the document's own. It returns `false`, and changes nothing, when the
view has no such control or style.

A button chosen with `setSelected(_:named:)` fills with the theme's `accent` and draws
its words in `accentText`. A style with a `selectedBackgroundColor` fills with that
instead, and one with only a `selectedTextColor` keeps its background.

The button Enter presses fills with the accent too, unless it has a style or an image. A
button the pointer is on shifts a little toward the color of its words, unless its style
has a `highlightedTextColor`. A filled button that's turned off loses its fill when its
style has no `disabledTextColor` and the theme's quiet text wouldn't read on it.

### Boxes

A `<Box>` is a filled, outlined rectangle behind everything else. The format's rules
are in [UIScript Extended](uiscript/UIX.md#boxes). In Swift:

- The document's boxes are in `UIScript.boxes`, apart from its controls, so they aren't
  in a snapshot.
- `setHidden(_:named:)`, `setBounds(_:named:)`, and `bounds(named:at:)` take a box's
  name. `setBounds` on a box around a stack stops it following the stack.
- A style with no colors draws the box in the theme's `inputBackground` and `border`.

The CityLimits demo's
[`city/opinion.uix`](../Demo/Sources/hudini-demo/Resources/city/opinion.uix) puts one
around what someone says.

### Panels

A panel's `UIScript` has a `panelEdge`, which is `nil` for a window, and its size is
in `window`. Stretch the view with `setWindowSize(_:)`, then
`panelOrigin(onScreen:x:)` gives where to update and draw it against its edge. A
panel's view isn't wrapped in a `WindowFrame`.

With a `style`, in `panelStyle`, the view fills the panel and draws a line along the
side that faces the game. Without one, draw its background yourself first.

### Menus

A document's menus, in `menus`, go in a global menu bar while its window is in front,
as a desktop shows the focused app's menus, or in a menu bar inside the window, as
Windows has them. The host chooses. For a global bar, the view doesn't draw them,
and neither does its `WindowFrame`: a `MenuBar` does, along the top of the screen,
and the host puts its own menus first, such as an app or system menu.
`UIScript.Menu.merging(_:into:at:)` joins the front window's menus, from its view's
`menus`, to the host's, following the spec's rules for roles: a document menu with a
`role`, or titled exactly `File`, `Edit`, `View`, or `Help`, adds its items to the
top of the host's menu with that role. The document's other menus go after the
host's, or, with `at: .before(menuNamed:)` or `.after(menuNamed:)`, beside one of
them, such as between a system menu and a Window menu.

A menu or item takes its title from `title`, or from `string`, which names a
`<String>`, as a control's `text` or `string` does. `UIView.menus` has the strings
resolved through the view's `resolveString`; one it can't resolve shows its table
and index and is listed in `missingStrings`. A document's own hotkeys must be
unique, but menus a host builds or merges aren't checked, and a translated title
may not contain the letter its hotkey names. `UIScript.Menu.withUniqueHotkeys(_:settlingLast:)`
settles both: each menu and item keeps its hotkey if it's free, and otherwise takes
the first free letter or digit of its title.

```swift
let menuBar = MenuBar(menus: appMenus, theme: theme)
windows.workArea = Rectangle(x: 0, y: 24, width: screenWidth, height: screenHeight - 24)

// Each frame, the bar first, since an open menu takes the input from the windows:
let menus = UIScript.Menu.merging(windows.frontWindow?.view?.menus ?? [], into: appMenus)
if menus != menuBar.menus {
    menuBar.menus = menus   // replacing the menus closes an open one
}
if let name = menuBar.update(in: barBounds) {
    if !handleAppMenuItem(name) {
        windows.pressMenuItem(named: name)   // reaches the window's handler as .pressed
    }
}
if !menuBar.tookInput {
    windows.update()
}
// ...draw the windows, then the bar's background, then:
menuBar.draw(in: barBounds)
```

The bar draws the menus' titles in the bounds it's given, and an open menu below
them, but not the bar's background, so the host draws that in its own style.
`titlesEnd(in:)` says where the titles stop, for a clock or status items to their
right. The pointer, Alt and a menu's `hotkey`, the arrow keys, Enter, and Escape
work the menus, and an item's `shortcut` picks it whether a menu is open or not.
`setDisabled(_:named:)` and `setChecked(_:named:)` disable and check menus and items
by name, and `open(menuNamed:)` opens one, as a key of the host's own might. The
bar checks each key it uses with `IsKeyPressed`, so it leaves raylib's queue of
pressed keys to the host, but a key pressed and released within one frame, as
automation such as `xdotool` can do, isn't seen; hold it for a frame or two. Call
`SetExitKey(.null)` after `InitWindow`, so Escape closes a menu rather than the game.

A host can test its menu handling without a window: set the bar's `measure`, such as
to `{ $0.count * 8 }`, and pass `MenuBar.Input` values to `update(_:in:)`.
`dropDownBounds(of:in:)` and `entryBounds(_:of:in:)` say where an open menu and its
rows sit, so a test can press them, and a host can draw around an open menu, such as
a shadow. `dropDownArea` keeps drop-downs inside an area, such as the screen, rather
than the bar's width.

For menus inside windows, set the `WindowManager`'s `showsMenusInWindows`, or a lone
frame's `showsMenuBar`. Each frame then shows its document's menus in its own
`menuBar`, under the title bar, and grows by `WindowFrame.menuBarHeight`, so the view
keeps its size. A picked item reaches the window's handler as `.pressed` with the
item's name, as `pressMenuItem(named:)` delivers it from a global bar, so a window's
code works under either. Shortcuts and Alt with a hotkey reach only the window in
front, and while its menu is open, a press elsewhere closes the menu rather than
bringing another window forward. Disable and check items through the frame's
`menuBar`.

```swift
windows.showsMenusInWindows = true
jotter.menuBar?.setChecked(true, named: "wordWrap")
```

A menu bar's look comes from its theme: `menuHighlight` and `menuHighlightedText` fill
and draw a highlighted item and an open menu's title, falling back to `selectedItem`
and `accent`, and `menuShadow` draws a soft shadow under an open menu or popup. The theme's
`cornerRadius` rounds the drop-down. `setSelected(_:inGroup:)` marks one item of a
group with a dot, such as a speed menu's speeds, and `shortcutLabel` writes shortcuts
in the host's words, such as a translated "Ctrl".

Hudini reads menus without submenus: a `<Menu>` inside another refuses the document
with `unsupportedSubmenu`. A `role` it doesn't know is ignored and listed, as the
spec says, and hotkeys and shortcuts must be unique as the spec says
(`duplicateHotkey`, `duplicateShortcut`).

### Status items

A document whose root holds a `<StatusItem>` in place of a `<Window>` describes a
button for a desktop's menu bar, as the spec says. Its `UIScript` has the item in
`statusItem`, and its `window` is zero-sized. Hudini reads status items that are
buttons: one holding menus, controls, or visuals is refused with
`unsupportedStatusItem`, and a title bar's elements with `notAllowedInStatusItem`.
`width` and `height`, which size a panel, are skipped and listed.

A `MenuBar` shows `statusItems` at its right end, left to right, and leaves out those
that would cover the menus' titles. A press reports the item's name from `update(in:)`,
as a picked menu item does, so give status items names no menu item has; a press
while a menu is open only closes the menu. Each item has a title, an image the bar
draws in its text color, `isSelected`, and `hasBadge`, a dot in the accent. A
title-only item can show text the host changes each frame, such as the time, and
`drawStatusItem` lets the host draw items itself.

```swift
let inbox = try UIScript(contentsOf: inboxURL)
menuBar.statusItems = [MenuBar.StatusItem(inbox.statusItem!), MenuBar.StatusItem(name: "clock", title: "12:00")]
menuBar.statusItems[0].hasBadge = true
```

### Title bars

A `WindowFrame` made with `WindowFrame(view:)` draws the title bar's elements. It
wraps the view: `updateWindow(in:)` handles dragging, the bar, and the view, and
returns one list of events, and `draw(in:)` draws the frame and the view. A toolbar
item or the title field reports as the view's own event, wrapped in `.view`, and the
close and minimize buttons report `.closeRequested` and `.minimizeRequested`, leaving
the host to decide what they mean. Toolbar items report on the press. The minimize
button is off until `showsMinimizeButton` is set. Set the frame's `drawRegion` to
draw into the view's regions, since the frame, not the host, calls
`draw(at:drawRegion:)`. The frame also draws a resizable window's grip and resizes
the view by it, and `isResizing` says while it's being dragged. A `UIView` drawn on
its own ignores the title bar's elements and the grip.

A document's sidebar is the frame's too. The frame draws it down the window's left,
under the bar, makes the window wider by its width, and draws the view beside it,
at `viewBounds(in:)`; `WindowFrame.content(in:)` is still the whole area under the
bar. Resizing keeps the sidebar's width, and the view takes the rest. A view drawn
on its own doesn't draw its sidebar.

### Panels inside panels

A view has no opinion about where it goes, so hosts compose them without a container
type. To swap a control panel between modes, keep one view per mode and update and
draw only the active one, calling `clearFocus()` on the one going away. To put one
interface inside another, hide the parent's controls it replaces and draw the child
at a position inside the parent. To give the same interface its own window, wrap it
in `WindowFrame(view:)` instead, and give several such windows to a `WindowManager`
to stack them. The host decides which view gets the pointer when they overlap, and
`drawTooltip(at:)` shows nothing for a view that was not updated that frame.

## Appearances

A game's windows usually share a look: the same scroll bar art, the same text styles.
An **appearance** is one document holding what they share, which the game loads once
and reads every window with. It's a Hudini feature, not part of the UIScript spec; the
[design note](design/2026-11-25-appearance.md) explains why and how.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Appearance version="1">
  <Image name="scrollUp" path="scroll/up.png" stateCount="4"/>
  <Image name="scrollDown" path="scroll/down.png" stateCount="4"/>
  <Image name="scrollThumb" path="scroll/thumb.png"/>
  <ScrollBar width="15" up="scrollUp" down="scrollDown" thumb="scrollThumb" thumbCap="6"/>
  <Style name="chatText" textColor="#FFF99D" fontSize="body"/>
</Appearance>
```

```swift
let appearance = try Appearance(contentsOf: appearanceURL)
let chat = try UIScript(contentsOf: chatURL, appearance: appearance)
let view = UIView(script: chat, loadImage: textures.load) // Cache: windows share images.
```

- It holds UIScript's own `<Image>`, with `path`, `assetID`, or both, and `<Style>`,
  and at most one `<ScrollBar>`. Its rules are a window's: no text, no `DOCTYPE`,
  elements directly under the root, unknown attributes listed in
  `ignoredAttributes`, and a newer `version` refused.
- A window's `style` and `image` references it doesn't define itself come from the
  appearance, and a window with a list or text area takes its `<ScrollBar>` as
  `UIScript.scrollBar`. Only what a window uses is copied into it, and `UIView`
  loads those images through `loadImage` like its own.
- **A window overrides by name.** Its own `<Image>` or `<Style>` replaces the
  appearance's of that name, whole. To give one window its own scroll bar art,
  define an `<Image>` with the name the `<ScrollBar>` uses.
- A window that leans on shared names doesn't read without the appearance: a
  reader refuses the names it can't find.

`<ScrollBar>` takes these attributes, all optional:

| Attribute | Value |
| --- | --- |
| `width` | The bar's width in pixels, above 0, which defaults to 15. The arrows are as tall as the bar is wide. |
| `up`, `down` | The arrows' images. With four states, they show normal, pressed, hovered, and disabled; an arrow shows disabled at its end. |
| `thumb` | The thumb's image, stretched to the thumb's length. |
| `thumbCap` | Pixels at the thumb image's top and bottom that keep their height while its middle stretches. Defaults to 0, which stretches it whole. |
| `track` | An image stretched behind the thumb, between the arrows. |
| `slider` | One image holding the track and the thumb, as The Sims Online packs them. See [Packed art](#packed-art). Can't be combined with `thumb`, `track`, `thumbCap`, or `width`. |

A part with no image, or whose image couldn't be loaded, is drawn as the classic bar
draws it, from the theme. The demo's Sims windows read with
[`appearance.xml`](../Demo/Sources/hudini-demo/Resources/appearance.xml), which uses
packed art, and Find a Lot overrides its slider.

#### Packed art

The Sims Online draws its scroll bars from wide, flat arrows and one image that holds
both the track and the thumb. `slider` names such an image, and the
[design note](design/2026-11-26-packed-scroll-bar.md) explains the choices:

```xml
<Image name="scrollUp" assetID="0x0000031200000001" stateCount="4"/>
<Image name="scrollDown" assetID="0x0000031100000001" stateCount="4"/>
<Image name="scrollBar" assetID="0x0000031000000001"/>
<ScrollBar up="scrollUp" down="scrollDown" slider="scrollBar"/>
```

- **The image is packed top to bottom:** the track in its top three-quarters, the
  thumb in its bottom quarter, rounded down when the height doesn't divide by four.
- **Every part is drawn at its own size,** centered across a bar as wide as its
  widest part: the slider image or one state of an arrow. With TSO's 21×8 arrows and
  13×96 slider, the bar is 21 pixels wide.
- **The track is cut in thirds:** its top and bottom thirds keep their height, so
  rounded ends keep their shape, and its middle stretches.
- **The thumb keeps its size** and only moves, so it doesn't show how much of the
  content is visible. A track shorter than the thumb shrinks it.
- **The whole bar takes clicks:** beside a track narrower than the arrows, a press
  still pages toward the pointer.
- A slider image that doesn't load draws the classic track and thumb, 15 pixels wide,
  and an arrow without art draws the classic arrow across the bar, 15 pixels tall.

An older Hudini skips `slider` and lists it in `ignoredAttributes`, drawing the
theme's track and thumb with squashed arrows.

### Fonts

An appearance names the font files a game draws with, so they live beside its other
design values instead of in Swift. The
[design note](design/2026-11-25-fonts.md) explains the choices.

```xml
<Appearance version="1">
  <Font name="text" path="fonts/ComicNeue-Regular.ttf" size="32"/>
  <Font name="tiles" path="fonts/B612Mono-Bold.ttf" size="48"/>
  <Fonts default="text"/>
  <Style name="tile" font="tiles" fontSize="title"/>
</Appearance>
```

- `<Font>` takes a `name`, a `path` the game's `loadFont` interprets, and a `size`,
  the whole number of pixels the glyphs are made at when loaded. Text draws at its
  own size, scaled from that one, so load near the largest size you draw. The names
  `interface`, `monospace`, and `title` are taken, since a style's `font` means the theme's
  fonts by them.
- `<Fonts>`, at most one, puts fonts in place of the theme's: `default` for
  `InterfaceTheme.font`, which text uses without a `font` or with
  `font="interface"`, `monospace` for `monospaceFont`, and `title` for `titleFont`,
  which window titles and text with `font="title"` draw in. Any can be left out to keep the theme's. An older
  Hudini skips `title` and lists it, and draws titles in `default`.
- An appearance's `<Style>` can name one of its fonts in `font`. A window's style
  can't, so a window uses a named font through a shared style, such as
  `style="tile"`. A window that defines a style of the same name replaces it whole,
  font and all.
- Only appearances hold `<Font>` and `<Fonts>`. An older Hudini refuses an
  appearance with them, naming the element.

The game loads the fonts, as it loads images:

```swift
let theme = InterfaceTheme.standard.withFonts(from: appearance, loadFont: fonts.load)
let chat = try UIScript(contentsOf: chatURL, appearance: appearance)
let view = UIView(script: chat, theme: theme, loadImage: textures.load, loadFont: fonts.load)
```

- `loadFont` gets a `UIScript.FontResource`, with the `path` and `size`, after
  `InitWindow`, and returns a raylib `Font` or `nil`. Cache what it loads, since
  the theme and every view ask for the same fonts, and unload them before
  `CloseWindow`. Mipmaps and trilinear filtering keep thin strokes from dropping out
  when text is drawn smaller than the font was loaded; see the demo's
  `loadAppearanceFont`.
- `withFonts(from:loadFont:)` returns the theme with the appearance's `<Fonts>` in
  place of its own. The appearance wins; a font it leaves out, or that doesn't load,
  keeps the theme's. Pass the result to everything you draw, `WindowFrame`,
  `ButtonRow`, and `NoticePanel` included, and call it again on a new theme, such as
  when switching to dark mode.
- `UIView` loads the fonts its shared styles name and draws and measures each
  styled control in its font. A font it couldn't load is listed in `missingFonts`,
  and that text draws in the theme's font.

### Themes

An appearance can hold the theme's colors, text sizes, and corners too, so a game's
look lives in one document rather than in Swift. A `<Theme>` with no `mode` sets what
every look shares, and one with `mode="light"` or `mode="dark"` sets that look's own:

```xml
<Appearance version="1">
  <Theme accent="#3584E4" menuHighlight="#3584E4" menuHighlightedText="#FFFFFF"
         bodySize="14" cornerRadius="10"/>
  <Theme mode="light" panel="#FAFAFB" text="#333338" titleBar="#FCFCFD" titleBarBottom="#E3E3E5"/>
  <Theme mode="dark" panel="#222226" text="#FFFFFF" titleBar="#404044" titleBarBottom="#343438"/>
</Appearance>
```

```swift
let theme = InterfaceTheme(font: font).withAppearance(appearance, mode: isDarkMode ? .dark : .light,
                                                      loadFont: fonts.load)
```

- **Every attribute is optional,** and one a theme leaves out keeps the host theme's
  value. The colors are `accent`, `accentText`, `page`, `inputBackground`, `closeButton`,
  `closeMark`, `minimizeButton`, `minimizeMark`, `overlay`, `error`, `good`, `panel`,
  `panelBottom`, `border`, `text`, `secondaryText`, `titleBar`, `titleBarBottom`,
  `titleText`, `backTitleBar`, `backTitleText`, `windowShadow`, `chosenTab`,
  `chosenTabText`, `selectedItem`, `selectedItemText`, `menuHighlight`,
  `menuHighlightedText`, and `menuShadow`, each named after the `InterfaceTheme`
  property it sets.
- **Colors are hex only,** `#RRGGBB` or `#RRGGBBAA`. A theme sets the roles, so it
  can't name one.
- The text sizes are `titleSize`, `labelSize`, `bodySize`, `buttonSize`, `inputSize`,
  `tooltipSize`, `problemSize`, and `largeTitleSize`, whole numbers above 0.
  `cornerRadius` is 0 or more, and `fontSpacing` is any number.
- At most one `<Theme>` per mode, and one without. A second is refused with
  `duplicateTheme`, and a `mode` other than `light` or `dark` as an invalid attribute.
- `withAppearance(_:mode:loadFont:)` applies the theme without a mode, then the
  mode's, then the `<Fonts>`, as `withFonts(from:loadFont:)` would. With a mode, the
  result's `isDark` follows it. With `mode: nil`, only the shared theme applies, and
  the result is dark when the `panel` it sets is.
- Some colors follow others until a theme sets them: the menus' follow `selectedItem`
  and `accent`, `selectedItem` is `panel` tinted with `accent`, `chosenTab` follows
  `accent`, `titleText` follows `text`, `page` follows `inputBackground`, and the back
  titles follow `panel` and `secondaryText`. `accentText` is white or near-black,
  whichever reads better.
- `page` fills boxes. A theme that sets one fills its lists and unstyled buttons with it
  too, which otherwise take `panel`.
- **Hudini's own looks have a few colors that don't follow:** `page`, `titleText`,
  `backTitleText`, and `chosenTab`. They go as soon as a theme sets any of `panel`,
  `panelBottom`, `inputBackground`, `text`, `secondaryText`, `titleBar`, or
  `titleBarBottom`, so they never show beside a game's own colors. Setting only the
  `accent`, sizes, or corners keeps them.
- To change the light look rather than the dark one, start from `.standardLight`. A
  `mode="light"` theme over `.standard` has to set the light colors itself.
- `windowShadow` falls below a window, a little at its sides, and next to none above. Its
  alpha is how dark it gets, so `#000000BF` is a heavy one and `#00000000` draws none.
  Windows behind the front one get a smaller, fainter one in the same color.
- **A theme can set a color but not remove one.** `titleBarBottom`, `panelBottom`,
  `selectedItemText`, and `menuShadow` are optional in `InterfaceTheme`, and a host theme that has them keeps them. Start
  from a theme without them, such as `InterfaceTheme(font:)`, when the appearance
  should decide.
- Only appearances hold `<Theme>`. An older Hudini refuses an appearance with one,
  naming the element.

`.depot` and `.depotLight`, the looks Depot started with, can be written this way:
`anAppearanceCanReplaceDepotsBuiltInThemes` in the tests applies that appearance to
`.standard` and matches both. The demo's PearOS reads its light and dark looks from
[`pearos/appearance.xml`](../Demo/Sources/hudini-demo/Resources/pearos/appearance.xml),
and Opal 3.1 its one look from
[`opal/appearance.xml`](../Demo/Sources/hudini-demo/Resources/opal/appearance.xml).

## Drawing the interface larger

`InterfaceScale` draws everything Hudini draws at 100% to 300%, for people who can't read
small text and for dense screens. Documents and positions keep their own units, so nothing
in them changes. The [design note](design/2026-12-24-interface-scale.md) explains the
choices.

Wrap whatever updates, opens, or draws the interface in `apply(_:)`, and leave the game's
world out of it:

```swift
let scale = InterfaceScale(1.25)

let screen = scale.screenSize
windows.workArea = Rectangle(x: 0, y: 0, width: screen.x, height: screen.y - 48)
scale.apply { windows.update() }
drawMap()
scale.apply {
    windows.draw()
    windows.drawTooltip()
}
```

- **Use the scale's own pointer and screen** for what belongs to the interface: `scale.pointer`
  in place of `GetMousePosition`, such as for `windows.contains(_:)`, and `scale.screenSize`
  in place of `GetScreenWidth` and `GetScreenHeight`. The game's world keeps raylib's.
- **Offer only the sizes that fit.** A larger interface has less room: an 800×600 screen at 150%
  has 533×400. `fits(_:)` says whether the screen has room for the least your interface can do
  with. Ask again when the screen changes size, and use the largest that still fits.
- **Load the fonts again** to keep text sharp. Pass `resource.scaled(by: scale)` to whatever
  loads them. When the scale changes, set the new `theme` on every window and view, call
  `reloadFonts(_:)` on each view, and only then unload the old fonts. A window you sized to its
  words with `fittingHeight(margin:)` needs sizing again, since a line can wrap elsewhere.
- **Clip in the screen's pixels.** raylib's `BeginScissorMode` knows nothing of the scale, so
  give it `scale.pixels(under:)`. A camera or a render texture in a region ends the scale until
  your closure returns: draw what's left in another `apply(_:)`.
- **Windows keep their place** when the scale changes. One against an edge stays against it.
- **Snapshots are in the screen's pixels** when they're taken inside `apply(_:)`, so a tool can
  click where they say.

The CityLimits demo's Settings window has a Text size to pick, and `followTextSize` in
[`CityDemo.swift`](../Demo/Sources/hudini-demo/CityDemo.swift) puts it to use.

## Errors

`UIScript(data:)` and `UIScript(contentsOf:)` throw `UIScriptError`, whose
`localizedDescription` explains the problem and includes the line number when it
relates to one element. Loading either returns a complete, valid document or throws.
There is no partial result. `Appearance` throws the same errors. Messages either
kind of document can cause don't name the kind, so say which file failed when you
show one, as the demo does.

## Platform requirements

On Linux, `XMLParser` comes from `FoundationXML`, which links the system's
`libxml2.so.2` at runtime. Games shipping on Linux need that library installed or
bundled.

## Reading CST text

The Sims Online keeps its interface text in `.cst` tables, which `.uis` files refer
to by table and index. Hudini leaves text to the host, so read them with
[SwiftCST](https://github.com/tonytins/swift-cst), which reads every version of the
game, and pass its lookup to the view:

```swift
import SwiftCST

let text = UIText(gameData: installURL.appendingPathComponent("gamedata"))
let view = UIView(script: script, resolveString: { resource in
    // The table ID is the number at the end, so `UIText:174` and `174` mean the same table.
    guard let id = resource.table.split(separator: ":").last.flatMap({ Int($0) }) else {
        return nil
    }
    return try? text.textIfPresent(for: id, key: resource.index)
})
```

`textIfPresent` returns `nil` for missing text, which the view lists in
`missingStrings`. Use `try` instead of `try?` to report a table that can't be read.
`UIText(gameData:language:)` finds either install layout, and `UIText(directory:)`
reads a game's own folder of files named `_<id>_<name>.cst`. See the
[CST specification](https://github.com/tonytins/swift-cst/blob/main/doc/CST.md) for the format and how sure each rule is.

Hudini's `CSTCatalog` did this before, and was removed on 2026-11-25. A game that
still uses it creates a `UIText` the same way, and calls `textIfPresent` where it
called `text`; it finds the same text. Hudini doesn't depend on SwiftCST: add it to
the game's own package.

## Not yet supported

A sidebar shows the rows that fit and has no scroll bar, so a pane whose row
doesn't fit can only be selected by the host. A long title ends in an ellipsis.

The caret of a text field or text area stays at the end of its text. Clicking to
place it, moving it with the arrow keys, and selection aren't supported yet, so
copying and cutting take the whole text. Typing in a text area reports no event.

Hudini doesn't draw slider images, which `.uis` sliders name and the view replaces
with a plain track and thumb.

Menus have no submenus yet, though the spec has them. A status item is a button,
as the spec says; a host can open its own panel from its press, as the demo's
PearOS opens a window for Inbox's message.

## Change log

The spec's change log is in [UIScript Extended](uiscript/UIX.md#change-log),
including the changes made while VentureOS kept it. Changes to Hudini's reader:

- **2026-12-24, breaking to look at:** window shadows fall below the window instead of
  spreading evenly around it, and windows behind the front one have a fainter one.
  `menuShadow` is soft and falls below too, where it was a hard-edged copy of the menu down
  and to the right.
- **2026-12-24, breaking to look at:** a theme's default look is new: slate, with an amber
  accent, 8-pixel corners, and the font Hudini carries in place of raylib's. Labels,
  `ButtonRow` and panel buttons, and fields are 14 pixels, where they were 16, 20, and 20,
  so fields are 26 pixels high without a size, not 32, and problems are 12, not 10.
  `InterfaceTheme.standardLight` is new. A game that sets its colors, font, and sizes keeps
  them. For the old font, pass `GetFontDefault()`.
- **2026-12-24, breaking to look at:** in every look, the button Enter presses and a ticked
  checkbox fill with the accent, checkbox corners are 4 pixels at most, and buttons
  answer the pointer. A theme with no `selectedItem` tints its panel with its accent.
- **2026-12-24:** the ready-made styles, `font="title"`, and `InterfaceTheme.page` with `page`
  on `<Theme>`. An appearance can't name a font `title` now. A game that switches over
  every `Typeface` or `ColorName` adds the new cases.
- **2026-12-24, breaking to look at:** every look changes how it draws. Windows behind the
  front one have faded titles, and the front one a shadow. Chosen tabs, sidebar rows,
  toolbar items, and buttons fill with the accent. Sliders are thin and filled up to the
  thumb, and scroll bars are slim, with no arrows, unless the appearance has a
  `<ScrollBar>`. Buttons show their keys once the keyboard is used. The `highlightedText`
  role is `accentText`, where it was `text`. A theme can set each color:
  see [Themes](#themes).
- **2026-12-24:** `UIView.setStyle(_:named:)`, `selectedBackgroundColor` on a `<Style>`, and
  `WindowFrame.isInFront`, which a `WindowManager` sets and a game that keeps its own windows
  sets itself. A document takes all its appearance's styles, and their fonts, rather
  than those it uses, so `loadFont` may be asked for more. `IconToolbar` gives `drawIcon`
  the selected icon's color, `chosenTabText`, which isn't always the accent now.
- **2026-12-24:** `good` and `warning` color roles, `InterfaceTheme.good`, `titleFont` with
  `title` on an appearance's `<Fonts>`, and `BuiltInFont`, a font Hudini carries. A game that
  switches over every `ColorRole` or `ColorName` adds the new cases. Nothing else changes.
- **2026-12-24:** `InterfaceScale` draws the whole interface larger, with
  `UIScript.FontResource.scaled(by:)` and `UIView.reloadFonts(_:)` to load its fonts to match.
  A game that doesn't use it sees no change.
- **2026-12-24:** `<Box>`, read into `UIScript.boxes`, and `style` on `<Panel>`, read into
  `panelStyle`. `UIView` draws both.
- **2026-12-24:** `<Scroll>`, read into `UIScript.scrolls`, with `UIView.scrollToTop(named:)`
  and `scrollIntoView(_:)`. `ControlSnapshot` gains `visibleBounds`. Tab now stops at logs
  and read-only text areas with more to show, and `focusedControl` can name one, or a
  scrolling page. Page Up and Page Down set `tookInput` when they scroll. `UIScriptError` gains
  `nestedScroll`, `bottomOffsetInScroll`, and `boxAcrossScroll`.
- **2026-12-24:** Tab and Shift+Tab move between controls, and `UIView.focusedControl` names the
  one with the keyboard. `tookInput` covers these keys, and a slider's and checkbox's too. A
  game that uses Tab leaves it alone while `tookInput` is set. A slider that's hidden now
  gives up the keyboard, as other controls did.
- **2026-12-24, breaking:** a selectable list keeps the keyboard once it's clicked, and the
  arrows, Home, End, and Enter are its until a press elsewhere. A game that uses those
  keys leaves them alone while `focusedControl` is set, and one that acts on `.selected`
  now hears it from the arrows too.
- **2026-12-24:** `default` and `cancel` on `<Form>`, read into `Form.defaultButton` and
  `Form.cancelButton`. `tookInput` covers them. `UIScriptError` gains
  `invalidFormButton` and `formKeyInPanel`.
- **2026-12-24, breaking:** `<Popup>`, with `PopupRow` and `UIView.setRows(_:named:)`.
  `WindowManager` and `UIView` gain `tookInput`. `UIScript.ControlType` and `ControlSnapshot.Kind`
  each gain a case, so a `switch` that lists them all needs it.
- **2026-12-22:** `ControlSnapshot.visibleRows` says which of a list's rows are in view,
  and where, so a tool can click one.
- **2026-12-22, breaking:** `<VStack>` and `<HStack>`, read into `UIScript.stacks`, and
  `UIView.fittingHeight(margin:)`. `Container` answers `layout(_:width:height:)` for
  everything it holds at once, in place of `placement(ofContentAt:in:)`. `UIScriptError` gains `placedStackContent`, `missingStackWidth`, and `stacksTooDeep`.
- **2026-12-22:** `WindowManager.open(_:over:handler:)` opens a sheet over another
  window. `WindowSnapshot` gains `parentIndex`, and `minimizedWindows` leaves sheets out.
- **2026-12-22, breaking:** `UIView.setImage(_:named:)` shows a picture the host
  supplies in a button or visual. `UIScript.Visual.image` is now optional, for a visual
  with no image of its own.
- **2026-12-22:** `overflow`, which wraps or shortens a control's text, and
  `InterfaceTheme.fitted(_:size:in:)` for text a host draws itself. `UIScriptError`
  gains `invalidOverflow(owner:value:)`.
- **2026-12-22, breaking:** `<Form>`, read into `UIScript.forms`, and
  `Event.submittedForm(form:texts:)`, which a `switch` over every `UIView.Event`
  needs a case for. Controls in no form report as they did.
- **2026-12-22:** A checkbox's `checkedImage` can come from an appearance, as its
  `image` could.
- **2026-12-22, breaking:** `<Checkbox>`, with `Event.toggled(control:isOn:)` and
  `UIView.focusedCheckbox`. `UIScript.ControlType`, `ControlSnapshot.Kind`, and
  `UIView.Event` each gain a case, so a `switch` that lists them all needs it.
- **2026-12-22, breaking:** A window drags by its selected tab's toolbar item, which no
  longer reports `.pressed`. Items without a `tab` report every press, as before.
- **2026-12-22:** Text fields, text areas, and edited titles paste, copy, and cut. A
  secure field only pastes. A long word with no spaces wraps without stalling.
- **2026-12-10, breaking:** Errors follow the spec Hudini keeps. `<Shelf>` and
  `<Item>` are refused with a message saying they were removed from UIScript, and
  `UIScript.retiredElements` lists them, replacing `elementsOutsideSubset`. The
  messages for a sidebar without panes, a status item holding anything, and a
  submenu say what the spec allows, rather than calling it outside Hudini's subset.
- **2026-12-10:** The spec is back in Hudini, as
  [UIScript Extended](uiscript/UIX.md), trimmed to what Hudini reads, with submenus
  kept for later. This page is now the guide for Swift hosts.
- **2026-12-10:** `Container`, which grids, tabs, and panes conform to: its `contents`,
  and `placement(ofContentAt:in:)`, which puts each one at its own frame, at a place in
  the container, or nowhere (`ContentPlacement`). `UIScript.containers` lists a
  document's by name, and `UIView` places and shows contents through them. Hiding a
  tab or pane by name now hides what it holds, as hiding a grid does.
- **2026-12-10, breaking:** A `<Grid>` holds controls in cells, in place of
  `<Item>`s, and is layout only. It takes `cellWidth` and `cellHeight` (was
  `itemWidth` and `itemHeight`); `titles` is gone. `<Item>` is no longer read.
  A grid doesn't scroll, and one whose controls don't fit is refused
  (`gridOverflow`). A control in a grid takes no position or size
  (`placedGridControl`). `ItemGrid`, `UIView.grid(named:)`,
  `gridPicture(named:)`, and `Event.submittedItem` are removed, along with the
  errors `itemOutsideGrid` and `emptyGridItem`. `Event.selected` keeps `item`,
  which sidebar panes report. `UIView.drawButton` lets a host draw a button's face
  itself, which is how a color swatch is drawn now.
- **2026-12-04:** Themes in appearances. An appearance reads `<Theme>`, with an
  optional `mode` of `light` or `dark`, into `Appearance.themes`: hex colors, text
  sizes, `cornerRadius`, and `fontSpacing`. `InterfaceTheme.withAppearance(_:mode:loadFont:)`
  applies them with the appearance's fonts. A second theme for the same mode is
  refused with `duplicateTheme`.
- **2026-12-04:** Status items that are buttons: a `<StatusItem>` root reads into
  `UIScript.statusItem`, and `MenuBar.statusItems` shows them at the bar's right end.
  One holding anything is refused (`unsupportedStatusItem`), where every status item
  was refused as outside the subset. Menus take the theme's `menuHighlight`,
  `menuHighlightedText`, and `menuShadow`, select one item of a group with
  `setSelected(_:inGroup:)`, and write shortcuts with `shortcutLabel`.
- **2026-12-04:** Menus inside windows. `WindowFrame.showsMenuBar` and
  `WindowManager.showsMenusInWindows` show a document's menus in a bar under the
  title bar, in the frame's `menuBar`, reporting a picked item as the view's
  `.pressed`. A menu title underlines a letter in the hotkey's own case first.

- **2026-12-04:** `string` on `<Menu>` and `<MenuItem>`, in place of `title`, names a
  `<String>` for the title, which `UIView.menus` resolves. `UIScript.Menu.merging(_:into:at:)`
  places a document's own menus before or after a host menu, and
  `UIScript.Menu.withUniqueHotkeys(_:settlingLast:)` settles hotkeys for menus a host
  builds. `MenuBar`'s input, `measure`, and drop-down bounds are public, and
  `dropDownArea` lets a drop-down reach past a bar narrower than it.

- **2026-12-04:** Menus. `UIScript` reads `<Menu>`, `<MenuItem>`, and
  `<MenuSeparator>`, nested or flat, into `menus`, without submenus, which are
  refused with `unsupportedSubmenu`. `UIView.menus` gives them to a host, `MenuBar`
  draws a global menu bar and handles its pointer and keyboard, and
  `UIScript.Menu.merging(_:into:)` joins a document's menus to the host's by role.
  `WindowManager.pressMenuItem(named:)` passes a picked item to the front window as
  a press. `<StatusItem>` now refuses a document as outside the subset, rather than
  as an unknown element.
- **2026-12-04:** `ItemGrid.cell(of:in:)` is public, and `scroll(toShow:in:)` is new,
  so an editor such as Depot can find and show a grid's items.
- **2026-11-26:** An appearance's `<ScrollBar>` takes `slider`, one image packing the
  track and the thumb as The Sims Online does, and then draws every part at its own
  size (`Appearance.ScrollBar.slider`). It refuses `thumb`, `track`, `thumbCap`, and
  `width` beside it.
- **2026-11-26:** `UIScript` reads `<Grid>` and `<Item>`, as the spec has had them
  since 2026-11-24, into a grid control's `grid`: its cell size, spacing, titles,
  and items. An item outside a grid is refused with `itemOutsideGrid`, and one with
  nothing to show with `emptyGridItem`. A grid in a tab or pane holds its items too,
  so elements now nest three deep there. A grid's item images and scroll bar come
  from an appearance as a list's do. `UIView` draws grids as `ItemGrid`s, from
  `grid(named:)`, and `gridPicture(named:)` gives a document image to a host's own
  items.
- **2026-11-26, breaking:** `UIView.Event.selected` gains `item`, a grid item's or
  pane's name, or `nil` for a list's item, and a grid's double-click reports the new
  `.submittedItem`. A host that matches `.selected(control:index:)` adds `item: _`,
  and one that switches over every event adds a case for `.submittedItem`.

- **2026-11-25:** Tabs and a sidebar of panes. `UIScript` reads `<Tab>`, `tab` on
  `<ToolbarItem>`, `<Sidebar>`, and `<Pane>` in both its forms, into `tabs` and
  `sidebar`. Pressing a tab's toolbar item switches tabs, and `selectedTab` says
  which is showing. A `WindowFrame` draws a sidebar of panes beside the view, at
  `viewBounds(in:)`, and its rows switch panes, reporting `.selected`; `selectedPane`
  says which is showing. Other sidebars are refused
  with `unsupportedSidebar`. A nested `<Menu>` is now refused as outside the subset,
  rather than as nesting.
- **2026-11-25:** Appearances hold fonts: `<Font>` files, `<Fonts>` in place of
  the theme's, and shared styles naming a font. `UIView` takes `loadFont` and
  reports `missingFonts`, and `InterfaceTheme.withFonts(from:loadFont:)` fills the
  theme. Error messages an appearance can cause too no longer begin "UIScript".
- **2026-11-25:** `CSTCatalog` and `CSTError` are gone, and Hudini no longer depends
  on SwiftCST. Games read `.cst` text with SwiftCST's `UIText` themselves.
- **2026-11-25:** Appearances: `Appearance`, read from `<Appearance>` documents,
  and `UIScript(contentsOf:appearance:)`, so windows share images, styles, and
  scroll bar art. A Hudini feature; the spec is unchanged.
- **2026-11-25:** Hudini follows the spec's changes of 2026-11-24 and 2026-11-25.
  Lists and text areas draw their own scroll bars, and a control with `scrolls` or
  `direction` refuses the document (`UIScriptError.retiredScrolling`), where it used
  to scroll a list by hand. `orientation` is skipped and listed. `<Slider>` takes
  `step` and reports `committed`, takes the keyboard when pressed, and runs bottom
  to top when it's tall. `<TextField>` and `<TextArea>` follow `alignment`. A
  document that scrolled a list with a slider or buttons drops them and widens the
  list into their room.

- **2026-11-20:** The spec moves to VentureOS, and Hudini reads a subset of it.
  `requires` accepts the old module names `menus`, `sidebar`, `shelf`, and `panes`,
  which mean nothing, so documents that name them read as before; the elements they
  named are refused as unknown elements, with a message saying they're outside the
  subset.
