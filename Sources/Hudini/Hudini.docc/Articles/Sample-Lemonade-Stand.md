# Lemonade Stand

A whole small game: three windows, a price to set, and a look for day and evening.

@Metadata {
    @PageKind(sampleCode)
    @CallToAction(url: "https://github.com/tonytins/Hudini/tree/main/Sources/Hudini/Hudini.docc/Tutorials/Code", purpose: link, label: "View the Source")
}

## Overview

![The stand in the evening, with its window and its book in dark lemon colors.](stand-dusk)

This is where <doc:/tutorials/Hudini> ends up. Start here if you'd rather read a finished game than build one.

### Run it

From a copy of [the repository](https://github.com/tonytins/Hudini):

```sh
Scripts/build-tutorial.sh --play
```

### What it shows

- **The game keeps the numbers.** `Stand` knows nothing about Hudini, and the windows only show it.
- **A button that can't be used says why.** Squeeze more goes dim, and the line under it has the reason.
- **Closing asks first**, and both Enter and Escape are the safe answer.
- **The look changes while it runs.** Every window takes a new theme, open or not:

```swift
func followTheSun() {
    let theme = isEvening ? dusk : daylight
    for window in [standWindow, bookWindow, questionWindow] {
        window.theme = theme
        window.view?.theme = theme
    }
}
```

### With a pause menu

Hudini's demo has the stand too, with a drawer the tutorial leaves out:

```sh
swift run --package-path Demo hudini-demo --demo lemonade
```

![The stand in the evening, paused, with a drawer of buttons on the left.](stand-pause)

Closing the stand's window there only puts it away. The pause menu brings it back to the middle, wherever it was last
dragged. [`LemonadeStand.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/LemonadeStand.swift)
has it all, and <doc:Adding-a-Drawer> the parts.

### Where to look

These are the tutorial's last versions of each file.

| File | What to look for |
| --- | --- |
| [`main.swift`](https://github.com/tonytins/Hudini/blob/main/Sources/Hudini/Hudini.docc/Tutorials/Code/look-08-main.swift) | The windows, their handlers, and the loop |
| [`Stand.swift`](https://github.com/tonytins/Hudini/blob/main/Sources/Hudini/Hudini.docc/Tutorials/Code/work-08-rules.swift) | The rules, with no interface in them |
| [`World.swift`](https://github.com/tonytins/Hudini/blob/main/Sources/Hudini/Hudini.docc/Tutorials/Code/look-07-world.swift) | The lawn and the stand, in plain raylib |
| [`stand.uix`](https://github.com/tonytins/Hudini/blob/main/Sources/Hudini/Hudini.docc/Tutorials/Code/look-06-stand.uix) | A small window with one thing that leads |
| [`question.uix`](https://github.com/tonytins/Hudini/blob/main/Sources/Hudini/Hudini.docc/Tutorials/Code/ask-06-question.uix) | A form whose default is the safe answer |
| [`look.xml`](https://github.com/tonytins/Hudini/blob/main/Sources/Hudini/Hudini.docc/Tutorials/Code/look-05-look.xml) | A light and a dark theme, and a style |

### Try changing

- Add weather that brings more people, and say so in the book.
- Let the player name the stand, with a `<TextField>` in a `<Form>`. See <doc:Asking-With-Forms>.
