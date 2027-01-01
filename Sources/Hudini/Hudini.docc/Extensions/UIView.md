# ``UIView``

### A document's controls

Most views go in a window, and answer by name. This is the whole of a small one:

@Snippet(path: "GettingStarted", slice: "document")

@Snippet(path: "GettingStarted", slice: "setup")

<doc:Getting-Started> puts it in a loop, and <doc:Using-Controls> goes through the rest of what a view can hold.

## Topics

### Creating a View

- ``init(script:theme:resolveString:loadImage:loadFont:)``

### Each Frame

- ``update(at:)``
- ``Event``
- ``draw(at:drawRegion:)``
- ``drawPopup(at:)``
- ``drawTooltip(at:)``

### Changing What It Shows

- ``setText(_:named:)``
- ``text(named:)``
- ``setValue(_:named:)``
- ``value(named:)``
- ``setImage(_:named:)``
- ``setStyle(_:named:)``
- ``drawButton``

### Changing a Placed Scene

- ``setProperty(_:of:to:)``
- ``property(_:of:)``
- ``setRows(_:of:)``

### Controls With More to Them

- ``textField(named:)``
- ``textArea(named:)``
- ``list(named:)``

### Hiding, Disabling, and Choosing

- ``setHidden(_:named:)``
- ``isHidden(named:)``
- ``setDisabled(_:named:)``
- ``isDisabled(named:)``
- ``setSelected(_:named:)``
- ``isSelected(named:)``
- ``selectedTab``
- ``selectedPane``

### Pop-Up Lists

- ``setRows(_:named:)``
- ``rows(named:)``
- ``setPicked(_:named:)``
- ``picked(named:)``
- ``openPopup``
- ``popupArea``
- ``closePopup()``

### The Keyboard

- ``focus(named:)``
- ``focusedControl``
- ``focusedSlider``
- ``focusedCheckbox``
- ``focusedPopup``
- ``clearFocus()``
- ``tookInput``

### Size and Place

- ``windowSize``
- ``setWindowSize(_:)``
- ``fittingHeight(margin:)``
- ``panelOrigin(onScreen:x:)``
- ``setBounds(_:named:)``
- ``bounds(named:at:)``
- ``containsPoint(_:origin:)``

### Scrolling

- ``scrollOffset(named:)``
- ``setScrollOffset(_:named:)``
- ``scrollToTop(named:)``
- ``scrollIntoView(_:)``

### Look

- ``theme``
- ``reloadFonts(_:)``

### Finding What's Missing

- ``missingImages``
- ``missingFonts``
- ``missingStrings``

### Menus

- ``menus``

### Testing

- ``snapshot(at:)``
- ``pressButton(at:origin:)``
