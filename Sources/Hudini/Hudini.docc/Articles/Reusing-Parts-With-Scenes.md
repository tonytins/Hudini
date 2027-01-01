# Reusing Parts With Scenes

Write a part of an interface once, and place it as many times as you need.

@Metadata {
    @PageImage(purpose: card, source: "scenes", alt: "A window with a card for each hero in a party.")
}

## Overview

A card for each hero, a row for each saved game, the same panel in two windows: an interface repeats itself. Written out,
every copy has to be changed by hand, and a list can only be as long as the copies you made. A scene is the part on its
own, in a document that other documents place.

![A window titled The Party: a leader's card with an amber edge, and two more cards under it.](scenes)

### Write the part

A document with a `<Scene>` in place of a `<Window>` has a size, and no place on the screen. This is `hero.uix`:

```xml
<UIScript version="1">
  <Scene width="316" height="52"/>

  <Property name="name" sets="name.text"/>
  <Property name="job" sets="job.text"/>
  <Property name="health" sets="health.value"/>
  <Property name="look" sets="card.style"/>
  <Property name="canHeal" sets="heal.enabled"/>

  <Box name="card" x="0" y="0" width="316" height="52"
       edgeOffsetLeft="0" edgeOffsetRight="0"/>
  <Text name="name" x="12" y="9" width="112" height="16" style="value"/>
  <Text name="job" x="12" y="28" width="112" height="14" style="dim"/>
  <ProgressBar name="health" x="128" y="21" width="96" height="10"
               maxValue="100" style="good"
               edgeOffsetLeft="128" edgeOffsetRight="92"/>
  <Button name="heal" x="236" y="12" width="68" height="28" text="Heal"
          edgeOffsetRight="12"/>
</UIScript>
```

A scene is private. What places it can't reach the controls inside, only the properties it declares. Each `<Property>` has
a name of your choosing, and `sets` says what it changes: a control, a dot, and one of `text`, `image`, `style`, `value`,
`shown`, `enabled`, `selected`, or `rows`. You can then rearrange the card without breaking what uses it.

### Place it

An `<Instance>` places a scene by its file. `party.uix` has one card of its own, and one for each hero in a list:

```xml
<UIScript version="1">
  <Window width="340" height="312"/>
  <Style name="lead" borderColor="accent"/>

  <Instance name="leader" scene="hero.uix" x="12" y="12">
    <Set property="job" value="Leader"/>
    <Set property="look" value="lead"/>
  </Instance>

  <Scroll name="page" x="0" y="76" width="339" height="180">
    <VStack name="rows" x="12" y="0" width="316"
            edgeOffsetLeft="12" edgeOffsetRight="12">
      <Instance name="party" scene="hero.uix" repeats="true"/>
    </VStack>
  </Scroll>
  <Button name="recruit" x="240" y="270" width="88" height="28"
          text="Recruit"/>
</UIScript>
```

- A `<Set>` gives a property its value in the document. The leader's job and amber edge never change, so they're there.
- A style is named as the document that sets it knows it. `lead` is the window's, and the card has never heard of it.
- Every instance also has `shown` and `enabled`, without its scene saying so.

Read the document as you would any other. Scenes are found from the folder of the document that places them:

@Snippet(path: "Scenes", slice: "read")

### Give it what your game knows

The game has its own idea of a hero, and nothing in it is about the interface:

@Snippet(path: "Scenes", slice: "game")

``UIView/setProperty(_:of:to:)`` changes one that's placed, and ``UIView/setRows(_:of:)`` says which rows a repeated one
has:

@Snippet(path: "Scenes", slice: "fill")

Give it the whole list each time, as it is now. Hudini works out what came, went, or moved. You can do it every frame, or
when something changes.

- **Name a row for what it is**, such as a hero's `id`, and never for its place in the list. A row keeps the keyboard,
  and what's typed in it, as long as its name stays the same.
- Two rows can't have one name, and a name can't be empty or have a `/`.
- A value a row leaves out stays as it was.
- Both return `false`, and change nothing, when a name or a value doesn't fit. Check that while you work: a misspelled
  property does nothing else to tell you.

### Know which one was pressed

What's in an instance has the instance's name in front, and what's in a row has the row's too:

@Snippet(path: "Scenes", slice: "press")

![The same window, with everyone healed and a third card in the list.](scenes-recruit)

Everyone is healed here, and Otto has joined. Nothing in the document had to make room for him.

``UIView/focus(named:)``, ``UIView/setHidden(_:named:)``, ``UIView/setDisabled(_:named:)``, and ``UIView/bounds(named:at:)``
take an instance's name or a row's, such as `party/finn`, for all of it at once.

### Put a scene in a scene

A scene can place others, up to 16 deep. To let a value through, name the inner one's property, such as
`sets="badge.title"`. One that ends in `rows` lets a row have rows of its own.
<doc:Sample-Departure-Board> does that for the towns a train stops at.

### Read them from somewhere else

A document that isn't a file has no folder to look in, so say where its scenes are. Without this, one with an instance is
refused:

@Snippet(path: "Scenes", slice: "packed")

### Know what it doesn't do

- **It keeps its height.** A card doesn't grow when its words wrap, so leave room for the longest, or give the instance a
  `height`.
- **A list's items and a pop-up's rows aren't properties.** A list can often be rows of a scene instead. A pop-up that
  needs filling belongs in the document that places the scene.
- **Every row is laid out**, in view or not. A hundred is fine. For thousands, use a `<List>`.
- **A scene can't extend another.** Share what they have in common by placing it in both.
- **Rows that move can catch a click.** If a press moves its row, another is under the pointer for the next press. The
  departure board waits a few seconds before it moves one.

The full rules are in the format: [scenes](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#scene), [instances](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#instances),
[properties](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#properties), and [repeating](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#repeating).
