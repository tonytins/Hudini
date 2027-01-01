# Departure Board

A railway station's screen, whose trains come, go, and change places.

@Metadata {
    @PageKind(sampleCode)
    @CallToAction(url: "https://github.com/tonytins/Hudini/tree/main/Demo/Sources/hudini-demo", purpose: link, label: "View the Source")
}

## Overview

![A navy departure board: one train at the top with its route, and a row for each after it, with the line in its own color.](demo-station)

You're the stationmaster at Bridgeport. Hold a train, and the ones it now leaves after move ahead of it. Choose one to
see its route at the top.

### Run it

From a copy of [the repository](https://github.com/tonytins/Hudini):

```sh
swift run --package-path Demo hudini-demo --demo station
```

### What it shows

- **A train is written once.** `train.uix` is a `<Scene>`, and the board places it for each row it's given. A row is
  named for its train's number, so it's still the same row wherever it moves, and keeps the keyboard:

```swift
return SceneRow(name: "\(train.number)", values: [
```

- **The board is told how things are, not what changed.** Each minute, it's given every row it should have.
  ``UIView/setRows(_:of:)`` works out which came, went, or moved:

```swift
view.setRows(rows, of: "trains")
```

- **A held train waits before it moves.** Its row stays put while the new time is lit, so pressing Hold twice never holds
  the train that took its place.
- **Rows have rows.** Where a train stops is a property of its row that takes rows of its own.
- **A button says why it can't be pressed.** Hold becomes Too late at last call, and Held 30 min when that's enough.
- **The rules stand alone.** `Timetable.swift` knows nothing about Hudini, so its tests need no window.

### Where to look

| File | What to look for |
| --- | --- |
| [`DepartureBoard.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/DepartureBoard.swift) | `showBoard()`, which gives the board its rows |
| [`Timetable.swift`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Timetable.swift) | The trains, and when one can be held |
| [`board.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/station/board.uix) | A `<Shell>` with one scene at the top and a page of them below |
| [`train.uix`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/station/train.uix) | The properties a row can be given |
| [`appearance.xml`](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/station/appearance.xml) | A style for each line, which a row is given by name |

### Try changing

- Add a fifth line, with a style of its own.
- Give two trains on one platform something to say about it.

### Go further

<doc:Reusing-Parts-With-Scenes> builds a smaller one from the start, and <doc:Taking-the-Whole-Screen> has more about
shells.
