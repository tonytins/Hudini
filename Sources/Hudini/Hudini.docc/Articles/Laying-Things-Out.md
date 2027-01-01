# Laying Things Out

Place controls by hand, or let stacks, boxes, grids, and pages do it.

@Metadata {
    @PageImage(purpose: card, source: "layout", alt: "A letter in a window, as tall as its words.")
}

## Overview

A control has an `x`, `y`, `width`, and `height`, measured from the top-left corner under the title bar.
For a window that never changes, that's all you need. The rest of this page is for the ones that do.

### Follow the window's edges

An edge offset keeps a control a fixed distance from an edge, and one on both sides stretches it:

```xml
<UIScript version="1">
  <Window width="300" height="200" minWidth="240" minHeight="140"
          resizable="true"/>
  <List name="notes" x="8" y="8" width="284" height="146"
        edgeOffsetLeft="8" edgeOffsetRight="8"
        edgeOffsetTop="8" edgeOffsetBottom="46"/>
  <Button name="add" x="212" y="162" width="80" height="28" text="Add"
          edgeOffsetRight="8" edgeOffsetBottom="10"/>
</UIScript>
```

A `resizable` window has a grip, which ``WindowFrame`` handles. To resize a view yourself, call
``UIView/setWindowSize(_:)`` and draw the window at ``UIView/windowSize``, which never goes below the
minimum.

### Keep something in the middle

A center offset of 0 keeps the middle of a control in the middle of the window, however large it gets.
Any other number moves it right or down from there, and a negative one left or up. It works on a stack
too, so a whole menu can sit in the middle:

```xml
<UIScript version="1">
  <Window width="640" height="480"/>
  <VStack name="menu" x="220" y="206" width="200"
          centerOffsetX="0" centerOffsetY="0">
    <Button name="play" height="30" alignment="left" text="Play"/>
    <Button name="quit" height="30" alignment="left" text="Quit"/>
  </VStack>
</UIScript>
```

An `x` and `y` are still needed, for readers that don't know about center offsets. A control is centered
on an axis or held to its edges, not both. The words on a button are centered unless its `alignment`
says otherwise.

### Stack what has no known size

You can't know how long a letter is, or how long it gets in another language. A `<VStack>` places things
in a column and an `<HStack>` in a row, each as tall as its words need:

![A window with a letter about a bridge on a paler box, and Later and Agree buttons under it.](layout)

```xml
<UIScript version="1">
  <Window width="340" height="200"/>

  <Box name="paper" around="letter" padding="12"/>
  <VStack name="page" x="24" y="24" width="292" spacing="24">
    <VStack name="letter" spacing="8">
      <Text name="subject" style="heading"/>
      <Text name="words" overflow="wrap"/>
      <Text name="from" style="dim"/>
    </VStack>
    <HStack name="answers">
      <Button name="later" width="80" height="28" text="Later"/>
      <HStack name="gap"/>
      <Button name="agree" width="100" height="28" style="primary"
              text="Agree"/>
    </HStack>
  </VStack>
</UIScript>
```

An empty stack, like `gap`, pushes what comes after it to the far end. Once the words are in, size the
window to them, up to a limit:

@Snippet(path: "Layout", slice: "fit")

- Hiding something in a stack closes the gap it leaves.
- The view works a stack out again only when something in it really changed.
- ``UIView/setBounds(_:named:)`` on something in a stack takes it out: it goes where you put it, and the
  rest close up.

### Group with a box

A `<Box>` is the pale ground behind what belongs together, and takes no input. Give it a place of its
own, or put it `around` a stack to follow it. Without a style, it takes the theme's page color.

### Repeat with a grid

A `<Grid>` places controls in cells of one size, left to right and then down. It suits a palette:

```xml
<Grid name="tools" x="8" y="26" width="88" height="98" cellWidth="42"
      cellHeight="30" spacing="4">
  <Button name="road" text="Road"/>
  <Button name="park" text="Park"/>
</Grid>
```

The grid only places things. To choose one of its buttons, call ``UIView/setSelected(_:named:)`` when
it's pressed. A grid doesn't scroll, and a document with more controls than cells is refused. If a grid
shrinks while the game runs, the cells that no longer fit are hidden.

When each cell has the same few things in it, or your game decides how many there are, write the cell once.
<doc:Reusing-Parts-With-Scenes> shows how.

### Scroll what's too long

A `<Scroll>` is a page of controls longer than its room. The wheel, its bar, and the keyboard work with no
code of yours.

```xml
<UIScript version="1">
  <Window width="340" height="200"/>
  <Scroll name="page" x="0" y="0" width="339" height="200"
          edgeOffsetLeft="0" edgeOffsetRight="1">
    <VStack name="rows" x="12" y="14" width="300" spacing="10"
            edgeOffsetLeft="12" edgeOffsetRight="12">
      <Checkbox name="fires" height="24" text="Fires"/>
      <Text name="firesAbout" style="dim" overflow="wrap"
            text="Now and then, a building catches fire."/>
    </VStack>
  </Scroll>
</UIScript>
```

- Give what's on the page left and right offsets, as here, and it makes room for the bar by itself.
- Where a page reaches the window's right edge, an `edgeOffsetRight` of 1 keeps its bar off the outline.
- A page keeps its place. Call ``UIView/scrollToTop(named:)`` when its window opens again, and
  ``UIView/scrollIntoView(_:)`` to bring one control into sight.
- ``UIView/fittingHeight(margin:)`` counts a page as the room it has, not its length.

### Place something from code

``UIView/setBounds(_:named:)`` moves a control the document leaves to you, and
``UIView/bounds(named:at:)`` says where one is. Both take the name of a box, a stack, or a page too. On a
page, `setBounds` measures from the page's own corner, and `bounds` gives where it is on the screen now.

The city demo's [settings](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/settings.uix) use all of this in one window. The full rules are
in the format: [position](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#position-and-size), [boxes](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#boxes), [stacks](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#stacks),
[grids](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#grid), and [pages](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#scrolling-pages).
