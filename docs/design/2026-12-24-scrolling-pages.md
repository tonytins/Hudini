# Scrolling pages

**Status:** approved 2026-12-24. Phases 1 to 3 of 4 are built. **Date:** 2026-12-24.

`<Scroll>` is a page of controls longer than the room it has.

```xml
<Pane name="disasters" title="Disasters">
  <Scroll name="disastersPage" x="0" y="0" width="470" height="360">
    <VStack name="rows" x="12" y="14" width="430" spacing="10">…</VStack>
  </Scroll>
</Pane>
```

## Why

Only lists and text areas scroll. CityLimits' settings and mods are pages of buttons and labels, so the game moves and
hides whole rows itself, draws its own bar, and lists the names of every row's controls to do it.

## Approaches

- **An attribute on a stack**, such as `scroll="true"`. Less to learn, but an older reader would ignore it and spill the
  page over the window. It also leaves out pages placed by hand, which CityLimits' are.
- **A bar in the document, moved by the game.** That's what CityLimits has now.
- **An element around any contents** (picked). An older reader refuses it, and nothing on the page changes.

## Decisions

- **Positions are the page's own**, from the room's top-left corner. Tabs and forms measure from the window, but a page
  is longer than the window, so a `y` of 900 in one 400 tall would be harder to follow.
- **The page ends as far below its last control as its first is from the top.** Otherwise the last row would sit against
  the edge, and every document would need an empty control to fix that.
- **The bar takes its width from the page only while it shows**, as a list's does. What stretches to the page's edge
  makes room by itself. What's placed by hand needs 15 pixels left for it, or the width of the appearance's own bar.
- **It scrolls by pixels**, and what's at the edge is cut off. Whole rows, as CityLimits does it, need something to say
  what a row is.
- **No page in a page.** The wheel would have two answers, and nothing has needed it.
- **A page keeps its place** when its contents change and while its tab is away. The game sends it back to the top.
- **The wheel goes to a list or text area under the pointer first**, if it has more to show, and to the page otherwise.
  Until the wheel rests for a third of a second, it stays with what it was scrolling, so reaching a list's end doesn't
  start moving the page, and a list that slides under the pointer doesn't stop it.
- **Tab scrolls to what it reaches.** It stops at the page itself only when that's too long and has nothing else to stop
  at, such as a page of help, and the arrows scroll it. Read-only text areas and logs with more to show get the same.
  A click gives none of them the keyboard, so the arrows stay the game's.

## Risk

raylib clips to one rectangle at a time, and lists and fields already clip their text, so a page has to combine the two.
A game that sets its own clipping while it draws a region on a page would draw outside the page.

Hudini puts its own clipping back after each region, so the rest of the page is still cut off.

What's on a page draws in one pass, after everything that isn't on one, so clipping changes once a page rather than
once a control.

## Phases

- [x] Phase 1: Read and lay out `<Scroll>`
- [x] Phase 2: Draw it, with clipping and the bar
- [x] Phase 3: Wheel, mouse, and keyboard
- [ ] Phase 4: A settings window in the city demo, and docs
