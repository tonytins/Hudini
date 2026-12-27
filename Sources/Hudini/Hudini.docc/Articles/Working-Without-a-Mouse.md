# Working Without a Mouse

Let every window be used from the keyboard, and keep your game's own keys working.

@Metadata {
    @PageImage(purpose: card, source: "keyboard", alt: "A sound window with a ring around its Test button.")
}

## Overview

Tab moves through a window's controls, Space or Enter presses them, and the arrows move a slider or a
list, or switch tabs. You write no code for any of it.

![A sound window. An amber ring marks the Test button, which shows Enter, and Done shows Esc.](keyboard)

The order is the document's, so list controls in the order someone would fill them in. Leave 3 pixels
around each, for the ring that shows which one has the keyboard. The format has [every key](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#keyboard).

### Share the keyboard with your game

Hudini can't stop your game from seeing a key too, so check before you act on one:

@Snippet(path: "Keyboard", slice: "keys")

The two checks cover different things:

- ``UIView/focusedControl`` is the control with the keyboard. Read it before updating. It covers typing.
- ``WindowManager/tookInput`` is set after updating, when a key moved between controls, worked one, or pressed
  a button. It doesn't cover typing.

``UIView/focusedSlider``, ``UIView/focusedCheckbox``, and ``UIView/focusedPopup`` are there for a game that
only shares some keys.

### Know who gets Tab

- A modal window always has it. Any other gets it once one of its controls has the keyboard, such as after
  a click in a field. Until then, Tab is your game's.
- Give a window the keyboard yourself with ``UIView/focus(named:)`` when it opens. A main menu needs this,
  or someone without a mouse can't start.
- When a window closes, the one behind it gets back the place Tab had reached.
- ``UIView/clearFocus()`` takes the keyboard away.

### Switch tabs and panes

Tab stops at a row of tabs before anything in the window, then at a sidebar. Left and Right switch the tabs,
and Up and Down the sidebar's panes. Home and End go to the first and last. The next Tab goes on to what the
page holds.

Each switch reports what a click does, for every page the player passes. If filling a page is slow, do it
once they stop.

This needs a ``WindowFrame``, which draws both rows. While one has the keyboard, ``UIView/focusedControl`` is
the selected tab's toolbar item, or the selected pane.

### Open things from a list

The arrows report `selected` for each item they pass. If choosing an item opens something, open it on
`submitted` instead, which Enter and a double-click send. Otherwise nobody gets past the first item.

### What can't be reached yet

Toolbar items that don't switch a tab need a mouse, as closing a window does. Put anything important in the
window itself as well, or give it a key of your own.
