# Which Parts to Use

Choose between a document and code, and between a window, a panel, and a single control.

## Overview

Start with a document. It keeps the layout out of your code, so moving a button means changing a number
in one file, and your code only deals with what the button means.

| You want | Use |
| --- | --- |
| A window the player can move | A document with a `<Window>`, in a ``WindowFrame`` |
| Several of them | The same, in a ``WindowManager`` |
| A main menu, a desktop, or panels all around the screen | A document with a `<Shell>`, in a ``WindowManager``. See <doc:Taking-the-Whole-Screen>. |
| A panel that slides in from the side, and goes away again | A document with a `<Drawer>`, in a ``WindowManager``. See <doc:Adding-a-Drawer>. |
| A bar along the screen's edge | A document with a `<Panel>`, in a ``UIView``. See <doc:Panels-Tabs-and-Panes>. |
| The same part in several places, or once for each thing in a list | A document with a `<Scene>`, placed by another. See <doc:Reusing-Parts-With-Scenes>. |
| A menu bar | ``MenuBar``. See <doc:Menus-and-Status-Items>. |
| To ask yes or no | A document with a ``WindowManager`` sheet, or ``ConfirmPanel`` when you have neither |
| To say something once | ``NoticePanel`` |
| A form whose fields aren't known until the game runs | Controls made in code, laid out by ``FormLayout`` |
| One control inside something you draw | ``TextField``, ``TextArea``, ``TextList``, or ``ButtonRow`` |
| To move around a map | ``ViewportCamera`` |

### Build a form in code

Every control works without a document. That suits something small, or a layout your game works out
while it runs, such as a row for each player:

![A window titled Players with three labeled fields. The last is empty, and says: Empty seat.](in-code)

@Snippet(path: "InCode", slice: "setup")

Then each frame, place the parts, update them, and draw them yourself:

@Snippet(path: "InCode", slice: "frame")

A frame made without a view does less for you: ``WindowFrame/followPointer(in:)`` drags it and
``WindowFrame/update(in:)`` reads its buttons, but the contents, Tab, and the default button are
yours to handle. If you find yourself writing those, a document is the shorter way.

### Put your own type in a form

``FormLayout`` places anything that adopts ``FormLayoutControl``, so a control of your own can sit
between Hudini's.
