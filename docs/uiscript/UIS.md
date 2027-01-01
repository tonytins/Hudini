# UIScript

UIScript is The Sims Online's interface format: plain-text files with the `.uis` extension that describe a window's
images, strings, and controls. Maxis shipped them with the game. Hudini's XML form of the same ideas is
[UIScript Extended](UIX.md) (`.uix`).

Maxis never published a specification for `.uis`, so this page describes the format as Hudini's reader handles it.
`UISReader` in `Sources/Hudini` is that reader; `UIScript(uisData:)` and `UIScript(uisContentsOf:)` read a file into
the same model as a `.uix` document. [`debugbar.uis`](../../Demo/Sources/hudini-demo/Resources/debugbar.uis) and
[`lemonadestand.uis`](../../Demo/Sources/hudini-demo/Resources/lemonadestand.uis) are original examples in Hudini's
demo. What remains uncertain is in [the roadmap's open questions](../ROADMAP.md#open-questions).

## Syntax

A `.uis` file looks like XML, but tags are never closed:

```text
<AddButton "SpeedSlow" id=2 image="SpeedArrowImg" position=(200,7) tooltip="SlowSpeedTip">
```

- A tag starts with `<`, then its name, then an optional positional name in quotes (`"SpeedSlow"` above), then its
  attributes as `key=value`. A key with no `=` takes no value.
- A value is a quoted string (`"SpeedArrowImg"`), a tuple such as `(200,7)`, or an unquoted word (`2`).
- `#` starts a comment that runs to the end of the line, whether it begins a line or comes after a tag.
- Tag, attribute, and reference names ignore case: `tooltip` and `toolTip` are one attribute, and a control's
  `image="barbackgroundimg"` names the `DefineImage "BarBackgroundImg"`.
- Files are read as UTF-8, or as Latin-1 when they aren't valid UTF-8.
- Only broken syntax refuses the file: a tag with no name or no closing `>`, a missing closing quote or `)`, an
  `<End>` with no `<Begin>`, or a `<Begin>` with no `<End>`. Everything else is reported; see
  [What gets reported](#what-gets-reported).

## Scopes

`<Begin>` and `<End>` delimit a scope, and `<SetSharedProperties>` gives every tag in its scope a default value for
an attribute:

```text
<Begin><SetSharedProperties stringDir="DemoText" stringTable=5>
    <DefineString "SlowSpeedTip" stringIndex=1>
<End>
```

A tag's own attribute wins over a shared one. Scopes nest, and a nested scope starts with its parent's properties.

## Tags

| Tag | Becomes |
| --- | --- |
| `DefineImage "name"` | `<Image>`. It needs a `path`, an `assetID`, or both. |
| `DefineString "name"` | `<String>`, whose table is `stringDir:stringTable`, from `stringDir`, `stringTable`, and `stringIndex`. |
| `AddText "name"` | `<Text>` |
| `AddFormatedText "name"` | `<FormattedText>` |
| `AddButton "name"` | `<Button>` |
| `AddTextEdit "name"` | `<TextField>` |
| `AddListBox "name"` | `<List>` |
| `AddSlider "name"` | `<Slider>` |
| `AddProgressBar "name"` | `<ProgressBar>` |
| `SetControlProperties "name"` | A setting, available from `setting(named:)`. A few names also make elements; see [Settings](#settings). |
| `Begin`, `End`, `SetSharedProperties` | Scope shared properties. |

A tag that isn't one of these is reported in `conversionNotes` and skipped.

## Attributes

| Attribute | Meaning |
| --- | --- |
| `position=(x,y)` | The control's position. Without one it sits at the corner, with a note. |
| `size=(w,h)` | The control's size. A negative size is left out with a note. |
| `edgeOffsetL`, `edgeOffsetR`, `edgeOffsetT`, `edgeOffsetB` | Distances to the window edges. `offsetL`, `offsetR`, `offsetT`, and `offsetB` are accepted too. Both sides on an axis stretch the control between them. |
| `id` | The control's `legacyID`. |
| `text` | Literal text, or the name of a defined string, which becomes a reference to that `<String>`. |
| `image` | On a button, the name of a defined image. An undefined one is reported and the button has none. |
| `imageStates` | How many slices a button's image has. Buttons default to 4; 1, 4, and 6 are read, and another count is reported and shows the whole image. |
| `tooltip` | The name of a defined string. An undefined one is reported and dropped. |
| `alignment` | An integer. `3` centers the text; any other value is reported and the text stays left-aligned. |
| `capacity` | On a text field, its maximum length. A value of 0 or less is reported and the default applies. |
| `mode` | `kReadOnly` on a text field makes it read-only. |
| `minValue`, `maxValue` | A slider's or progress bar's range, which defaults to 0 to 1. An empty range is reported and the default applies. |
| `font` | A positive integer text size. |
| `color` or `textColor`, `colorSelected` or `textColorSelected`, `colorHighlighted` or `textColorHighlighted`, `colorDisabled` or `textColorDisabled`, `backColor` or `backgroundColor`, `frameColor` | An `(r,g,b)` tuple with channels from 0 to 255. These and `font` become a `<Style>` named after the control, such as `<name>Style`. |

## Placing a `.uis` file

A UIScript Extended document can place a `.uis` file with an [`<Instance>`](UIX.md#instances), as it does a scene. The
ending of its `scene` says which it is:

```xml
<Instance name="stand" scene="lemonadestand.uis" x="165" y="32">
  <Set property="PriceSlider.value" value="3"/>
</Instance>
```

- **Nothing in it is private.** These files can't say what may be changed, so everything can be. Each part of a control is a
  property, named as `sets` names it in a [`<Property>`](UIX.md#properties): the control, a `.`, and `text`, `image`, `style`,
  `value`, `shown`, `enabled`, or `selected`. Names are as the file writes them, capitals included.
- **A game reaches it by name** too, as `stand/PriceSlider`, which is how it fills a list. `setting(named:)` has its settings,
  such as `stand/PanelPosition`.
- **In a scene that's private, it is too.** Whatever places that scene reaches only what the scene declares, such as
  `sets="stand.PriceSlider.value"`.
- **Its size** is its `DialogSize`, or what fits its contents, unless the instance has a `width` and `height`. A button that takes
  its size from its image isn't counted, since the reader doesn't see images.
- **An image's `path` is left as the file has it,** where one in a scene is measured from the scene.
- `conversionNotes` and `ignoredAttributes` list what was left out of it, with its path as their `scene`.

Renaming a control in the file can break a document that sets it, which a private scene avoids.

## Reading `.uis` in Hudini

[Reading .uis Files](https://tonytins.github.io/Hudini/documentation/hudini/reading-uis-files/) shows how a game
reads one, gets at its settings, and supplies its text. In short: only broken syntax throws, such as an unclosed tag or
an unmatched `<End>`, and everything else without an equivalent is listed in `conversionNotes` or `ignoredAttributes`. A
control's colors and font become a `<Style>` named after it. Names ignore case, as they do in real files, and `id`
becomes `legacyID`. `AddTextEdit` and the other controls map to the elements listed under [Tags](#tags).

Lists and text areas show their own scroll bars, so a `.uis` slider or scroll button placed beside one, which TSO's
game code connected to it, reads as an ordinary slider or button that scrolls nothing. Hide it by name with
`setHidden(_:named:)`. A slider runs along its longer side, so `orientation` is listed in `ignoredAttributes`. Only
`alignment=3`, which centers, is understood. See the [roadmap's open questions](../ROADMAP.md#open-questions) for
what remains unknown.
