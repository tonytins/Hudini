# How a Frame Works

Read input, update, then draw, in an order that keeps a click on a window out of the world behind it.

## Overview

raylib gives a game one loop, and Hudini lives inside it. Nothing in Hudini runs on its own: a window
that isn't updated doesn't react, and one that isn't drawn doesn't show.

![A garden seen from above with five plants, and a small window titled Garden in front of it.](frame-loop)

Here a click plants something, unless it lands on the window:

@Snippet(path: "FrameLoop", slice: "loop")

### Let the interface go first

Update the interface before the world, since only the interface knows whether it took the input. Three
things say so:

- ``WindowManager/contains(_:)`` is whether a point is over a window, or something on a shell. Ask it **before** updating, since
  a click can close the window it lands on.
- ``WindowManager/hasModal`` is whether a window is holding all input until it's answered. It's also
  the moment to pause the game.
- ``WindowManager/tookInput`` is whether a key or an open list was the interface's this frame. See
  <doc:Working-Without-a-Mouse> for the keys your game uses itself.

A panel you draw without a manager has ``UIView/containsPoint(_:origin:)``. It covers the controls and
visuals that show, so a background you draw yourself needs its own check. When views overlap, you
decide which one gets the pointer.

### Change things whenever you like

Handlers run during the update, so anything they change shows the same frame. Between updates, set what
a window shows by name:

- ``UIView/setText(_:named:)`` and ``UIView/setValue(_:named:)`` cost next to nothing when nothing
  changed, so you can call them every frame.
- Setting something never reports an event. Only the player does.

### Draw from the back to the front

Draw the world, then your panels, then the windows, then the tooltips. A tooltip or an open list can
leave its window, so both come last. A ``WindowManager`` draws open lists itself. On your own, call
``UIView/drawPopup(at:)`` and ``UIView/drawTooltip(at:)`` after every view.

### Mind the order at the start and the end

- Call `InitWindow` before anything that loads a texture or a font, or measures text.
- Call `SetExitKey(.null)` after it. Otherwise raylib quits the game on Escape, which a window may want
  for its cancel button.
- `SetConfigFlags(.msaa4xHint)` before it smooths rounded corners.
- Your game owns the textures and fonts it loads. Unload them before `CloseWindow`.

### Stay on the main actor

raylib draws and reads input on the thread that opened its window, so its functions are on the main
actor, and so is everything of Hudini's that draws or reads input. The simplest way there is to make
it your target's default, as in <doc:Getting-Started>.

``UIScript``, ``Appearance``, and ``InterfaceTheme`` are plain values that can be read or built on a
background task, such as behind a loading screen.
