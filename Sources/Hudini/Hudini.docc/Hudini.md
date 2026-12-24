# ``Hudini``

Windows, controls, and menus for games built with raylib-swift.

## Overview

Hudini (HUD plus Houdini) draws a game's interface with raylib. A window or panel
can come from a UIScript document, an XML file that lays out its controls, which
``UIScript`` reads and ``UIView`` brings to life. Hudini's components also work on
their own, around content the game draws itself.

The game owns the loop. Each frame it calls `update` on the components that take
input, then `draw`, and handles the events they report. Hudini never opens the
window or loads a texture or font itself: the game supplies them and unloads them.

Types that draw or read input are main-actor isolated, as raylib-swift's functions
are. The document model, ``UIScript`` and ``Appearance``, isn't, so documents can be
read off the main actor.

The format's details, and which parts of the UIScript spec Hudini reads, are in
`docs/UISCRIPT.md` in the repository.

## Topics

### Documents

- ``UIScript``
- ``UIView``
- ``Appearance``
- ``UIScriptError``

### Windows

- ``WindowFrame``
- ``WindowManager``
- ``NoticePanel``
- ``ConfirmPanel``

### Menus

- ``MenuBar``
- ``UIScript/Menu``
- ``UIScript/MenuItem``
- ``UIScript/Shortcut``
- ``MenuBar/StatusItem``
- ``UIScript/StatusItem``

### Controls

- ``TextField``
- ``TextArea``
- ``TextList``
- ``ButtonRow``
- ``IconToolbar``
- ``PopupRow``

### Layout

- ``Container``
- ``ContainerItem``
- ``ContainerLayout``
- ``ContentPlacement``
- ``UIScript/Stack``
- ``UIScript/Scroll``
- ``UIScript/Box``
- ``UIScript/Grid``
- ``UIScript/Tab``
- ``UIScript/Pane``
- ``UIScript/Form``
- ``FormLayout``
- ``FormLayoutControl``
- ``TextWrapper``

### Snapshots

- ``ControlSnapshot``
- ``WindowSnapshot``

### Look

- ``InterfaceTheme``
- ``BuiltInFont``
- ``Appearance/Theme``
- ``InterfaceScale``

### World View

- ``ViewportCamera``
