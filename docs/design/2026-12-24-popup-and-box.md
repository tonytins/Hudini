# Pop-up lists and boxes

**Status:** approved 2026-12-24. Phases 1 to 3 are built. **Date:** 2026-12-24.

`<Popup>` is a button that shows one choice and opens a list to pick another. `<Box>` is a filled, outlined
rectangle behind everything else. `<Panel>` gains a `style`, and both work in one as they do in a window.

## Why

CityLimits built both by hand. Its list of ordinance levels is 25 stand-in controls and a hidden button that catches
clicks. The list can't leave its window, the tab's scroll bar draws over it, and the keyboard doesn't reach it. Its
pale panels are empty lists, which take the wheel and show up in snapshots as lists with no rows.

## The pop-up

```xml
<Popup name="watchLevel" x="318" y="109" width="156" height="20" style="pick"/>
```

```swift
view.setRows([
    PopupRow(name: "volunteers", title: "Volunteers", detail: "Crime -15", figure: "-$5"),
    PopupRow(name: "patrols", title: "Night patrols", detail: "Needs 5,000 people", figure: "-$9", isDisabled: true),
], named: "watchLevel")
view.setPicked("volunteers", named: "watchLevel")
```

- **The game supplies the rows.** `detail` and `figure` are optional, and a list with neither has plain, shorter rows.
  A row can name a style for its figure, such as red for a cost. A document with a pop-up brings every style in its
  appearance, since a row can name any of them, but only the ones its controls name bring fonts.
- **A pick is reported** as the existing `.selected(control:index:item:)`, with the row's name as `item`. Picking the
  same row again reports nothing.
- **It opens under its button.** Without room there it opens above, and without room above either, as near as fits.
- **It's as wide as its widest row**, never narrower than its button or wider than the work area. Longer text is
  shortened. A list of more than 12 rows scrolls, or of fewer when the work area is short.
- **It draws over everything**, past its window's edge, and stays inside the work area.
- **It takes all input while open.** A click elsewhere only closes it, so it never also presses what's underneath or
  builds on the map. Nothing under it lights up or shows a tooltip.
- **Keys:** the arrows, Page Up, Page Down, Home, End, and a letter move the highlight. Enter or Space picks. Escape or
  Tab closes it, and its button keeps the keyboard, so the arrows or Space open it again.
- **A disabled row** can be highlighted, so its reason can be read, but not picked.
- **It closes by itself** when its button is hidden or disabled, or its window minimizes, closes, or loses the front. If
  the game moves the window, the list moves along. New rows leave it open unless there are none.
- **With nothing picked**, the button shows its `placeholder`.
- **With no rows**, the button is drawn disabled.

A host that draws views outside a `WindowManager` calls `drawPopup(at:)` last, as it does `drawTooltip(at:)`.
`WindowManager` and `UIView` each gain `tookInput`, as `MenuBar` has, so a game knows that Escape closed a list and
doesn't close the window too. Snapshots list an open pop-up's rows and where they are.

## The box

```xml
<Box name="figures" x="12" y="16" width="244" height="214" style="list"/>
<Box name="speech" around="page" padding="10" style="list"/>
```

- **Behind everything.** Boxes are drawn first, whatever the order in the document. Visuals are drawn before controls,
  so a box drawn among the controls would cover a portrait placed on it.
- **Not a control.** Boxes are listed in `UIScript.boxes`, as stacks are in `stacks`, so a game's `switch` over control
  types doesn't change, and a snapshot lists only what a player can see to use.
- **Takes no input.** Clicks and the wheel reach what's on it as if it weren't there.
- **`around` names a stack**, and the box follows its size with `padding` to spare. CityLimits' petitions, opinions, and
  Help work this out in code today. The box hides with its stack, so it's never an empty frame.
- **`setHidden` and `setBounds`** work on it as on any control.

## The panel

```xml
<Panel width="1024" height="48" edge="bottom" style="bar"/>
```

- **`<Panel>` is where an interface sits on the screen, and `<Box>` is the ground behind something inside one.** That's
  why the box isn't called `<Panel>`, as CityLimits suggested: one word would mean two things.
- **`style` fills it**, with a line only on the side that faces the game, and square corners, since the rest is against
  the screen. Without one, the host draws the background, as before.
- **It inherits the rest.** Boxes and pop-ups work in a panel because its controls work as a window's do. A pop-up in a
  bottom bar opens upward, by the same rule as anywhere else.

## Compatibility

An older reader refuses both elements by name, as the format says it should. So Depot can't open a document that uses
either until it learns them, and neither can its copy of Hudini's renderer until it's updated. `<Popup>` is a new
control type, so a game whose `switch` lists every type has to add it. `<Box>` isn't one. An older reader ignores a
panel's `style`, and draws no background unless the host does. Documents without them read as before.

## Building it

- [x] Phase 1: `<Box>`, a panel's `style`, their place in the spec, and the demo's city windows and status bar drawn
  with them
- [x] Phase 2: `<Popup>` read, laid out, and tested without a window
- [x] Phase 3: Drawing, mouse, and keyboard, through `WindowManager`
- [ ] Phase 4: Ordinance levels in the CityLimits demo, checked on Linux, and a note to CityLimits on switching over

## Left out

- **Rows written in the document.** Every list asked for so far comes from the game.
- **Typing to filter, several picks, and lists inside lists.** Nothing has asked for them.
- **Panels on the sides or in corners.** The demo's tool palette would be one, but how windows keep clear of a corner is
  its own question, and no game has asked.
- **A box that holds controls.** It would be a second way to lay things out.
