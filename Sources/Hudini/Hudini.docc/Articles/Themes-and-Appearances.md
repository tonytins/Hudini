# Themes and Appearances

Give every window one look, in code or in a file, with a light and a dark side.

@Metadata {
    @PageImage(purpose: card, source: "themes", alt: "One window in a light and a dark look.")
}

## Overview

An ``InterfaceTheme`` is the colors, fonts, text sizes, and corners everything draws with. An
``Appearance`` is a file that holds the same, along with styles and art, so a designer can change the
game's look without touching Swift.

![The same ice cream window twice, in pale and in dark purple.](themes)

### Start small

Change the accent, and the rest of Hudini's look stays:

@Snippet(path: "Themes", slice: "code")

``InterfaceTheme/standard`` is dark slate with amber, and ``InterfaceTheme/standardLight`` its light twin.

Give a theme any other surface or text color, and the look becomes yours: whatever you leave out follows
the colors you gave, so slate doesn't turn up beside them. Set the panel, border, text, and title bar
together, so text reads on what it's drawn on.

### Keep the look in a file

An appearance is a document of its own, such as `ice-cream.xml`:

```xml
<Appearance version="1">
  <Theme accent="#7A3E9D" cornerRadius="4"/>
  <Theme mode="light" panel="#F4EEF8" inputBackground="#FFFFFF"
         border="#B9A6C8" text="#2A1836"
         secondaryText="#5E4A6C" titleBar="#E2D3EC"/>
  <Theme mode="dark" accent="#C79AE0" panel="#2A2031"
         inputBackground="#1C1521" border="#574463" text="#F1E8F6"
         secondaryText="#BBA8C7" titleBar="#3B2D45"/>

  <Style name="price" textColor="accent" font="title" fontSize="title"/>
</Appearance>
```

Read it once, from its URL, and make a theme from it for each look:

@Snippet(path: "Themes", slice: "appearance")

A `<Theme>` with no `mode` is what every look shares, and one with a mode adds that look's own. The game
picks one with ``InterfaceTheme/withAppearance(_:mode:loadFont:)``.

Read every window with it too, so they can use its styles and images by name:

```swift
let script = try UIScript(contentsOf: url, appearance: appearance)
```

A window's own `<Style>` or `<Image>` of the same name wins, whole. A window that leans on shared names
can't be read without the appearance.

### Theme attributes

Every one is optional. The colors are `#RRGGBB`, or `#RRGGBBAA` to see through:

- **Surfaces:** `panel`, `panelBottom`, `page`, `inputBackground`, `border`, `overlay`, `windowShadow`
- **Text:** `text`, `secondaryText`
- **What's chosen:** `accent`, `accentText`, `selectedItem`, `selectedItemText`, `chosenTab`,
  `chosenTabText`
- **News:** `good`, `error`
- **Title bars:** `titleBar`, `titleBarBottom`, `titleText`, `backTitleBar`, `backTitleText`,
  `closeButton`, `closeMark`, `minimizeButton`, `minimizeMark`
- **Menus:** `menuHighlight`, `menuHighlightedText`, `menuShadow`

The sizes are `titleSize`, `labelSize`, `bodySize`, `buttonSize`, `inputSize`, `tooltipSize`, `problemSize`,
and `largeTitleSize`. `cornerRadius` and `fontSpacing` finish it.

Some colors follow others until you set them:

| Leave out | And it follows |
| --- | --- |
| `accentText` | White or near-black, whichever reads on the accent |
| `selectedItem` | `panel`, tinted with `accent` |
| `chosenTab` | `accent` |
| `titleText` | `text` |
| `page` | `inputBackground` |
| `backTitleBar`, `backTitleText` | `panel`, `secondaryText` |
| The menus' | `selectedItem` and `accent` |

A few things to know:

- To change the light look rather than the dark one, start from ``InterfaceTheme/standardLight``. A
  `mode="light"` theme over `standard` has to set the light colors itself.
- Hudini's own `page`, `titleText`, `backTitleText`, and `chosenTab` don't follow anything, and they go as
  soon as you set a `panel`, `panelBottom`, `inputBackground`, `text`, `secondaryText`, `titleBar`, or
  `titleBarBottom`.
- A theme that sets `page` fills its lists and plain buttons with it too.
- An appearance can set a color but not take one away. If a theme has a `titleBarBottom` you don't want,
  start from one that doesn't.
- `windowShadow`'s last two digits are how dark it is: `#000000BF` is heavy, and `#00000000` is none.

### Use colors by role

A style can ask for the theme's color instead of fixing its own, so it works in both looks:

```xml
<Style name="price" textColor="accent" font="title" fontSize="title"/>
```

These six are always there: `heading`, `value`, `dim`, `primary`, `good`, and `warning`. Define one of the same
name and yours is used. The roles and rules are in [the format](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#styles).

To change a control's style while the game runs, such as a balance that goes below zero:

```swift
let amount = balance < 0 ? "-$\(-balance)" : "+$\(balance)"
view.setText(amount, named: "balance")
view.setStyle(balance < 0 ? "warning" : "good", named: "balance")
```

`nil` puts back the document's own, and a `<Box>` takes a style the same way. ``UIView/setStyle(_:named:)``
returns `false` when it finds no such control, box, or style. ``UIScript/Style`` has a style's colors as written, and works them out for a theme.

### Change it while the game runs

Everything that keeps a theme takes a new one. Nothing is rebuilt, so text, choices, and where each window
sits all stay:

@Snippet(path: "Themes", slice: "change")

A view passes the theme to its controls. A ``FormLayout`` doesn't own its controls, so set theirs too.

### Draw your own scroll bars

A `<ScrollBar>` in the appearance replaces the slim bar in every list, text area, and page:

```xml
<Appearance version="1">
  <Image name="scrollUp" path="scroll/up.png" stateCount="4"/>
  <Image name="scrollDown" path="scroll/down.png" stateCount="4"/>
  <Image name="scrollThumb" path="scroll/thumb.png"/>
  <ScrollBar width="15" up="scrollUp" down="scrollDown" thumb="scrollThumb"
             thumbCap="6"/>
</Appearance>
```

| Attribute | What it is |
| --- | --- |
| `width` | How wide the bar is, 15 by default. Its arrows are as tall. |
| `up`, `down` | The arrows. With four states: normal, pressed, hovered, and disabled. |
| `thumb` | The thumb, stretched to its length. |
| `thumbCap` | How much of the thumb's top and bottom keeps its shape. |
| `track` | Stretched behind the thumb, between the arrows. |
| `slider` | One image with the track and the thumb, in place of `thumb`, `track`, `thumbCap`, and `width`. |

What you leave out draws plainly, from the theme, so an empty `<ScrollBar/>` is the classic bar with
arrows.

`slider` is how The Sims Online packs its art. The track is the top three-quarters of the image and the
thumb the bottom quarter. Every part draws at its own size, centered across a bar as wide as its widest
part. The track's middle third stretches, and the thumb never does, so it doesn't show how long the
content is.
