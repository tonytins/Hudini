# ``Hudini``

Windows, controls, and menus for games built with raylib-swift.

@Metadata {
    @PageImage(purpose: card, source: "demo-city", alt: "A city map with a budget window in front of it.")
}

## Overview

Hudini (HUD plus Houdini) draws a game's interface with raylib. You describe a window in a
short document, hand it to Hudini, and get back what the player did.

![A city game: a map under a palette of tools, a status bar, and a budget window in front that leads with what the city makes each month.](demo-city)

- **New to Hudini?** <doc:Getting-Started> takes you from an empty package to a window that answers.
- **Rather learn by making a game?** <doc:/tutorials/Hudini> goes from an empty folder to a
  lemonade stand with customers, a book, and a look of its own.
- **Building something?** The guides below go through controls, windows, looks, and more. Two are
  worth reading early: <doc:How-a-Frame-Works> and <doc:Designing-a-Good-Interface>.
- **Like to read code?** <doc:Sample-CityLimits-Style> is a full set of windows, and there are five
  more samples to run and take apart.
- **Looking for a type?** They're grouped at the end by what they're for.

### How it fits into your game

Your game stays in charge. It owns the loop, and each frame it calls `update` on the parts that
take input, handles the events they report, and calls `draw`. Hudini never opens the window or
loads your textures and fonts: the game supplies them, and unloads them.

A window or panel can come from a UIScript document, an XML file that lays out its controls.
``UIScript`` reads one, and ``UIView`` brings it to life. The parts also work on their own,
around whatever the game draws itself.

Types that draw or read input are on the main actor, as raylib-swift's functions are. The
documents, ``UIScript`` and ``Appearance``, aren't, so they can be read in the background.

### What it can look like

Without a look of your own, you get Hudini's: slate with an amber accent, or its light twin. The
rest is up to the game. These are all from Hudini's demo.

@Row {
    @Column {
        ![A menu of six demos in dark slate, with the first row outlined in amber.](demo-menu)

        Hudini's own look
    }
    @Column {
        ![A chat window over a control panel, in periwinkle blue with green buttons.](demo-sims)

        <doc:Sample-The-Sims-Style>
    }
    @Column {
        ![A desktop with a menu open from the bar along its top, and two windows.](demo-pearos)

        <doc:Sample-PearOS>
    }
}

The document format has a [specification](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md)
of its own, with every element, attribute, and rule.

## Topics

### Start Here

- <doc:Getting-Started>
- <doc:/tutorials/Hudini>
- <doc:How-a-Frame-Works>
- <doc:Which-Parts-to-Use>

### Sample Code

- <doc:Sample-Lemonade-Stand>
- <doc:Sample-CityLimits-Style>
- <doc:Sample-The-Sims-Style>
- <doc:Sample-PearOS>
- <doc:Sample-Opal>
- <doc:Sample-Departure-Board>

### Writing Documents

- <doc:Using-Controls>
- <doc:Asking-With-Forms>
- <doc:Laying-Things-Out>
- <doc:Reusing-Parts-With-Scenes>
- <doc:Panels-Tabs-and-Panes>

### Working With Windows

- <doc:Managing-Windows>
- <doc:Taking-the-Whole-Screen>
- <doc:Adding-a-Drawer>
- <doc:Menus-and-Status-Items>

### Choosing a Look

- <doc:Designing-a-Good-Interface>
- <doc:Themes-and-Appearances>
- <doc:Using-Fonts>

### Making It Work for Everyone

- <doc:Working-Without-a-Mouse>
- <doc:Making-Text-Larger>

### Going Further

- <doc:Drawing-Your-Own-Parts>
- <doc:Reading-UIS-Files>
- <doc:Testing-With-Snapshots>
- <doc:When-Something-Goes-Wrong>

### Essential Types

- ``UIScript``
- ``UIView``
- ``WindowFrame``
- ``WindowManager``

### Themes and Fonts

- ``InterfaceTheme``
- ``Appearance``
- ``BuiltInFont``
- ``InterfaceScale``

### Menus

- ``MenuBar``

### Questions and Notices

- ``ConfirmPanel``
- ``NoticePanel``

### Controls on Their Own

- ``TextField``
- ``TextArea``
- ``TextList``
- ``PopupRow``
- ``PropertyValue``
- ``SceneRow``
- ``ButtonRow``
- ``IconToolbar``

### Laying Out Your Own Content

- ``FormLayout``
- ``FormLayoutControl``
- ``Container``
- ``ContainerItem``
- ``ContainerLayout``
- ``ContentPlacement``
- ``TextWrapper``

### The Game World

- ``ViewportCamera``

### Checking and Errors

- ``UIScriptError``
- ``WindowSnapshot``
- ``ControlSnapshot``

### Old Names

- ``UIScriptView``
