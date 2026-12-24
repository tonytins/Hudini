# The default look

**Status:** approved 2026-12-24. Built. **Date:** 2026-12-24.

Hudini's own look, what a game gets before it chooses anything, should show how a good interface is put together.
Today it's a dark theme in raylib's pixel font, where the title bar, the page, and every button weigh the same. CityLimits
fixed this for itself by working around Hudini. This brings those rules here, so every game starts with them.

## The rules

1. **One thing leads.** A window has one heading, value, or button that's read first.
2. **Surfaces come in steps:** the frame, the page on it, and the field in the page.
3. **What's chosen is filled**, not only a different color of text.
4. **Color means something:** the accent for what's chosen or the way on, green for good news, red for bad. The words say
   it too.
5. **The front window is obvious.** The ones behind it fade their titles.
6. **Keys sit by what they do**, once someone uses the keyboard.

A game can break any of them. They're where it starts.

## Approaches

- **Change only the colors.** Small, but the weight of things comes from the font, the fills, and the title bars.
- **A new look beside the old one, picked by name.** Nothing changes for anyone, and the default stays a poor example.
- **A new default, on parts any theme can use** (picked). Games with a look of their own keep their colors and get the
  structure. Games that lean on the default change visibly.

## Decisions

- **The default is slate**, dark, with an amber accent. Its light twin has a dark title bar over a light page. Corners are
  8 pixels, and windows have a shadow, deepest under the front one.
- **Hudini carries a font**, Figtree Medium and Bold, about 115 KB. It's in the code rather than a resource bundle, which
  a game has to ship beside its program and which stops the program when it's missing.
- **Ready-made styles:** `heading`, `value`, `dim`, `primary`, `good`, and `warning`. A game's own style of the same name
  replaces one.
- **`warning` is the theme's `error` color**, not a second red. `good` is new, and a theme that doesn't set it gets a green
  that reads on its panel.
- **List rows are tinted when chosen**, and a look can ask for solid ones.
- **Sliders fill up to the knob** in every game. Scroll bars get slimmer, except where a game supplies its own art.
- **Buttons show Enter and Esc only after the keyboard is used.**
- **Chosen tabs and buttons take the accent**, with white or near-black words, whichever reads. A style that already
  says how a chosen button's words look keeps its background, so no game's buttons turn unreadable.
- **Slim scroll bars have no arrows.** The track, the wheel, and the keys do the same work, and an empty `<ScrollBar/>`
  brings the classic bar back.
- **A color a theme doesn't set comes from the ones it does**, never from slate. A pale blue game shouldn't grow an amber
  tab.

- **Text is one size**, 14, apart from titles and small notes. The old sizes made up for the pixel font, and left
  buttons and fields larger than what they were about.
- **Shadows fall below.** Measured from macOS today: about a third as dark as black right under the window in front,
  an eighth at its sides, and next to none above, gone after some 30 pixels. Windows behind have a smaller, fainter one.
  Mac OS X Tiger's was twice as dark and tighter, which `windowShadow` can lean toward with a higher alpha.
- **The button Enter presses is filled**, and so is a ticked checkbox, in every look.
- **A game can give a control the keyboard**, with `focus(named:)`. The demo's menu, which has only buttons, couldn't be
  worked by keys without it.
- **The slate look's own colors go as soon as a theme sets a surface or text color.** Changing only the accent keeps them.

## What the games will see

Checked against each game's code on 2026-12-24. Phase 1 changes nothing they draw. Phase 2's drawing
reaches all of them, in their own colors.

| Game | How it makes its theme | When the default changes |
| --- | --- | --- |
| CityLimits | Its own colors and Figtree, from an appearance | Keeps its colors. |
| Distro Tycoon 2 | Its own colors in Swift, for light and dark | The same as CityLimits. |
| Simburbia | The standard colors, with its own fonts | Turns slate, unless it sets its colors. |
| AmtrakStatus | The standard colors for what its documents leave out | Its station picker changes. |
| Depot | Its own two looks over the standard one | Keeps the colors it sets. Its tests compare with Hudini's looks, and its reader has to learn the new color roles and styles. |

A game that wants to stay as it is sets its colors in an appearance's `<Theme>`.

## The demos

- **The menu** wears the default, with a switch between dark and light.
- **The Sims style** gets a look of its own, periwinkle and green, in Comic Neue.
- **CityLimits style** keeps its colors, with the rules on top.
- **PearOS and Opal 3.1** keep their looks and get faded back titles. Opal asks for raylib's pixel font by name.

## Phases

- [x] **Phase 1: Theme parts.** The built-in font, a title font, `good` and `warning`, and the check of the games above.
- [x] **Phase 2: Drawing the rules.** Front and back windows, the shadow, filled buttons and tabs, sliders, scroll bars,
  key hints, a panel that fades from one color to another, and changing a control's style while the game runs.
- [x] **Phase 3: The new default.** Slate, its light twin, and the ready-made styles.
- [x] **Phase 4: The demos.** The menu, The Sims style, CityLimits style, and what the guides say about them.
