# Testing With Snapshots

Ask a window what it shows, so a test or a tool never has to read pixels.

## Overview

A snapshot lists every control: its name, kind, text, place, and state.

@Snippet(path: "Snapshots", slice: "describe")

```
Lemonade, in front
  closeButton closeButton:  at 46, 45
  title title: Lemonade at 76, 43
  text total: $0 at 52, 82
  button sell: Sell at 52, 114 (disabled)
```

``WindowManager/snapshot()`` covers every window, ``WindowFrame/snapshot(in:)`` one, and
``UIView/snapshot(at:)`` a view on its own.

### Use one from a script

A tool, or an AI agent, can play the game this way: read the snapshot, find the button by name, and
click the middle of its ``ControlSnapshot/visibleBounds``.

- `visibleBounds` is the part in sight. It has no size for something scrolled away, so call
  ``UIView/scrollIntoView(_:)`` first.
- A list or an open pop-up has its rows, up to ``ControlSnapshot/maximumRows``, and where the ones in sight
  are.
- Boxes and stacks aren't listed, only what's in them.
- Hold a key or a click for a frame or two. raylib looks once each frame, so one pressed and released between
  two looks is never seen.

### Test without a window

Reading a document needs no graphics, so a plain unit test can check that every one of your game's documents
is valid, and that the controls your code asks for are there:

```swift
@Test func theBudgetHasItsButtons() throws {
    let script = try UIScript(contentsOf: budgetURL)
    #expect(script.ignoredAttributes.isEmpty)
    #expect(script.control(named: "done") != nil)
}
```

That catches a renamed button, which otherwise shows up as one that does nothing. Anything that measures
or draws text needs `InitWindow` first. The flag `.windowHidden` keeps the window off the screen.

A passing test doesn't show that a window looks right. Open it too.
