# ``WindowManager``

## Topics

### Creating a Manager

- ``init()``

### Opening and Closing

- ``open(_:at:modal:dimsBehind:handler:)``
- ``Handler``
- ``close(_:)``
- ``isOpen(_:)``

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
- ``window(at:)``

### Minimizing

- ``minimize(_:)``
- ``restore(_:)``
- ``isMinimized(_:)``
- ``minimizedWindows``

### Sharing the Screen With the Game

- ``workArea``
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
