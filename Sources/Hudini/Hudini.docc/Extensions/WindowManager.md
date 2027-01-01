# ``WindowManager``

### Opening windows

Each window opens with a handler of its own:

@Snippet(path: "Windows", slice: "open")

A question over one of them is a sheet, which only its parent waits for:

@Snippet(path: "Windows", slice: "sheet")

Each frame, call `update()` before drawing the world and `draw()` after it. <doc:Managing-Windows> has the rest,
and <doc:Taking-the-Whole-Screen> what goes under them.

## Topics

### Creating a Manager

- ``init()``

### Opening and Closing

- ``open(_:at:modal:dimsBehind:handler:)``
- ``Handler``
- ``close(_:)``
- ``isOpen(_:)``

### A Shell Under the Windows

- ``showShell(_:modal:handler:)``
- ``closeShell()``
- ``shell``
- ``isShellModal``
- ``shellMenus``
- ``windowMenusPosition``
- ``shellOffset``
- ``shellTakesInput``
- ``drawShell()``
- ``drawShellMenus()``

### A Drawer at the Side

- ``openDrawer(_:handler:)``
- ``closeDrawer()``
- ``drawer``
- ``drawerProgress``
- ``drawerBounds``
- ``drawerSlideTime``
- ``drawDrawer()``

### Sheets

- ``open(_:over:handler:)``
- ``sheet(of:)``
- ``parent(of:)``

### Each Frame

- ``update()``
- ``Event``
- ``draw()``
- ``drawTooltip()``

### Order

- ``windows``
- ``frontWindow``
- ``bringToFront(_:)``
- ``center(_:)``
- ``window(at:)``

### Minimizing

- ``minimize(_:)``
- ``restore(_:)``
- ``isMinimized(_:)``
- ``minimizedWindows``

### Sharing the Screen With the Game

- ``workArea``
- ``keepsWindowsInWorkArea``
- ``bounds(of:)``
- ``contains(_:)``
- ``hasModal``
- ``tookInput``
- ``hasOpenPopup``

### Menus

- ``showsMenusInWindows``
- ``pressMenuItem(named:)``

### Testing

- ``snapshot()``
- ``shellSnapshot()``
- ``drawerSnapshot()``
