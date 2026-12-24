# Interface scale

**Status:** approved 2026-12-24, and built. **Date:** 2026-12-24.

`InterfaceScale` draws the whole interface larger, for people who can't read small text and for dense screens.

```swift
let scale = InterfaceScale(1.25)

scale.apply { windows.update() }
// The map, at its own size.
scale.apply { windows.draw(); windows.drawTooltip() }
```

## Why

A theme can set larger text, but a document's positions and sizes don't grow with it, so the text runs out of its labels
and buttons. CityLimits has over 800 placed controls, and a second set of them isn't an answer.

## Approaches

- **Multiply every size and position.** Exact pixels, but it touches every control and constant in Hudini, and every
  game's own drawing.
- **Draw to a picture, then stretch it.** Little work, but blurry text defeats the purpose.
- **Enlarge everything as it's drawn** (picked). Documents, positions, and constants keep their own units.

## Decisions

- **Everything grows together:** windows, menus, tool strips, and status bars, but not the game's world. What a game
  draws in a region grows too, with its own padding and text.
- **From 100% to 300%.** A game offers the sizes it likes. 100, 125, 150, and 200% are a good set.
- **It can change at any time**, so people see what they're picking. The game loads its fonts again when it does.
- **One inside another replaces it**, rather than multiplying, so wrapping something twice does no harm.
- **Text is measured in the interface's units.** raylib's text grows evenly with its size, so what fits at 100% fits at
  any scale with the same font.
- **Edges land on whole pixels.** Lines of one thickness come out the same wherever they fall, so at 125% a thin line is
  always 1 pixel, and at 150% always 2. Gaps and sizes can differ by a pixel instead, which shows far less.
- **Windows keep their place when the scale changes.** One in the middle stays there, one against an edge stays against
  it, and one dragged past an edge shows as much as it did. Going back to a size puts them back where they were, unless
  one had no room at the other size.
- **Snapshots are in the screen's pixels**, where a click goes, when they're taken inside `apply`.
- **The pointer is `scale.pointer`**, and `GetMousePosition` still gives the screen's. raylib has a mouse scale that would
  have changed both, but it can't be read back, and raylib sets it itself for high-DPI windows on Windows and X11.
  Changing it would have put clicks in the wrong place there.

## What a game changes

- `scale.pointer` and `scale.screenSize` in place of raylib's, for what belongs to the interface.
- `scale.pixels(under:)` for its own `BeginScissorMode`, and for drawing with a camera in a region.
- A `workArea` in the new scale's units, before the next update.
- `scale.pixels(under:)` for the places in a `ControlSnapshot` it makes itself.
- Fonts, for sharp text. `resource.scaled(by: scale)` in its `loadFont` asks for the larger size. When the scale
  changes, set each `theme` made with the new fonts, call `reloadFonts(_:)` on each view, and then unload the old ones.
- `SetTextureFilter(texture, .bilinear)` on pictures it draws at sizes such as 125%. raylib's own setting repeats some
  pixels and not others.
- Opening and moving windows goes inside `apply` too, so they're placed by the scaled screen.

## What it can't do

Make room. An 800×600 window at 150% has 533×400 to fit the interface in, so a game offers only the sizes that fit,
which `fits(_:)` tells it. The city demo greys out the others and says why. When its window shrinks, it uses the largest
size that still fits, and goes back to the one picked once there's room.

## Phases

- [x] Phase 1: The scale: drawing, pointer, clipping, and screen size
- [x] Phase 2: Sharp lines, fonts, and pictures
- [x] Phase 3: Snapshots, and windows left off the screen when the size changes
- [x] Phase 4: A Text size setting in the city demo, and docs
