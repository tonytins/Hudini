# Tab between controls

**Status:** approved 2026-12-24. Built. **Date:** 2026-12-24.

Tab and Shift+Tab move the keyboard through a window, and Space or Enter presses the button it's on. The rules are in
[UIScript Extended](../uiscript/UIX.md#keyboard). This note keeps the reasons.

## Approaches

- **Tab always goes to the front window.** Everything can be reached without a mouse, but any game with a window open
  loses the key.
- **Tab goes to a modal window always, and to others once they're in use** (picked). The game keeps its keys until the
  player shows they mean the window. It costs one click to start in an ordinary window.

## Decisions

- **Document order**, with no attribute for another one. A document that reads in the wrong order can be reordered.
- **Clicking a button doesn't focus it.** The next Space would press it again, when the player meant to pause.
- **Enter presses the focused button, not the default.** The ring shows which. Pressing a button other than the one
  that's marked would be a surprise.
- **Escape gives the keyboard back, but only after a Tab.** Someone without a mouse needs a way out. A control that was
  clicked leaves Escape to the game, as before.
- **The ring goes around whatever Tab reached**, not only buttons. The first sketch left sliders and checkboxes with the
  outline a click gives them, and in CityLimits' colors that was too faint to find.
- **Lists you can choose from are included**, since they're the main part of some windows. An arrow reports the same
  `selected` as a click, so a preview beside the list follows it. A game that opens something on `selected` has to
  tell the two apart, which the guide shows.
- **Enter in a list acts as a double-click**, and with nothing chosen it's still the default button's.
- **A window gets its place back** when the one in front of it closes, but only for someone who was using Tab. Opened
  again, it starts afresh.
- **A control that's hidden or disabled while it has the keyboard keeps the place**, so a button that greys itself out
  doesn't send the player back to the start.

## Left out

Arrow keys in toolbars, tabs, sidebars, and grids of buttons, and scrolling read-only text from the keyboard. The last
fits better with scrolling pages.
