# ``UIScript``

### Reading a document

Reading can throw, and says what's wrong and on which line. Attributes Hudini doesn't know are skipped and listed,
which catches a misspelled one:

@Snippet(path: "Troubleshooting", slice: "read")

A view brings the document to life. See ``UIView``.

## Topics

### Reading a Document

- ``init(contentsOf:appearance:)``
- ``init(data:appearance:loadScene:)``
- ``init(uisContentsOf:)``
- ``init(uisData:)``

### What's in It

- ``version``
- ``requiredFeatures``
- ``window``
- ``role``
- ``panelEdge``
- ``panelStyle``
- ``drawer``
- ``shell``
- ``controls``
- ``visuals``
- ``boxes``
- ``toolbarItems``
- ``titleField``
- ``tabs``
- ``sidebar``
- ``menus``
- ``statusItem``
- ``forms``
- ``stacks``
- ``scrolls``
- ``instances``
- ``repeaters``
- ``properties``
- ``containers``
- ``resources``
- ``styles``
- ``scrollBar``
- ``settings``

### Finding a Part

- ``control(named:)``
- ``visual(named:)``
- ``box(named:)``
- ``stack(named:)``
- ``scroll(named:)``
- ``instance(named:)``
- ``repeater(named:)``
- ``setting(named:)``
- ``style(for:)``

### Checking What Was Left Out

- ``ignoredAttributes``
- ``IgnoredAttribute``
- ``conversionNotes``
- ``ConversionNote``

### Kinds of Document

- ``Role``
- ``Window``
- ``Panel``
- ``PanelEdge``
- ``Drawer``
- ``Shell``
- ``TitleField``
- ``ToolbarItem``
- ``Tab``
- ``Sidebar``
- ``Pane``

### Controls

- ``Control``
- ``ControlType``
- ``ButtonState``
- ``Text``
- ``TextAlignment``
- ``TextOverflow``
- ``Visual``
- ``Form``

### Layout

- ``Frame``
- ``Size``
- ``EdgeOffsets``
- ``Box``
- ``Stack``
- ``Grid``
- ``Scroll``
- ``Instance``
- ``Repeater``
- ``Property``

### Styles

- ``readyMadeStyles``
- ``Style``
- ``StyleColors``
- ``StyleColor``
- ``ColorRole``
- ``StyleSize``
- ``SizeRole``
- ``Typeface``

### Menus

- ``Menu``
- ``MenuItem``
- ``Shortcut``
- ``StatusItem``

### Images, Text, and Fonts

- ``Resources``
- ``ImageResource``
- ``StringResource``
- ``FontResource``

### Settings From .uis Files

- ``Setting``

### What Hudini Supports

- ``supportedVersion``
- ``supportedFeatures``
- ``retiredFeatures``
- ``retiredElements``
