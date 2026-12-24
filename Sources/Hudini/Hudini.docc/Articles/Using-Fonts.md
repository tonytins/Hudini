# Using Fonts

Draw in Hudini's font, or load your own and share it between windows.

## Overview

Hudini carries a font, Figtree, in a medium cut for text and a bold one for titles. You don't have to load
anything. ``BuiltInFont`` loads it for your game's own text, or use the theme's
``InterfaceTheme/drawText(_:x:y:size:color:)``.

### Name fonts in an appearance

Keep the font's file and size with the rest of the look:

```xml
<Appearance version="1">
  <Font name="text" path="fonts/Rounded.ttf" size="32"/>
  <Font name="tiles" path="fonts/Mono-Bold.ttf" size="48"/>
  <Fonts default="text"/>
  <Style name="tile" font="tiles" fontSize="title"/>
</Appearance>
```

- `<Font>` names a file. `size` is how large its letters are made when it's loaded. Text draws at any size,
  scaled from that one, so load it near the largest you use.
- `<Fonts>` puts fonts in place of the theme's: `default` for text, `title` for window titles and headings,
  and `monospace` for code. Leave one out to keep the theme's.
- A shared `<Style>` can name any font. A window's own style can only ask for `interface`, `title`, or
  `monospace`, so give a window a special font through a shared style.

### Load each one once

Hudini never opens a file. It asks your game for each font, and the theme and every view ask for the same
ones, so keep what you load:

@Snippet(path: "Fonts", slice: "store")

@Snippet(path: "Fonts", slice: "use")

Do this after `InitWindow`. The fonts are the game's, so unload them before the window closes:

@Snippet(path: "Fonts", slice: "unload")

### Or pass one in code

A theme takes `font`, `titleFont`, `monospaceFont`, and `textSizes` directly:

```swift
let theme = InterfaceTheme(
    font: font,
    textSizes: .init(title: 18, button: 16, input: 16)
)
```

For raylib's pixel font, pass `GetFontDefault()`.

### When one doesn't load

Text draws in the theme's font, or Hudini's, so nothing disappears. That also makes it easy to miss: check
``UIView/missingFonts``, and `IsFontValid` for the ones you load yourself.

Another font changes how wide words are. Look at every window after you switch, or let stacks take care of
it, as <doc:Laying-Things-Out> shows.
