# ``WindowFrame``

### A window in a loop

Without a ``WindowManager``, the game places the window, updates it, and draws it each frame:

@Snippet(path: "GettingStarted", slice: "loop")

With more than one window, give them to a manager and let it do this.

## Topics

### Creating a Frame

- ``init(view:title:maximumTitleLength:)``
- ``init(title:maximumTitleLength:theme:)``
- ``view``
- ``theme``

### Each Frame, Around a View

- ``place(at:)``
- ``updateWindow(in:)``
- ``Event``
- ``draw(in:)``
- ``drawRegion``
- ``drawBarBackground``
- ``drawBackground``
- ``drawPopup(in:)``
- ``drawTooltip(in:)``

### Each Frame, Around Your Own Content

- ``place(size:at:)``
- ``update(in:)``
- ``Action``
- ``content(in:)``

### The Title Bar

- ``title``
- ``showsCloseButton``
- ``showsMinimizeButton``
- ``toolbarItems``
- ``selectedToolbarIndex``
- ``isInFront``
- ``titleHeight``

### Editing the Title

- ``allowsTitleEditing``
- ``validateTitle``
- ``isEditingTitle``
- ``titleValidationMessage``
- ``cancelEdit()``

### Moving and Resizing

- ``workArea``
- ``staysInWorkArea``
- ``followPointer(in:)``
- ``beginDragging(at:within:)``
- ``drag(to:isHeld:windowSize:)``
- ``isDragging``
- ``isResizable``
- ``isResizing``
- ``gripSize``

### Menus

- ``showsMenuBar``
- ``menuBar``
- ``hasMenuBar``
- ``menuBarBounds(in:)``
- ``menuBarHeight``

### What's Where

- ``viewBounds(in:)``
- ``isCloseButton(at:in:)``
- ``isMinimizeButton(at:in:)``
- ``isResizeGrip(at:in:)``
- ``sidebarRowHeight``

### Testing

- ``snapshot(in:)``
