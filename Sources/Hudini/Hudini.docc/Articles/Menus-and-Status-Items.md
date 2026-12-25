# Menus and Status Items

Share one menu bar between your game and its windows, or give each window its own.

@Metadata {
    @PageImage(purpose: card, source: "menus", alt: "A menu open from a bar along the top of the screen.")
}

## Overview

A document can describe the menus its window brings. Whether they go in one bar along the top of the
screen, as on a Mac, or in a bar inside the window, as in Windows, is up to your game.

![A desktop with a bar along its top. The Notes menu is open, with New Note, Delete Note, and Clear All Notes.](menus)

```xml
<UIScript version="1">
  <Window width="260" height="140"/>
  <List name="notes" x="8" y="8" width="244" height="124"
        selectable="true"/>

  <Menu name="notesMenu" title="Notes" hotkey="N">
    <MenuItem name="newNote" title="New Note" hotkey="N" shortcut="Ctrl+N"/>
    <MenuItem name="deleteNote" title="Delete Note" hotkey="D"
              shortcut="Ctrl+D"/>
    <MenuSeparator/>
    <MenuItem name="clearAll" title="Clear All Notes" hotkey="C"/>
  </Menu>
</UIScript>
```

### Share one bar

A ``MenuBar`` shows your game's own menus, and those of the window in front:

@Snippet(path: "Menus", slice: "setup")

Each frame, join the two and update the bar before the windows, since an open menu takes the input:

@Snippet(path: "Menus", slice: "update")

``WindowManager/pressMenuItem(named:)`` sends a picked item to the front window's handler, as a press of
that name. The bar draws its titles and open menu, but not its background, so draw that first:

@Snippet(path: "Menus", slice: "draw")

A `<Shell>` does all of this for you: <doc:Taking-the-Whole-Screen> shows a desktop with one bar.

### Merge standard menus

``UIScript/Menu/merging(_:into:at:)`` puts a window's menus after yours, or beside one you name. A menu with
a `role`, or titled exactly File, Edit, View, or Help, joins your menu of that kind, its items first. So a
window can add to your Help menu without a second Help showing up.

Hotkeys are the underlined letters. Merged menus can end up with two the same, and a translated title
may not contain its letter at all. ``UIScript/Menu/withUniqueHotkeys(_:settlingLast:)`` sorts out both.

### Put a bar in each window

Set ``WindowManager/showsMenusInWindows``. Each window grows by ``WindowFrame/menuBarHeight``, so what's in
it keeps its size, and items reach the same handlers. A window's code works either way.

```swift
windows.showsMenusInWindows = true
notes.menuBar?.setChecked(true, named: "wordWrap")
```

Shortcuts then work only in the window in front.

### Check and disable items

- ``MenuBar/setDisabled(_:named:)`` dims a menu or an item, such as Delete with nothing chosen.
- ``MenuBar/setChecked(_:named:)`` ticks one that's on.
- ``MenuBar/setSelected(_:inGroup:)`` puts a dot by one of several, such as the game's speed.
- ``MenuBar/shortcutLabel`` writes shortcuts in your own words, such as a translated Ctrl.

The bar works with the pointer, Alt and a hotkey, the arrows, Enter, and Escape. ``MenuBar/open(menuNamed:)``
opens a menu from a key of your own.

### Show status items

Status items sit at the bar's right end: a clock, a message count. Each can have a title, an image, and a
badge, and reports its name from ``MenuBar/update(in:)`` when pressed, so don't give a menu item the same
name. An item that would cover the menus is left out.

One can come from a document of its own, with a `<StatusItem>` in place of the `<Window>`:

```xml
<UIScript version="1">
  <StatusItem name="inbox" title="Inbox"/>
</UIScript>
```

```swift
let script = try UIScript(contentsOf: inboxURL)
if let described = script.statusItem {
    var inbox = MenuBar.StatusItem(described)
    inbox.hasBadge = true // Until the player opens it.
    menuBar.statusItems.append(inbox)
}
```

### Test menus without a window

Set ``MenuBar/measure``, such as to `{ $0.count * 8 }`, and pass ``MenuBar/Input`` values to
``MenuBar/update(_:in:)``. ``MenuBar/dropDownBounds(of:in:)`` and ``MenuBar/entryBounds(_:of:in:)`` say
where to press.

Hudini has no submenus yet, and refuses a document that has one. The format has the rules for
[menus](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#menus) and [status items](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#status-items).
