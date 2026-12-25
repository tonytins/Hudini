# The Sims Style

A control panel with modes, a chat window, and windows read from two formats.

@Metadata {
    @PageKind(sampleCode)
    @CallToAction(url: "https://github.com/tonytins/Hudini/tree/main/Demo/Sources/hudini-demo", purpose: link, label: "View the Source")
}

## Overview

![A chat window over a control panel, in periwinkle blue with green buttons.](demo-sims)

A panel along the bottom changes with the mode you're in, while a chat goes on above it. Click the lemonade stand on
the lot to open its panel, then move that into a window of its own.

### Run it

From a copy of [the repository](https://github.com/tonytins/Hudini):

```sh
swift run --package-path Demo hudini-demo --demo sims
```

### What it shows

- **One panel at a time.** Each mode is a document of the same height, and the game picks which to update and draw:

```swift
let modePanel = switch mode {
case .live: panel
case .stats: stats
case .options: options
}
```

- **One view in two places.** The stand is drawn at a corner of the panel, or in a window, from the same ``UIView``.
- **Maxis' format.** The stand and the bar at the top of the screen are `.uis` files. See <doc:Reading-UIS-Files>.
- **Parts the game draws.** The face, the needs, and the people are regions the demo draws into.
- **A new accent at any time.** Text, focus, and the windows' places all stay:

```swift
for view in [chat, panel, modes, stats, options, moveLot, bar, stand] {
    view.theme = theme
}
for frame in [window, moveLotWindow, standWindow] {
    frame.theme = theme
}
```

This demo keeps track of its windows itself, so it has to work out which one the pointer is over. For a new game, a
``WindowManager`` does that for you.

### Where to look

| File | What to look for |
| --- | --- |
| [`main.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/main.swift) | The modes, the stand, and the loop |
| [`livepanel1024.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/livepanel1024.uix) | A `<Panel>` with regions the game draws into |
| [`movelot.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/movelot.uix) | A window with a search field in its title bar |
| [`lemonadestand.uis`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/lemonadestand.uis) | A panel in Maxis' format |
| [`appearance.xml`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/appearance.xml) | Colors, fonts, and scroll bars made of images |

### Go further

<doc:Panels-Tabs-and-Panes> covers the panels, and <doc:Drawing-Your-Own-Parts> the regions.
