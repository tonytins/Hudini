# Taking the Whole Screen

Make a main menu, a desktop, or a game's own panels from one document that sits behind every window.

@Metadata {
    @PageImage(purpose: card, source: "shell-menu", alt: "A main menu down the left of a town, with an About window over it.")
}

## Overview

A main menu isn't a window: nobody drags it or closes it. Write `<Shell>` in place of `<Window>`, and the document
takes the whole screen, with no frame. Your windows open over it, as they do over the Finder on a Mac.

![The name Bridgeport over New Town, About, and Quit, and an About window in front.](shell-menu)

```xml
<UIScript version="1">
  <Shell width="640" height="400" minWidth="480" minHeight="300"
         modal="true"/>
  <Style name="name" font="title" fontSize="40"/>
  <Style name="choice" backgroundColor="#00000000"
         borderColor="#00000000" fontSize="title"/>

  <Form name="menu" cancel="quit">
    <VStack name="items" x="48" y="103" width="240" spacing="4"
            centerOffsetY="0">
      <Text name="title" height="58" style="name" text="Bridgeport"/>
      <Button name="play" height="32" style="choice" alignment="left"
              text="New Town"/>
      <Button name="about" height="32" style="choice" alignment="left"
              text="About"/>
      <Button name="quit" height="32" style="choice" alignment="left"
              text="Quit"/>
    </VStack>
  </Form>
  <Text name="version" x="464" y="372" width="160" height="16"
        alignment="right" edgeOffsetRight="16" edgeOffsetBottom="12"
        text="Version 1.0"/>
</UIScript>
```

The menu stays in the middle of the screen's height, and the version in its corner, whatever size the screen is.
<doc:Laying-Things-Out> has more on both. Without a `style` on the shell, what your game draws shows behind it.

### Show it

A ``WindowManager`` keeps one shell under its windows. Put it in a ``WindowFrame``, as you would a window, and give
it a handler:

@Snippet(path: "Shells", slice: "menu")

A window doesn't change to open over one:

@Snippet(path: "Shells", slice: "window")

Clicks and keys go to a window first, and the shell gets what's left. While a modal window is open, the shell waits.

### Say whether the game waits

`modal="true"` is for a screen with no game under it, such as a main menu. Every click is the shell's, Tab works at
once, and a form's `default` and `cancel` buttons answer Enter and Escape.

Leave it out when there's a game to play behind. The shell then takes only the clicks on what it shows, and the keys
stay the game's until the player picks a control. This one is a bar along the bottom:

![A town of small houses by a river, over a bar that counts five homes.](shell-hud)

```xml
<UIScript version="1">
  <Shell width="640" height="400"/>
  <Style name="bar" backgroundColor="panel" borderColor="border"/>

  <Box name="bar" x="0" y="360" width="640" height="40" style="bar"
       edgeOffsetLeft="0" edgeOffsetRight="0" edgeOffsetBottom="0"/>
  <Text name="homes" x="16" y="370" width="200" height="20"
        style="heading" edgeOffsetBottom="10" text="No homes yet"/>
  <Button name="menu" x="528" y="366" width="96" height="28" text="Menu"
          edgeOffsetRight="16" edgeOffsetBottom="6"/>
</UIScript>
```

A button on it goes back to the menu, which takes its place:

@Snippet(path: "Shells", slice: "hud")

Ask ``WindowManager/contains(_:)`` before the update. It covers the shell as well as the windows, so a click on the
bar doesn't build a house under it:

@Snippet(path: "Shells", slice: "loop")

``WindowManager/hasModal`` is still only about windows, so it's `false` on a main menu.

### Leave one

The player can't close a shell, so a modal one needs a button that leaves. Showing another shell takes its place, and
the old one keeps its text and choices for next time. ``WindowManager/closeShell()`` takes it away and leaves the
windows.

If the way out ends your loop, finish the frame first. Otherwise the same click or key counts in whatever comes next.

### Give it tabs, a sidebar, or menus

A shell takes what a window's title bar and side do. Toolbar items and menus share a bar along the top, which it
only has when there's something to put in it, and a sidebar goes down the left. <doc:Panels-Tabs-and-Panes> and
<doc:Menus-and-Status-Items> have the elements.

The manager keeps windows clear of both. Set ``WindowManager/workArea`` only for bars you draw yourself.

The bar has the theme's title bar colors. For a look of your own, such as a gloss, draw its background and
Hudini puts the menus and toolbar items over it:

```swift
desktop.drawBarBackground = { bar in
    DrawRectangleRec(bar, .rayWhite)
    let line = Rectangle(
        x: bar.x, y: bar.y + bar.height - 1, width: bar.width, height: 1
    )
    DrawRectangleRec(line, .lightGray)
}
```

### Share its menu bar

With ``WindowManager/showsMenusInWindows`` off, the front window's menus join the shell's bar, and an item reports to
the window it came from. That makes a desktop:

```swift
windows.windowMenusPosition = .before(menuNamed: "window")
windows.showShell(desktop) { event in
    // Only the desktop's own menus and status items.
}
desktop.menuBar?.statusItems = [.init(name: "clock", title: "12:00")]
```

- Add to the shell's own menus through ``WindowManager/shellMenus``, such as a list of open windows.
- Check or disable an item on the ``WindowFrame/menuBar`` of the frame it came from, and the shared bar shows it.

<doc:Sample-PearOS> is a whole desktop made this way.

### Bring it in

``WindowManager/shellOffset`` moves the shell without its windows, and ``WindowManager/shellTakesInput`` keeps it
from being clicked on the way:

```swift
windows.shellOffset = Vector2(x: -400 * left, y: 0) // left goes 1 to 0.
windows.shellTakesInput = left == 0
```

If you draw your windows yourself, call ``WindowManager/drawShell()`` before them and
``WindowManager/drawShellMenus()`` after.

### Use a file from The Sims Online

Some `.uis` files filled the screen, though none say so. Any document can be a shell, and `modal` says what it can't:

```swift
windows.showShell(credits, modal: true) { event in … }
```

For a strip along one edge, a `<Panel>` is simpler: see <doc:Panels-Tabs-and-Panes>. The format has every rule for
[shells](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#shell).
