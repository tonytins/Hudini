# PearOS

A desktop with one menu bar, which shows the menus of the window in front.

@Metadata {
    @PageKind(sampleCode)
    @CallToAction(url: "https://github.com/tonytins/Hudini/tree/main/Demo/Sources/hudini-demo", purpose: link, label: "View the Source")
}

## Overview

![A desktop with the Notes menu open from the bar along its top, and two windows.](demo-pearos)

Click between Notes and Lamp, and watch the bar change. Each app brings its own menus, and the desktop adds its own
around them.

### Run it

From a copy of [the repository](https://github.com/tonytins/Hudini):

```sh
swift run --package-path Demo hudini-demo --demo pearos
```

### What it shows

- **The bar goes first.** An open menu covers the windows, so it takes the input before they do:

```swift
if let picked = menuBar.update(in: barBounds) {
    handleMenuItem(picked)
}
if !menuBar.tookInput {
    windows.update()
    if IsKeyPressed(.escape), !windows.hasModal {
        isLeaving = true
    }
}
```

- **Menus that join.** Notes has a Help menu of its own. Its role puts its item in the desktop's Help menu, rather than
  beside it:

```xml
<Menu name="notesHelp" title="Help" role="help">
  <MenuItem name="notesTips" title="Notes Tips" hotkey="T"/>
</Menu>
```

- **Checked, dimmed, and listed.** Lamp checks the light that's on, Delete Note waits for a note, and the Window menu
  lists what's open.
- **Status items.** Inbox carries a badge until you open it.
- **A light and a dark mode**, from one appearance.

### Where to look

| File | What to look for |
| --- | --- |
| [`PearOS.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/PearOS.swift) | `refreshMenus` and `handleMenuItem` |
| [`notes.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/pearos/notes.uix) | A resizable window with menus of its own |
| [`lamp.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/pearos/lamp.uix) | Menu items that choose one of a group |
| [`inbox.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/pearos/inbox.uix) | A status item in a document |
| [`appearance.xml`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/pearos/appearance.xml) | A light and a dark theme |

### Go further

<doc:Menus-and-Status-Items> builds a bar like this from the start. <doc:Sample-Opal> puts the menus in the windows.
