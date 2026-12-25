# Opal 3.1

A desktop from the early nineties, where each window has a menu bar of its own.

@Metadata {
    @PageKind(sampleCode)
    @CallToAction(url: "https://github.com/tonytins/Hudini/tree/main/Demo/Sources/hudini-demo", purpose: link, label: "View the Source")
}

## Overview

![A teal desktop with a launcher, a text editor, and a counter whose Step menu is open.](demo-opal)

The launcher opens three small apps, and each keeps its menus under its title bar. Minimize one, and it waits as an icon
along the bottom.

### Run it

From a copy of [the repository](https://github.com/tonytins/Hudini):

```sh
swift run --package-path Demo hudini-demo --demo opal
```

### What it shows

- **One line moves the menus.** The documents are the same either way, and so are the handlers:

```swift
windows.showsMenusInWindows = true
```

- **An item is a press.** A menu item reaches the window's handler as a button does, so both can share a case:

```swift
case .view(.pressed(control: "up")), .view(.pressed(control: "countUp")):
    setCount(count + step)
```

- **One of a group.** Tally's Step menu marks how far each press counts:

```swift
let name = Self.steps.first { $0.value == step }?.key
frame.menuBar?.setSelected(name, inGroup: Array(Self.steps.keys))
```

- **Shortcuts follow the front window.** Ctrl+T stamps the time in Jotter, and only while it's in front.
- **An old look from a few colors.** Square corners and navy menus come from the appearance.

### Where to look

| File | What to look for |
| --- | --- |
| [`Opal.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Opal.swift) | Three apps as small classes, then the desktop |
| [`tally.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/opal/tally.uix) | A window with two menus |
| [`launcher.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/opal/launcher.uix) | A grid of buttons that open apps |
| [`appearance.xml`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/opal/appearance.xml) | Menu highlights and square corners |

### Go further

<doc:Sample-PearOS> has one bar for every window instead, and <doc:Menus-and-Status-Items> compares the two.
