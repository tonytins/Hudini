# Managing Windows

Stack several windows, ask questions over them, and keep them clear of your panels.

@Metadata {
    @PageImage(purpose: card, source: "windows", alt: "A question attached to a budget window, with another window behind.")
}

## Overview

With two windows, a click where they overlap has to reach only one. A ``WindowManager`` keeps their order,
brings a clicked window forward, and gives each frame's input to the window it belongs to.

![A news window behind a budget window, and in front, attached to the budget: Put every tax back to 7%?](windows)

### Open a window with its handler

Each window can carry its own handler, which keeps its logic with it instead of in one long switch:

@Snippet(path: "Windows", slice: "open")

Then in the loop, call ``WindowManager/update()``, ``WindowManager/draw()``, and
``WindowManager/drawTooltip()``. <doc:How-a-Frame-Works> shows where they go.

**Close and minimize are requests.** The manager closes a window only when you call
``WindowManager/close(_:)``, so you can save, ask, or refuse first.

### Ask about one window with a sheet

A sheet attaches to the window it asks about. That window waits, and the game and the other windows go on:

@Snippet(path: "Windows", slice: "sheet")

The two move, minimize, and come forward together. The parent's title bar still drags.

### Stop everything with a modal window

Pass `modal: true` to ``WindowManager/open(_:at:modal:dimsBehind:handler:)`` when nothing else should happen
until it's answered, and `dimsBehind: true` to darken the rest. Pause the game while
``WindowManager/hasModal`` is set. Modal windows stay above the others, the newest on top.

Use it sparingly. A sheet is usually enough, and lets the player look something up before they answer.

### Keep windows clear of your panels

Say what room your bars leave, and say it again each frame or whenever the screen changes size:

@Snippet(path: "Windows", slice: "area")

New windows open in the middle of that room, and a title bar never leaves it, so a window can't get stuck
under a bar. A shell's bar and sidebar are left out for you: see <doc:Taking-the-Whole-Screen>. The rest of a window may hang off the sides and bottom, as long as 40 pixels of its title
bar show. A ``WindowFrame`` without a manager has a ``WindowFrame/workArea`` of its own.

### Minimize them

Set ``WindowFrame/showsMinimizeButton``, and call ``WindowManager/minimize(_:)`` when it's asked for. A
minimized window stays open, in ``WindowManager/minimizedWindows``. Show those however suits the game,
such as icons along the bottom, and call ``WindowManager/restore(_:)`` when one is clicked. If the game
gives no way back, leave the button off.

### Keep one per thing

Make each window once and open it again when it's wanted. Its text, its scroll position, and where the
player left it all stay. ``WindowManager/isOpen(_:)`` says whether it's already there, and
``WindowManager/bringToFront(_:)`` shows it. ``WindowManager/center(_:)`` moves it back to the middle.

If you keep your own windows without a manager, set each one's ``WindowFrame/isInFront``, so the ones
behind fade.
