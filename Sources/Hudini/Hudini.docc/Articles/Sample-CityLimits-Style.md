# CityLimits Style

A city map under a set of tools, with windows that pause it, question it, or stay out of the way.

@Metadata {
    @PageKind(sampleCode)
    @CallToAction(url: "https://github.com/tonytins/Hudini/tree/main/Demo/Sources/hudini-demo", purpose: link, label: "View the Source")
}

## Overview

![A city map under a palette of tools and a status bar, with a budget window in front.](demo-city)

This is the one to read for a game with a lot of windows. Paint zones on the map, open the budget, and answer a
petition while the city goes on.

### Run it

From a copy of [the repository](https://github.com/tonytins/Hudini):

```sh
swift run --package-path Demo hudini-demo --demo city
```

### What it shows

- **A main menu and credits.** Both are `<Shell>` documents, which take the whole screen in turn. Settings opens over the
  menu, in the same window the city uses:

![The game's name and five choices over a skyline, with the settings window open beside them.](demo-city-menu)

```swift
windows.showShell(credits) { [unowned self] event in
    if event == .view(.pressed(control: "back")) {
        showMainMenu()
    }
}
```

- **A class for each window.** It owns its view and its handler, so the game loop stays short. The budget opens as a
  modal window, and the city waits for it:

```swift
showBudget()
windows.open(frame, modal: true) { [unowned self, unowned windows] event in
    handle(event, in: windows)
}
```

- **Clicks go to the top.** Windows update first. The tools and the map only get what the windows leave:

```swift
let hudTakesInput = !windows.hasModal && !isOverWindow
if hudTakesInput {
    updateHUD()
    if let pressedIcon {
        windows.restore(pressedIcon)
    }
}
```

- **One window for every question.** `ConfirmWindow` takes the words, and what to do with the answer.
- **Drawers that slide in from the sides.** Milestones sits over a skyline the demo paints, and opens by itself when the
  city earns something. Meet has tabs, and opens petitions in a window over it:

![A drawer of milestones on the left of the map, with the tools moved over beside it.](demo-city-drawer)

- **Room for a drawer.** The tools and the overview follow its edge, so they're still in reach:

```swift
let handle = 20 * windows.drawerProgress
let isOnLeft = covered.x <= 0
```

- **Larger text.** The settings grow the interface and leave the map alone.
- **Tabs, pop-up lists, and a page that scrolls**, which work with no code of the game's.

### Where to look

| File | What to look for |
| --- | --- |
| [`CityDemo.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/CityDemo.swift) | Each window as a class, then the city and its loop |
| [`CityMenu.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/CityMenu.swift) | The main menu and the credits, swapped for each other |
| [`mainmenu.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/mainmenu.uix) | A menu centered down the screen |
| [`credits.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/credits.uix) | A shell with tabs |
| [`budget.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/budget.uix) | A window that leads with one number |
| [`citypanel.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/citypanel.uix) | Tabs, a title the player can edit, and rows of neighbours |
| [`petition.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/petition.uix) | Stacks that fit words of any length |
| [`milestones.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/milestones.uix) | A drawer whose cards change as they're earned |
| [`meet.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/meet.uix) | A drawer with tabs |
| [`settings.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/settings.uix) | A long page in a `<Scroll>` |
| [`appearance.xml`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/appearance.xml) | One accent, only for what can be clicked or is chosen |

### Go further

<doc:Taking-the-Whole-Screen> covers the menu, <doc:Adding-a-Drawer> the drawers, <doc:Managing-Windows> the manager, and <doc:Making-Text-Larger> the scale.
