# Adding a Drawer

Slide a tall panel in from the side of the screen while the game goes on beside it.

@Metadata {
    @PageImage(purpose: card, source: "drawer-goals", alt: "A drawer of goals down the left of an orchard.")
}

## Overview

Some things are worth a look but not worth stopping for: goals, a friends list, or who's waiting. Write `<Drawer>` in
place of `<Window>`, and say which side it comes from:

![An orchard with seven trees, and a drawer on its left that counts them toward two goals.](drawer-goals)

```xml
<UIScript version="1">
  <Drawer width="230" height="400" minWidth="200" minHeight="160"
          edge="left"/>

  <Text name="title" x="16" y="16" width="198" height="24"
        style="heading" text="The Orchard"/>
  <Scroll name="page" x="0" y="48" width="230" height="352"
          edgeOffsetTop="48" edgeOffsetBottom="0">
    <Box name="shadeBox" around="shade" padding="10"/>
    <Box name="ciderBox" around="cider" padding="10"/>
    <VStack name="goals" x="26" y="12" width="178" spacing="30">
      <VStack name="shade">
        <Text name="shadeName" style="value" text="Some shade"/>
        <Text name="shadeCount" style="dim" text="0 of 5 trees"/>
        <ProgressBar name="shadeBar" height="6" maxValue="5"/>
      </VStack>
      <VStack name="cider">
        <Text name="ciderName" style="value" text="Cider season"/>
        <Text name="ciderCount" style="dim" text="0 of 20 trees"/>
        <ProgressBar name="ciderBar" height="6" maxValue="20"/>
      </VStack>
    </VStack>
  </Scroll>
</UIScript>
```

It keeps its width, and is as tall as the room it has. Use the edge offsets in <doc:Laying-Things-Out>, or a `<Scroll>`,
so it still works in a short one.

### Open and close it

A ``WindowManager`` runs one drawer at a time, over the game and under every window. Put it in a ``WindowFrame``, as you
would a window. Its events are a window's too:

@Snippet(path: "Drawers", slice: "open")

The player asks to close it with the handle on its outer side, or with Escape. Both report `closeRequested`, and
``WindowManager/closeDrawer()`` slides it out. Opening a second drawer slides the first one out for you.

If you take the handle away with ``WindowFrame/showsCloseButton``, Escape goes back to the game, so put a button on the
drawer that closes it.

### Keep the game going

Clicks on the drawer and its handle are its own, and the rest are the game's. Ask ``WindowManager/contains(_:)`` before
the update, as you do for windows:

@Snippet(path: "Drawers", slice: "loop")

A drawer never pauses anything. If yours is a pause menu, stop your own clock while ``WindowManager/drawer`` isn't `nil`.

Keys go to the front window first, if there's one. That includes Escape, so check ``WindowManager/tookInput`` and close
the drawer yourself when nobody else wanted it:

@Snippet(path: "Drawers", slice: "keys")

Tab stays the game's until the player clicks a control on the drawer. From there it reaches the drawer's tabs too, and
Left and Right switch them.

### Open one for the player

A drawer can open by itself, such as when the city earns something. Its controls answer only once it has arrived, so a
click meant for the game doesn't press a button that slid under it. It's still an interruption: wait until the player
isn't dragging, typing, or answering a window.

### Give it tabs

Tabs and toolbar items work as they do in a window. The items share a bar across the drawer's top evenly, and switch
the tabs by themselves:

![The same orchard with a drawer on its right, whose first tab lists three pickers.](drawer-pickers)

```xml
<UIScript version="1">
  <Drawer width="230" height="400" edge="right"/>

  <ToolbarItem name="hereItem" title="Here" tab="here"/>
  <ToolbarItem name="lookingItem" title="Looking" tab="looking"/>

  <Tab name="here">
    <List name="pickers" x="12" y="12" width="206" height="376"
          selectable="true" edgeOffsetTop="12" edgeOffsetBottom="12"/>
  </Tab>
  <Tab name="looking">
    <Text name="nobody" x="12" y="12" width="206" height="16"
          text="Nobody wants a job today."/>
  </Tab>
</UIScript>
```

<doc:Panels-Tabs-and-Panes> has the rest. A drawer has no title, sidebar, or menus, and its form takes no `default` or
`cancel` button.

### Move things out of its way

``WindowManager/drawerBounds`` is what the drawer covers right now. Whatever you place by it slides along with it:

@Snippet(path: "Drawers", slice: "aside")

``WindowManager/drawerProgress`` goes from 0 to 1 as it comes in. Wait for 1 to start something of your own, such as a
sound when it lands.

The drawer stays inside ``WindowManager/workArea``, so leave out your own bars there.

### Give it a look

A `style` on `<Drawer>` sets its background and the line beside the game. To paint your own behind the controls, set
``WindowFrame/drawBackground``. It stays still while a page on the drawer scrolls:

```swift
goals.drawBackground = { bounds in
    DrawRectangleGradientV(
        Int(bounds.x), Int(bounds.y), Int(bounds.width), Int(bounds.height),
        .skyBlue, .rayWhite
    )
}
```

### Turn the slide off

It takes ``WindowManager/drawerSlideTime``, which is 0.2 seconds. Set it to 0 for a player who doesn't want motion, and
drawers come and go at once.

<doc:Sample-CityLimits-Style> has two: milestones over a skyline, and one with three tabs. <doc:Sample-Lemonade-Stand> has a
pause menu. The format has every rule for
[drawers](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#drawer).
