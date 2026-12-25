# ``InterfaceTheme``

### Changing a color

Start from Hudini's look and change what you need:

@Snippet(path: "Themes", slice: "code")

For more than a color or two, write an ``Appearance``. A theme can change at any time, and nothing is rebuilt:

@Snippet(path: "Themes", slice: "change")

## Topics

### Hudini's Looks

- ``standard``
- ``standardLight``

### Making Your Own

- ``init(accent:accentText:page:inputBackground:closeButton:closeMark:minimizeButton:minimizeMark:overlay:error:good:panel:panelBottom:border:text:secondaryText:titleBar:titleBarBottom:titleText:backTitleBar:backTitleText:windowShadow:chosenTab:chosenTabText:selectedItem:selectedItemText:menuHighlight:menuHighlightedText:menuShadow:font:monospaceFont:titleFont:fontSpacing:textSizes:cornerRadius:isDark:)``
- ``withAppearance(_:mode:loadFont:)``
- ``withFonts(from:loadFont:)``
- ``isDark``

### Surfaces

- ``panel``
- ``panelBottom``
- ``page``
- ``inputBackground``
- ``border``
- ``overlay``
- ``windowShadow``

### Text

- ``text``
- ``secondaryText``

### What's Chosen

- ``accent``
- ``accentText``
- ``selectedItem``
- ``selectedItemText``
- ``chosenTab``
- ``chosenTabText``

### Good News and Bad

- ``good``
- ``error``

### Title Bars

- ``titleBar``
- ``titleBarBottom``
- ``titleText``
- ``backTitleBar``
- ``backTitleText``
- ``closeButton``
- ``closeMark``
- ``minimizeButton``
- ``minimizeMark``

### Menus

- ``menuHighlight``
- ``menuHighlightedText``
- ``menuShadow``

### Fonts and Sizes

- ``font``
- ``titleFont``
- ``monospaceFont``
- ``fontSpacing``
- ``textSizes``
- ``TextSizes``

### Corners

- ``cornerRadius``
- ``cornerRadius(for:)``

### Drawing in the Same Style

- ``drawText(_:x:y:size:color:)``
- ``fillRectangle(_:_:)``
- ``outlineRectangle(_:_:thickness:)``
- ``fillTitleBar(_:isInFront:)``

### Measuring Text

- ``textWidth(of:size:)``
- ``wrappedLines(for:size:maximumWidth:)``
- ``fitted(_:size:in:)``

### Depot's Looks

- ``depot``
- ``depotLight``
