# Making Text Larger

Draw the interface at 100% to 300%, and leave the game's world alone.

@Metadata {
    @PageImage(purpose: card, source: "larger-text-200", alt: "A window drawn at twice its size.")
}

## Overview

Some people can't read small text, and some screens make all text small. ``InterfaceScale`` draws
everything of Hudini's larger, without changing a document or a position.

@Row {
    @Column {
        ![A town window at its usual size, over a road and a house.](larger-text)

        100%
    }
    @Column {
        ![The window twice as large. The road and the house are the same.](larger-text-200)

        200%
    }
}

### Wrap the interface

Put whatever updates, opens, or draws the interface in ``InterfaceScale/apply(_:)``, and keep the world out:

@Snippet(path: "LargerText", slice: "frame")

What belongs to the interface uses the scale's own measurements: ``InterfaceScale/pointer`` in place of
`GetMousePosition`, such as for ``WindowManager/contains(_:)``, and ``InterfaceScale/screenSize`` in place
of the screen's. The world keeps raylib's.

### Offer only what fits

A larger interface has less room: an 800×600 screen at 150% has 533×400. Work out the least yours can do
with, and use the largest size that has it:

@Snippet(path: "LargerText", slice: "sizes")

Ask again when the screen changes size. Without this, a player can pick a size whose settings window no
longer fits, with no way to change it back.

### Keep the text sharp

A scaled font blurs, so load fonts again at the new size, with ``UIScript/FontResource/scaled(by:)``. When
the size changes:

1. Set the new theme on every window and view.
2. Call ``UIView/reloadFonts(_:)`` on each view.
3. Only then unload the old fonts.

A window sized to its words with ``UIView/fittingHeight(margin:)`` needs sizing again, since a line can
wrap somewhere else.

### Mind what draws in pixels

- raylib's `BeginScissorMode` knows nothing of the scale. Give it ``InterfaceScale/pixels(under:)``.
- A camera or a render texture inside a region ends the scale until your closure returns. Draw what's left
  in another `apply`.
- Snapshots taken inside `apply` are in the screen's pixels, so a tool can click where they say.

The city demo's Settings window has a text size to pick. `followTextSize` in
[`CityDemo.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/CityDemo.swift) does the work.
