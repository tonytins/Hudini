# Reading .uis Files

Use the interface files The Sims Online shipped with, or write your own in their format.

## Overview

A `.uis` file is Maxis' plain-text interface format. Hudini reads one into the same ``UIScript`` as its own
XML, so everything after that works the same. For a new game, write `.uix` instead: it can say more, and
it tells you when something's wrong.

### Read one, and check what came of it

These files leave much of their meaning to the game's code, so Hudini is forgiving with them. Only broken
syntax throws. Everything else it couldn't use is listed:

@Snippet(path: "ReadingUIS", slice: "read")

- ``UIScript/conversionNotes`` are tags and values with no equivalent, such as an image that isn't defined
  or a control with no size.
- ``UIScript/ignoredAttributes`` are attributes Hudini has no place for, such as `tracking`.

Names ignore case, as they do in the real files. A control's colors and font become a style named after it,
and its `id` becomes ``UIScript/Control/legacyID``.

### Read its settings

Game code gives a `SetControlProperties` entry its meaning, so Hudini keeps each one as a setting for you:

@Snippet(path: "ReadingUIS", slice: "settings")

Three kinds also make something you can show:

- `DialogSize` with a size becomes the window. Without it, the window fits the sizes the file states, which
  can't include one that comes from an image.
- One with an image and a position becomes a hidden `<Visual>`.
- One with a position and a size becomes a hidden `<Region>`.

Show either with `setHidden(false, named:)`.

### Supply the text

The game keeps its words in `.cst` tables, which these files point to by table and number. Read them with
[SwiftCST](https://github.com/tonytins/swift-cst), a separate package:

```swift
import SwiftCST

let text = UIText(gameData: installURL.appendingPathComponent("gamedata"))
let view = UIView(script: script, resolveString: { resource in
    // The table is the number at the end: `UIText:174` means 174.
    let number = resource.table.split(separator: ":").last
    guard let id = number.flatMap({ Int($0) }) else {
        return nil
    }
    return try? text.textIfPresent(for: id, key: resource.index)
})
```

Text it can't find is listed in ``UIView/missingStrings``. Use `try` rather than `try?` to hear about a table
that can't be read. `UIText(directory:)` reads a folder of your own, with files named `_<id>_<name>.cst`.

### Place one in a document of yours

An `<Instance>` can place a `.uis` file, as it does a scene:

```xml
<Instance name="stand" scene="lemonadestand.uis" x="165" y="32"/>
```

It has no `<Property>`, so nothing in it is private. Anything can be set by its own name, such as `ServeButton.enabled`. See
<doc:Reusing-Parts-With-Scenes>.

### Know what looks different

- Lists and text areas have their own scroll bars, so a slider or arrows placed beside one scroll nothing.
  Hide them by name.
- A slider's image isn't drawn. It gets a plain track and thumb.
- A slider runs along its longer side, whatever its `orientation` says.
- Of the alignments, only `alignment=3`, which centers, is understood.

[The format's page](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIS.md) has the syntax and
which tags become which controls. The demo's lemonade stand is
[one such file](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/lemonadestand.uis).
