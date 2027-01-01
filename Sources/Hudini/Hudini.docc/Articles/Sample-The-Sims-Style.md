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

- **A panel made of parts.** Each part is a `<Scene>` in a file of its own, and the panel places them with
  `<Instance>`. A mode shows some and hides the rest, each by one name:

```swift
for (part, isShown) in parts {
    panel.setHidden(!isShown, named: part)
}
```

- **One file in two places.** The panel and a window each place the lemonade stand:

```xml
<Instance name="stand" scene="lemonadestand.uis" x="165" y="32"/>
```

- **A row for each score.** The file has one score in it, and the game gives it four.
- **Maxis' format.** The stand and the bar at the top of the screen are `.uis` files. See <doc:Reading-UIS-Files>.
- **Parts the game draws.** The face, the needs, and the people are regions the demo draws into.
- **A new accent at any time.** Text, focus, and the windows' places all stay:

```swift
for view in [chat, panel, modes, moveLot, bar, standView] {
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
| [`controlpanel.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/controlpanel.uix) | A `<Panel>` made of scenes |
| [`household.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/panel/household.uix) | A scene with properties, and regions the game draws into |
| [`stats.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/panel/stats.uix) | A scene that repeats another |
| [`movelot.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/movelot.uix) | A window with a search field in its title bar |
| [`lemonadestand.uis`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/lemonadestand.uis) | A panel in Maxis' format |
| [`appearance.xml`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/appearance.xml) | Colors, fonts, and scroll bars made of images |

### Go further

<doc:Panels-Tabs-and-Panes> covers the panels, and <doc:Drawing-Your-Own-Parts> the regions.
