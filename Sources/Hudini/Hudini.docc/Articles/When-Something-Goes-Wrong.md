# When Something Goes Wrong

Find out why a document won't load, a picture is missing, or a button does nothing.

## Overview

Hudini would rather tell you than guess. A document loads whole or throws, and what it could read but not
use, it lists.

### Say which file, and which line

@Snippet(path: "Troubleshooting", slice: "read")

A ``UIScriptError`` says what's wrong and, when it's about one element, on which line. It can't know the
file's name, so add it. An ``Appearance`` throws the same errors.

**Log the ignored attributes while you work.** A misspelled attribute isn't an error, since it may come from a
newer Hudini. It just does nothing, which is hard to spot.

### List what's missing

@Snippet(path: "Troubleshooting", slice: "missing")

### Look up what you see

| What you see | Why |
| --- | --- |
| A red outline where a picture should be | Your `loadImage` returned `nil`. Its name is in ``UIView/missingImages``. |
| Something like `UIText:174` and a number in place of words | `resolveString` returned `nil` for it. |
| A button does nothing | Check that the name in your `switch` matches the document's, and that `update` runs every frame. |
| A click goes through a window into the world | Ask ``WindowManager/contains(_:)`` before updating. See <doc:How-a-Frame-Works>. |
| Escape quits the game | Call `SetExitKey(.null)` after `InitWindow`. |
| Space presses a control and pauses the game | See <doc:Working-Without-a-Mouse>. |
| Nothing draws, or it crashes at the start | Call `InitWindow` before making a view that loads images or fonts. |
| An error about the main actor | Set your target's default isolation, as <doc:Getting-Started> does. |
| `UIView` is ambiguous | The file also imports UIKit. Write `Hudini.UIView`. |
| On Linux, the game stops with a message about `libxml2.so.2` | Install that library, or ship it with the game. |
| A document with an `<Instance>` is refused when it's read from data | Say where its scenes are with `loadScene`. See <doc:Reusing-Parts-With-Scenes>. |
| A placed scene or its rows don't change | `setProperty` and `setRows` return `false` when a name or value doesn't fit. |
| A window opens under a bar | Set ``WindowManager/workArea``. |

### Know what isn't there yet

- The caret stays at the end of a field. Clicking to place it, moving it with the arrows, and choosing part of
  the text don't work yet.
- Menus have no submenus. A document with one is refused.
- A list's items and a pop-up's rows can't be set in a placed scene.
- A sidebar doesn't scroll, so a pane whose row doesn't fit can only be chosen by your code.
- Toolbar items, tabs, and sidebar rows can't be reached with Tab.

The [roadmap](https://github.com/tonytins/Hudini/blob/main/docs/ROADMAP.md) has what's planned. If something
else is wrong, or Hudini ever crashes your game,
[open an issue](https://github.com/tonytins/Hudini/issues).
