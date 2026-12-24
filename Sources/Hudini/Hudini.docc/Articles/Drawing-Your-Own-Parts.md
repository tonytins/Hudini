# Drawing Your Own Parts

Put a preview, a map, or a button's face of your own inside a window.

@Metadata {
    @PageImage(purpose: card, source: "drawing-parts", alt: "A house beside four squares of paint.")
}

## Overview

A document can leave a place for the game to draw in, and the game can draw any button itself.

![A window titled House Painter, with a green house on the left and four squares of paint on the right. The green one is outlined.](drawing-parts)

@Snippet(path: "DrawingParts", slice: "document")

The `<Region>` is an empty place with a name. The buttons have no words, so the game gives them faces:

@Snippet(path: "DrawingParts", slice: "setup")

### Fill a region

In a window, set ``WindowFrame/drawRegion``. For a view you draw yourself, pass the closure to
``UIView/draw(at:drawRegion:)``. Either gives you the region's name and where it is now.

A region takes no input. To make one clickable, compare the pointer with ``UIView/bounds(named:at:)``
yourself, or put a button there and draw its face.

### Draw a button's face

``UIView/drawButton`` gets the button's name, place, and state. Return `true` for the ones you drew. The
button still works, reports, and takes the keyboard, ring and all. A chosen one arrives as `pressed`.

Draw nothing that depends on color alone: the thicker outline here is what says which paint is chosen.

### Draw as the controls do

The theme's own methods match its corners and fonts, so your parts look like they belong:

- ``InterfaceTheme/fillRectangle(_:_:)``, ``InterfaceTheme/outlineRectangle(_:_:thickness:)``, and
  ``InterfaceTheme/fillTitleBar(_:isInFront:)``
- ``InterfaceTheme/drawText(_:x:y:size:color:)`` and ``InterfaceTheme/textWidth(of:size:)``
- ``InterfaceTheme/wrappedLines(for:size:maximumWidth:)`` and ``InterfaceTheme/fitted(_:size:in:)``, for
  text that may be too long

### On a page that scrolls

Hudini cuts your drawing off at the page's edge, and doesn't ask for it while it's out of sight. If you call
raylib's `BeginScissorMode`, that replaces Hudini's until your closure returns, so stay inside the page
yourself.
