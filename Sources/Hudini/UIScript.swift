import Foundation
import Raylib

/// A loaded Hudini interface document.
///
/// UIScript documents describe presentation. The host game remains responsible
/// for control state, actions, and resolving image and localized-string data.
/// Hudini keeps the UIScript Extended format's spec, in `docs/uiscript/UIX.md`, and
/// reads all of it but submenus. See <doc:Using-Controls> for how a game uses it, and
/// `docs/uiscript/UIS.md` for the original `.uis` format Hudini also reads.
public struct UIScript: Sendable {
    /// The newest document version this reader understands.
    public static let supportedVersion = 1

    /// The named features this reader understands in a document's `requires` list.
    public static let supportedFeatures: Set<String> = []

    /// `requires` names that are accepted and mean nothing.
    ///
    /// Menus, sidebars, shelves, and panes were modules with these names until
    /// 2026-11-20, when they became ordinary elements. Documents written before
    /// still name them, so they read as before. Shelves are no longer part of the
    /// format, so a `<Shelf>` still refuses the document.
    public static let retiredFeatures: Set<String> = ["menus", "sidebar", "shelf", "panes"]

    /// Elements that were part of UIScript and were removed on 2026-12-10: `Shelf`, which only
    /// VentureOS read, and `Item`, which a grid held before it held controls. A document with one
    /// is refused as an unknown element, whose message says so.
    public static let retiredElements: Set<String> = ["Shelf", "Item"]

    /// The document's format version.
    public let version: Int

    /// The features the document says a reader must understand.
    public let requiredFeatures: [String]

    /// Window-level size settings. For a scene, a panel, a drawer, or a shell, these are its size and smallest
    /// size. A status item's document has no window, so its size is zero.
    public let window: Window

    /// What the document is on the screen, which its root element says: a window, a panel, and so on, or a
    /// ``Role/scene``, which has no place of its own there.
    ///
    /// ``panelEdge``, ``drawer``, ``shell``, and ``statusItem`` give one kind's part of it.
    public let role: Role

    /// Named image and localized-string references.
    public internal(set) var resources: Resources

    /// Named styles referenced by controls.
    public let styles: [String: Style]

    /// Named decorative visuals drawn independently of controls.
    public let visuals: [Visual]

    /// The boxes behind everything else, in document order, which is the order they're drawn in.
    public let boxes: [Box]

    /// The controls in document order.
    public let controls: [Control]

    /// The buttons the document puts on its window's title bar, in document order, which runs
    /// from left to right. A view alone doesn't draw them: a ``WindowFrame`` made with the view does.
    public let toolbarItems: [ToolbarItem]

    /// The editable title the document gives its window's title bar, if any. A view alone doesn't
    /// draw it: a ``WindowFrame`` made with the view does.
    public let titleField: TitleField?

    /// The sets of controls and visuals the document's toolbar items switch, in document order.
    /// The first starts selected. A control or visual in no tab shows on every tab.
    public let tabs: [Tab]

    /// The document's forms, in document order, each a set of controls submitted together.
    public let forms: [Form]

    /// The document's stacks, in document order, each a row or column that places what it holds. A
    /// stack comes before the stacks inside it.
    public let stacks: [Stack]

    /// The document's scrolling pages, in document order.
    public let scrolls: [Scroll]

    /// The scenes placed in the document, in document order, with those inside them after each.
    ///
    /// What's in them is in ``controls``, ``visuals``, and the rest too, under names that begin with the
    /// instance's, such as `mail/icon`.
    public let instances: [Instance]

    /// The instances that repeat, in document order, with those inside instances after each. Their rows are in
    /// ``instances``, once a game gives them any.
    public let repeaters: [Repeater]

    // The documents it came from, for putting it together again with other rows, when something in it repeats.
    var source: SceneSource?

    /// What a scene lets whoever places it change, in document order. Only a scene has any.
    public internal(set) var properties: [Property] = []

    // The properties as they're written, which are found once the instances they may name have been read.
    let propertyDeclarations: [PropertyDeclaration]

    // How things in the instances start, by name.
    let initialStates: [String: InitialState]

    /// The sidebar the document gives its window, or `nil` when it has none. A view alone doesn't
    /// draw it.
    public let sidebar: Sidebar?

    /// The menus the document puts in a global menu bar, in document order. A view doesn't draw
    /// them: a host shows them in a ``MenuBar`` while the document's window is in focus.
    public let menus: [Menu]

    /// Every `SetControlProperties` entry in a `.uis` file, keyed by lowercased name.
    ///
    /// Game code reads these by name. Use ``setting(named:)`` to look one up. This is always
    /// empty for XML documents.
    public let settings: [String: Setting]

    /// Attributes this reader did not recognize and ignored.
    ///
    /// Newer documents may add optional attributes, so these are not errors. A
    /// misspelled attribute also lands here, so hosts may want to log them.
    public let ignoredAttributes: [IgnoredAttribute]

    /// The art the document's lists, text areas, and scrolling pages draw their scroll bars with,
    /// from the appearance it was read with, or `nil` for the theme's classic bar. Only a document
    /// with one of them takes one.
    public let scrollBar: Appearance.ScrollBar?

    /// What a `.uis` file held that the model could not represent faithfully.
    ///
    /// This is always empty for an XML document that places no `.uis` file, since XML fails instead. Game code
    /// interprets much of a `.uis` file, so a real file normally has notes.
    public let conversionNotes: [ConversionNote]

    // Where each thing the document places is, by name, so finding one doesn't search the document. No two
    // share a name: validation refuses that.
    enum Place {
        case control(Int), visual(Int), box(Int), stack(Int), scroll(Int), instance(Int)
    }
    let places: [String: Place]

    /// Parses and validates a UIScript XML document.
    ///
    /// With an `appearance`, the document's `style` and `image` references that it doesn't define
    /// itself resolve against the appearance, and a document with a list or text area takes the
    /// appearance's scroll bar. A name the document defines replaces the appearance's of that name,
    /// whole, including the images a scroll bar names. Only what the document uses is copied in, so
    /// ``resources`` and ``styles`` hold the document's own and those.
    ///
    /// - Parameters:
    ///   - data: The document, in UTF-8.
    ///   - appearance: The shared images, styles, fonts, and scroll bar art the document may use, or
    ///     `nil` for none. The scenes it places use the same one.
    ///   - loadScene: Gives the data of a scene an `<Instance>` places, by its path from this document, with
    ///     `/` between folders. It's called once for each scene, and what it throws is reported. Without it, a
    ///     document with an instance is refused. A path that ends in `.uis` is read as one of Maxis' files.
    /// - Throws: ``UIScriptError`` when the document is malformed, uses something Hudini doesn't
    ///   read, or breaks one of the format's rules, or when a scene in it does.
    public init(data: Data, appearance: Appearance? = nil, loadScene: ((String) throws -> Data)? = nil) throws {
        self = try SceneReader.read(data, appearance: appearance, loadScene: loadScene)
    }

    /// Loads and validates a UIScript XML document from a file, with the scenes it places, whose paths are from
    /// the file's folder.
    ///
    /// - Parameters:
    ///   - url: The document's file URL.
    ///   - appearance: The shared images, styles, fonts, and scroll bar art the document may use, as
    ///     ``init(data:appearance:loadScene:)`` describes, or `nil` for none.
    /// - Throws: An error reading the file, or ``UIScriptError`` for the document.
    public init(contentsOf url: URL, appearance: Appearance? = nil) throws {
        let folder = url.deletingLastPathComponent()
        try self.init(data: Data(contentsOf: url), appearance: appearance) { path in
            try Data(contentsOf: folder.appendingPathComponent(path))
        }
    }

    /// Reads a Maxis `.uis` file.
    ///
    /// Only broken syntax throws. See `conversionNotes` and `ignoredAttributes`
    /// for what the model could not represent.
    public init(uisData data: Data) throws {
        let document = try UISReader.read(data)
        try document.validate()
        self = document
    }

    /// Reads a Maxis `.uis` file from a file URL.
    public init(uisContentsOf url: URL) throws {
        try self.init(uisData: Data(contentsOf: url))
    }

    init(
        version: Int,
        requiredFeatures: [String],
        window: Window,
        role: Role = .window,
        resources: Resources,
        styles: [String: Style],
        visuals: [Visual],
        boxes: [Box] = [],
        controls: [Control],
        toolbarItems: [ToolbarItem] = [],
        titleField: TitleField? = nil,
        tabs: [Tab] = [],
        forms: [Form] = [],
        stacks: [Stack] = [],
        scrolls: [Scroll] = [],
        instances: [Instance] = [],
        repeaters: [Repeater] = [],
        propertyDeclarations: [PropertyDeclaration] = [],
        initialStates: [String: InitialState] = [:],
        sidebar: Sidebar? = nil,
        menus: [Menu] = [],
        settings: [String: Setting] = [:],
        scrollBar: Appearance.ScrollBar? = nil,
        ignoredAttributes: [IgnoredAttribute],
        conversionNotes: [ConversionNote] = []
    ) {
        self.version = version
        self.requiredFeatures = requiredFeatures
        self.window = window
        self.role = role
        self.resources = resources
        self.styles = styles
        self.visuals = visuals
        self.boxes = boxes
        self.controls = controls
        self.toolbarItems = toolbarItems
        self.titleField = titleField
        self.tabs = tabs
        self.forms = forms
        self.stacks = stacks
        self.scrolls = scrolls
        self.instances = instances
        self.repeaters = repeaters
        self.propertyDeclarations = propertyDeclarations
        self.initialStates = initialStates
        self.sidebar = sidebar
        self.menus = menus
        self.settings = settings
        self.scrollBar = scrollBar
        self.ignoredAttributes = ignoredAttributes
        self.conversionNotes = conversionNotes
        var places: [String: Place] = [:]
        func add(_ names: [String], as place: (Int) -> Place) {
            for (index, name) in names.enumerated() where places[name] == nil {
                places[name] = place(index)
            }
        }
        add(controls.map(\.name), as: Place.control)
        add(visuals.map(\.name), as: Place.visual)
        add(boxes.map(\.name), as: Place.box)
        add(stacks.map(\.name), as: Place.stack)
        add(scrolls.map(\.name), as: Place.scroll)
        add(instances.map(\.name), as: Place.instance)
        self.places = places
    }

    /// The styles every document can use without defining them, drawn in the theme's own colors and
    /// fonts: `heading`, `value`, `dim`, `primary`, `good`, and `warning`.
    ///
    /// A document's or an appearance's style of the same name takes the place of one.
    public static let readyMadeStyles: [String: Style] = [
        "heading": Style(colors: StyleColors(textColor: .role(.text)), size: .role(.title), font: .title),
        "value": Style(colors: StyleColors(textColor: .role(.text)), size: .role(.body), font: .title),
        "dim": Style(colors: StyleColors(textColor: .role(.secondaryText)), size: .role(.body), font: nil),
        "primary": Style(
            colors: StyleColors(
                textColor: .role(.highlightedText),
                backgroundColor: .role(.accent),
                borderColor: .role(.accent)
            ),
            size: .role(.body),
            font: nil
        ),
        "good": Style(
            colors: StyleColors(textColor: .role(.good), fillColor: .role(.good)),
            size: .role(.body),
            font: .title
        ),
        "warning": Style(
            colors: StyleColors(textColor: .role(.warning), fillColor: .role(.warning)),
            size: .role(.body),
            font: .title
        ),
    ]

    /// This document with the ready-made styles, the styles and their fonts from `appearance`, and the
    /// images and scroll bar it uses added.
    /// What the document defines itself wins, then the appearance. A reference neither defines is left for validation to
    /// refuse.
    func inheriting(_ appearance: Appearance?) -> UIScript {
        // All of them, since a control can be given another while the game runs.
        let styles = self.styles
            .merging(appearance?.styles ?? [:]) { own, _ in own }
            .merging(Self.readyMadeStyles) { own, _ in own }

        let scrolls = controls.contains { $0.type == .list || $0.type == .textArea || $0.type == .popup }
            || !self.scrolls.isEmpty
        let scrollBar = scrolls ? appearance?.scrollBar : nil
        var images = resources.images
        let usedImages = visuals.compactMap(\.image) + controls.compactMap(\.image) + controls.compactMap(\.checkedImage)
            + [statusItem?.image].compactMap { $0 }
            + (scrollBar?.imageNames ?? [])
        for name in usedImages where images[name] == nil {
            images[name] = appearance?.images[name]
        }
        // A window's own style can't name a font, so only shared styles bring one.
        var fonts: [String: FontResource] = [:]
        for style in styles.values {
            if let fontName = style.fontName {
                fonts[fontName] = appearance?.fonts[fontName]
            }
        }

        return UIScript(
            version: version,
            requiredFeatures: requiredFeatures,
            window: window,
            role: role,
            resources: Resources(images: images, strings: resources.strings, fonts: fonts),
            styles: styles,
            visuals: visuals,
            boxes: boxes,
            controls: controls,
            toolbarItems: toolbarItems,
            titleField: titleField,
            tabs: tabs,
            forms: forms,
            stacks: stacks,
            scrolls: self.scrolls,
            instances: instances,
            propertyDeclarations: propertyDeclarations,
            sidebar: sidebar,
            menus: menus,
            settings: settings,
            scrollBar: scrollBar,
            ignoredAttributes: ignoredAttributes,
            conversionNotes: conversionNotes
        )
    }

    /// Returns the style a control refers to, or `nil` when it has none.
    public func style(for control: Control) -> Style? {
        control.style.flatMap { styles[$0] }
    }

    /// Returns the control with this name, or `nil` when there is none.
    public func control(named name: String) -> Control? {
        guard case let .control(index)? = places[name] else {
            return nil
        }
        return controls[index]
    }

    /// Returns the visual with this name, or `nil` when there is none.
    public func visual(named name: String) -> Visual? {
        guard case let .visual(index)? = places[name] else {
            return nil
        }
        return visuals[index]
    }

    /// Returns the box with this name, or `nil` when there is none.
    public func box(named name: String) -> Box? {
        guard case let .box(index)? = places[name] else {
            return nil
        }
        return boxes[index]
    }

    /// Returns the stack with this name, or `nil` when there is none.
    public func stack(named name: String) -> Stack? {
        guard case let .stack(index)? = places[name] else {
            return nil
        }
        return stacks[index]
    }

    /// Returns the scrolling page with this name, or `nil` when there is none.
    public func scroll(named name: String) -> Scroll? {
        guard case let .scroll(index)? = places[name] else {
            return nil
        }
        return scrolls[index]
    }

    /// Returns the instance that repeats with this name, or `nil` when there is none.
    public func repeater(named name: String) -> Repeater? {
        repeaters.first { $0.name == name }
    }

    /// Returns the placed scene with this name, or `nil` when there is none.
    public func instance(named name: String) -> Instance? {
        guard case let .instance(index)? = places[name] else {
            return nil
        }
        return instances[index]
    }

    /// The frame the document gives a control, visual, box, stack, scrolling page, or instance, or `nil` when
    /// none has this name.
    func frame(named name: String) -> Frame? {
        switch places[name] {
        case let .control(index)?: controls[index].frame
        case let .visual(index)?: visuals[index].frame
        case let .box(index)?: boxes[index].frame
        case let .stack(index)?: stacks[index].frame
        case let .scroll(index)?: scrolls[index].frame
        case let .instance(index)?: instances[index].frame
        case nil: nil
        }
    }

    /// The scrolling page each thing in one is on, by name, however deep: in a form, stack, or grid too.
    var scrollsAround: [String: String] {
        let containers = containers
        var result: [String: String] = [:]
        func visit(_ contents: [String], in scroll: String) {
            for name in contents {
                result[name] = scroll
                visit(containers[name]?.contents ?? [], in: scroll)
            }
        }
        for scroll in scrolls {
            visit(scroll.contents, in: scroll.name)
        }
        return result
    }

    /// Returns the `.uis` setting with this name, ignoring case, or `nil` when there is none.
    ///
    /// One in a file that a document places has a name that begins with the instance's, such as
    /// `stand/PanelPosition`.
    public func setting(named name: String) -> Setting? {
        settings[name.lowercased()]
    }

    /// Checks the document by itself. What its instances place has been checked as documents of their own.
    func validate() throws {
        if let statusItem {
            guard statusItem.title != nil || statusItem.image != nil else {
                throw UIScriptError.statusItemWithoutTitleOrImage(statusItem.name)
            }
            if let image = statusItem.image {
                try validateReference(image, in: resources.images, owner: statusItem.name, property: "image")
            }
        } else if window.size.width <= 0 || window.size.height <= 0 {
            throw UIScriptError.invalidWindowSize
        }
        if let minimumSize = window.minSize,
           minimumSize.width <= 0 || minimumSize.height <= 0
            || minimumSize.width > window.size.width
            || minimumSize.height > window.size.height {
            throw UIScriptError.invalidMinimumWindowSize
        }
        try Self.validate(images: resources.images, styles: styles)
        let names =
            visuals.map(\.name) + boxes.map(\.name) + controls.map(\.name) + toolbarItems.map(\.name)
                + [titleField?.name, sidebar?.name].compactMap { $0 }
                + tabs.map(\.name) + forms.map(\.name) + stacks.map(\.name) + scrolls.map(\.name) + (sidebar?.panes.map(\.name) ?? [])
                + instances.map(\.name) + menus.flatMap { [$0.name] + $0.items.map(\.name) }
        try validateUniqueNames(names)
        try validateTabs()
        try validateForms()
        try validateMenus()
        // What a stack holds may leave out sizes the stack works out.
        let stacked = Set(stacks.flatMap(\.contents))
        for stack in stacks {
            try validate(stack: stack, isStacked: stacked.contains(stack.name))
        }

        if let panelStyle {
            try validateReference(panelStyle, in: styles, owner: "Panel", property: "style")
        }
        if let drawerStyle = drawer?.style {
            try validateReference(drawerStyle, in: styles, owner: "Drawer", property: "style")
        }
        if let shellStyle = shell?.style {
            try validateReference(shellStyle, in: styles, owner: "Shell", property: "style")
        }
        for scroll in scrolls {
            try validate(scroll: scroll)
        }
        for instance in instances {
            try validate(frame: instance.frame, owner: instance.name)
        }
        let scrollsAround = scrollsAround
        for box in boxes {
            try validate(box: box)
            // It would move with the stack and still draw outside the page's room, or the reverse.
            if let around = box.around, scrollsAround[box.name] != scrollsAround[around] {
                throw UIScriptError.boxAcrossScroll(box: box.name, stack: around)
            }
        }
        for visual in visuals {
            if let image = visual.image {
                try validateReference(image, in: resources.images, owner: visual.name, property: "image")
            } else if visual.frame.height == nil || (visual.frame.width == nil && !stacked.contains(visual.name)) {
                throw UIScriptError.missingSize(owner: visual.name)
            }
            try validate(frame: visual.frame, owner: visual.name)
        }

        for control in controls {
            let takesText = control.type == .textField || control.type == .textArea
            if control.placeholder != nil, !takesText, control.type != .popup {
                throw UIScriptError.invalidPlaceholder(owner: control.name)
            }
            if let maximumLength = control.maximumLength, maximumLength <= 0 || !takesText {
                throw UIScriptError.invalidMaximumLength(owner: control.name)
            }
            if control.isReadOnly, !takesText {
                throw UIScriptError.invalidReadOnly(owner: control.name)
            }
            if control.follows, control.type != .textArea {
                throw UIScriptError.invalidFollows(owner: control.name)
            }
            if control.isSecure, control.type != .textField {
                throw UIScriptError.invalidSecure(owner: control.name)
            }
            if control.isSelectable, control.type != .list {
                throw UIScriptError.invalidSelectable(owner: control.name)
            }
            if let range = control.valueRange,
               range.lowerBound >= range.upperBound
                || (control.type != .slider && control.type != .progressBar) {
                throw UIScriptError.invalidValueRange(owner: control.name)
            }
            if let step = control.step {
                let range = control.valueRange ?? 0...1
                guard control.type == .slider, step > 0, step <= range.upperBound - range.lowerBound else {
                    throw UIScriptError.invalidStep(owner: control.name)
                }
            }
            if let style = control.style, styles[style] == nil {
                throw UIScriptError.unknownReference(
                    owner: control.name,
                    property: "style",
                    reference: style
                )
            }
            try validateImages(of: control, isStacked: stacked.contains(control.name))
            if let overflow = control.overflow, !control.type.allows(overflow) {
                throw UIScriptError.invalidOverflow(owner: control.name, value: overflow.rawValue)
            }
            if case let .string(stringName)? = control.text,
               resources.strings[stringName] == nil {
                throw UIScriptError.unknownReference(
                    owner: control.name,
                    property: "text",
                    reference: stringName
                )
            }
            if case let .string(stringName)? = control.placeholder,
               resources.strings[stringName] == nil {
                throw UIScriptError.unknownReference(
                    owner: control.name,
                    property: "placeholder",
                    reference: stringName
                )
            }
            if let tooltip = control.tooltip,
               resources.strings[tooltip] == nil {
                throw UIScriptError.unknownReference(
                    owner: control.name,
                    property: "tooltip",
                    reference: tooltip
                )
            }
            if let grid = control.grid {
                try validate(grid: grid, owner: control.name, frame: control.frame)
            }
            try validate(frame: control.frame, owner: control.name)
        }
    }

    /// Checks the images a control names, and that it has a size, which only a button's image can
    /// give it: a checkbox's image is its box, without the label.
    private func validateImages(of control: Control, isStacked: Bool) throws {
        if control.image != nil, control.type != .button, control.type != .checkbox {
            throw UIScriptError.invalidImage(owner: control.name)
        }
        if control.checkedImage != nil, control.type != .checkbox {
            throw UIScriptError.invalidCheckedImage(owner: control.name)
        }
        if control.type == .checkbox, (control.image == nil) != (control.checkedImage == nil) {
            throw UIScriptError.unpairedCheckboxImage(owner: control.name)
        }
        for (property, image) in [("image", control.image), ("checkedImage", control.checkedImage)] {
            if let image {
                try validateReference(image, in: resources.images, owner: control.name, property: property)
            }
        }
        let takesImageSize = control.type == .button && control.image != nil
        let hasOwnHeight = [.text, .formattedText, .grid].contains(control.type)
        let needsWidth = !isStacked && control.frame.width == nil
        let needsHeight = !(isStacked && hasOwnHeight) && control.frame.height == nil
        if !takesImageSize, needsWidth || needsHeight {
            throw UIScriptError.missingSize(owner: control.name)
        }
    }

    /// Checks that a grid's controls all fit in it, since a grid doesn't scroll.
    private func validate(grid: Grid, owner: String, frame: Frame) throws {
        // A grid in a stack may get its width and height there, where it makes room for them all.
        guard let width = frame.width, let height = frame.height else {
            return
        }
        let fits = grid.capacity(width: width, height: height)
        guard grid.contents.count <= fits else {
            throw UIScriptError.gridOverflow(grid: owner, holds: grid.contents.count, fits: fits)
        }
    }

    /// Checks images and styles as UIScript defines them, for a window or an appearance.
    static func validate(images: [String: ImageResource], styles: [String: Style]) throws {
        for (name, style) in styles {
            if case let .fixed(fontSize)? = style.size, fontSize <= 0 {
                throw UIScriptError.invalidFontSize(style: name)
            }
        }
        for (name, image) in images {
            guard image.path != nil || image.assetID != nil else {
                throw UIScriptError.invalidImageResource(image: name)
            }
            guard image.stateCount == 1 || image.stateCount == 4 || image.stateCount == 6 else {
                throw UIScriptError.invalidStateCount(image: name)
            }
        }
    }

    /// Checks that exactly one toolbar item names each tab, and that each item's tab exists.
    private func validateTabs() throws {
        let tabNames = Set(tabs.map(\.name))
        for item in toolbarItems {
            if let tab = item.tab, !tabNames.contains(tab) {
                throw UIScriptError.unknownReference(owner: item.name, property: "tab", reference: tab)
            }
        }
        for tab in tabs {
            switch toolbarItems.filter({ $0.tab == tab.name }).count {
            case 0: throw UIScriptError.tabWithoutItem(tab.name)
            case 1: break
            default: throw UIScriptError.tabWithSeveralItems(tab.name)
            }
        }
    }

    // A box has a size of its own or takes one from the stack it's around.
    private func validate(box: Box) throws {
        if let style = box.style {
            try validateReference(style, in: styles, owner: box.name, property: "style")
        }
        if let around = box.around {
            guard stack(named: around) != nil else {
                throw UIScriptError.unknownReference(owner: box.name, property: "around", reference: around)
            }
        } else if box.frame.width == nil || box.frame.height == nil {
            throw UIScriptError.missingSize(owner: box.name)
        }
        try validate(frame: box.frame, owner: box.name)
    }

    // The outermost stack's width comes from the document, since it's what the rest divide up.
    private func validate(stack: Stack, isStacked: Bool) throws {
        let offsets = stack.frame.edgeOffsets
        let hasWidth = stack.frame.width != nil || (offsets?.left != nil && offsets?.right != nil)
        guard hasWidth || isStacked else {
            throw UIScriptError.missingStackWidth(owner: stack.name)
        }
        try validate(frame: stack.frame, owner: stack.name)
    }

    // A page's room comes from the document, since its contents only decide how far it scrolls.
    private func validate(scroll: Scroll) throws {
        let offsets = scroll.frame.edgeOffsets
        let hasWidth = scroll.frame.width != nil || (offsets?.left != nil && offsets?.right != nil)
        let hasHeight = scroll.frame.height != nil || (offsets?.top != nil && offsets?.bottom != nil)
        guard hasWidth, hasHeight else {
            throw UIScriptError.missingSize(owner: scroll.name)
        }
        try validate(frame: scroll.frame, owner: scroll.name)
    }

    // A form's `submit`, `default`, and `cancel` each name a button it holds, itself or in one of its
    // grids, stacks, or scrolling pages.
    private func validateForms() throws {
        for form in forms {
            let names = form.controlNames(in: self)
            func isOwnButton(_ name: String) -> Bool {
                names.contains(name) && control(named: name)?.type == .button
            }
            if let submit = form.submit, !isOwnButton(submit) {
                throw UIScriptError.invalidFormSubmit(form: form.name, submit: submit)
            }
            for (attribute, button) in [("default", form.defaultButton), ("cancel", form.cancelButton)] {
                guard let button else {
                    continue
                }
                switch role {
                case .scene:
                    throw UIScriptError.formKeyInScene(form: form.name, attribute: attribute)
                case .panel:
                    throw UIScriptError.formKeyInPanel(form: form.name, attribute: attribute)
                case .drawer:
                    throw UIScriptError.formKeyInDrawer(form: form.name, attribute: attribute)
                case let .shell(shell) where !shell.isModal:
                    throw UIScriptError.formKeyInShell(form: form.name, attribute: attribute)
                case .window, .shell, .statusItem:
                    break
                }
                guard isOwnButton(button) else {
                    throw UIScriptError.invalidFormButton(form: form.name, attribute: attribute, button: button)
                }
            }
        }
    }

    // Titles from strings name ones the document has. Hotkeys are unique among the bar's menus
    // and within each menu, and shortcuts across the document, all ignoring case.
    private func validateMenus() throws {
        let titled = menus.map { ($0.name, $0.titleString) } + menus.flatMap(\.items).map { ($0.name, $0.titleString) }
        for case let (owner, string?) in titled {
            try validateReference(string, in: resources.strings, owner: owner, property: "string")
        }
        func checkHotkeys(_ hotkeys: [Character?], in place: String) throws {
            var seen: Set<String> = []
            for hotkey in hotkeys.compactMap({ $0 }) where !seen.insert(hotkey.lowercased()).inserted {
                throw UIScriptError.duplicateHotkey(String(hotkey), in: place)
            }
        }
        try checkHotkeys(menus.map(\.hotkey), in: "the menu bar")
        for menu in menus {
            try checkHotkeys(menu.items.map(\.hotkey), in: "menu '\(menu.name)'")
        }
        var shortcuts: Set<Shortcut> = []
        for item in menus.flatMap(\.items) {
            if let shortcut = item.shortcut, !shortcuts.insert(shortcut).inserted {
                throw UIScriptError.duplicateShortcut(shortcut.description)
            }
        }
    }

    private func validateUniqueNames(_ names: [String]) throws {
        var seenNames: Set<String> = []
        for name in names where !seenNames.insert(name).inserted {
            throw UIScriptError.duplicateName(name)
        }
    }

    private func validateReference<Value>(
        _ reference: String,
        in resources: [String: Value],
        owner: String,
        property: String
    ) throws {
        guard resources[reference] != nil else {
            throw UIScriptError.unknownReference(
                owner: owner,
                property: property,
                reference: reference
            )
        }
    }

    private func validate(frame: Frame, owner: String) throws {
        guard (frame.width ?? 0) >= 0, (frame.height ?? 0) >= 0 else {
            throw UIScriptError.invalidFrame(owner: owner)
        }
    }

    /// An attribute the reader did not recognize.
    public struct IgnoredAttribute: Sendable, Equatable {
        /// The name of the element holding the attribute.
        public let element: String

        /// The attribute's name.
        public let attribute: String

        /// The line of the element in the document.
        public let line: Int

        /// The path of the scene the element is in, or `nil` for the document that was read.
        public internal(set) var scene: String?
    }

    /// Something in a `.uis` file the model could not represent faithfully.
    public struct ConversionNote: Sendable, Equatable {
        /// The tag the note is about.
        public let element: String

        /// The name the tag gives, if any.
        public let name: String?

        /// The line of the tag in the file.
        public let line: Int

        /// What happened and why.
        public let message: String

        /// The path of the scene the tag is in, or `nil` for the document that was read.
        public internal(set) var scene: String?
    }

    /// A `SetControlProperties` entry from a `.uis` file, kept for game code to read by name.
    ///
    /// Maxis' files use these for alternate art, positions, and sizes that code applies when it
    /// needs them. An entry with an image and position also becomes a hidden visual, and one
    /// with a position and size also becomes a hidden region, which ``UIView`` shows on
    /// request.
    public struct Setting: Sendable {
        /// The name as the file writes it.
        public let name: String

        /// The line of the entry in the file.
        public let line: Int

        /// The name of the image in `resources.images`, when the entry refers to a defined one.
        public let image: String?

        private let values: [String: String]

        init(name: String, line: Int, image: String?, values: [String: String]) {
            self.name = name
            self.line = line
            self.image = image
            self.values = values
        }

        // The entry as it is in a document that places its file.
        func renamed(_ name: String, image: String?) -> Setting {
            Setting(name: name, line: line, image: image, values: values)
        }

        /// The entry's `position`, when it has one.
        public var position: Vector2? {
            guard let parts = numbers("position"), parts.count == 2 else {
                return nil
            }
            return Vector2(x: parts[0], y: parts[1])
        }

        /// The entry's `size`, when it has one.
        public var size: Size? {
            guard let parts = numbers("size"), parts.count == 2 else {
                return nil
            }
            return Size(width: parts[0], height: parts[1])
        }

        /// Returns an attribute's value exactly as written, ignoring case in its name.
        public func string(_ attribute: String) -> String? {
            values[attribute.lowercased()]
        }

        /// Returns an attribute's value as one number, or `nil` when it is not one.
        public func number(_ attribute: String) -> Float? {
            string(attribute).flatMap { UISReader.number(from: $0) }
        }

        /// Returns the numbers in a tuple attribute such as `(19,39)`, or `nil` when it is not one.
        public func numbers(_ attribute: String) -> [Float]? {
            string(attribute).flatMap { UISReader.numbers(from: $0) }
        }
    }

    /// How text sits horizontally within its control.
    public enum TextAlignment: String, Sendable {
        /// Against the left edge.
        case left

        /// Centered.
        case center

        /// Against the right edge.
        case right
    }

    /// What a control does with text wider than it is.
    public enum TextOverflow: String, Sendable {
        /// Wraps it between words, keeping its own line breaks.
        case wrap

        /// Cuts each line short and ends it with `...`.
        case shorten
    }

    /// Window-level size settings.
    public struct Window: Sendable {
        /// The initial window size in pixels.
        public let size: Size

        /// The smallest user-resizable window size, when specified.
        public let minSize: Size?

        /// Whether the window has a grip that resizes it. It never goes below `minSize`, or
        /// below `size` without one.
        public let isResizable: Bool
    }

    /// What a document is on the screen.
    ///
    /// Every document has a size and what's in it. A scene is only that, and the others are that and a place on
    /// the screen, with what their kind needs to know of it. A later version may add kinds, so a game that
    /// switches over this should expect its `switch` to need another case.
    public enum Role: Sendable, Equatable {
        /// A `<Scene>`, with no frame, edge, or place on the screen. A view shows it at the origin it's given.
        case scene

        /// A `<Window>`, which a ``WindowFrame`` goes around.
        case window

        /// A `<Panel>`, pinned to the top or bottom of the screen.
        case panel(Panel)

        /// A `<Drawer>`, which slides in from the side of the screen.
        case drawer(Drawer)

        /// A `<Shell>`, which takes the whole screen, under any windows.
        case shell(Shell)

        /// A `<StatusItem>`, a button in a desktop's menu bar.
        case statusItem(StatusItem)
    }

    /// The screen edge the document's interface is pinned to, when it describes a `<Panel>`, or `nil`. The host
    /// places the view along that edge. A panel has no title bar and doesn't resize by a grip, so don't wrap its
    /// view in a ``WindowFrame``.
    public var panelEdge: PanelEdge? {
        guard case let .panel(panel) = role else {
            return nil
        }
        return panel.edge
    }

    /// The style a `<Panel>` draws its background with, or `nil` when it leaves that to the host, as
    /// a window does to its ``WindowFrame``.
    public var panelStyle: String? {
        guard case let .panel(panel) = role else {
            return nil
        }
        return panel.style
    }

    /// What the document says of its drawer, when it describes a `<Drawer>`, or `nil`. A view alone doesn't draw
    /// its background or its toolbar items, as for a window.
    public var drawer: Drawer? {
        guard case let .drawer(drawer) = role else {
            return nil
        }
        return drawer
    }

    /// What the document says of its shell, when it describes a `<Shell>`, or `nil`. A shell takes the whole
    /// screen, and windows open over it, so give its view the screen's size with ``UIView/setWindowSize(_:)``
    /// and draw it first.
    public var shell: Shell? {
        guard case let .shell(shell) = role else {
            return nil
        }
        return shell
    }

    /// The status item the document describes, when its root is a `<StatusItem>`, or `nil`. A host shows it in a
    /// ``MenuBar``'s ``MenuBar/statusItems``, with ``MenuBar/StatusItem/init(_:image:)``.
    public var statusItem: StatusItem? {
        guard case let .statusItem(item) = role else {
            return nil
        }
        return item
    }

    /// A document that's a strip pinned to the top or bottom of the screen, such as a status bar.
    public struct Panel: Sendable, Equatable {
        /// The edge it's pinned to.
        public let edge: PanelEdge

        /// The style of its background, and of the line along the side that faces the game, or `nil` when it
        /// leaves what's behind it to the host.
        public let style: String?
    }

    /// The edge of the screen a panel is pinned to.
    public enum PanelEdge: String, Sendable {
        /// Along the top of the screen.
        case top

        /// Along the bottom of the screen.
        case bottom
    }

    /// A document that slides in from the side of the screen, with the game going on beside it.
    public struct Drawer: Sendable, Equatable {
        /// The side of the screen a drawer is against.
        public enum Edge: String, Sendable {
            /// Against the left side.
            case left

            /// Against the right side.
            case right
        }

        /// The side it slides in from and stays against.
        public let edge: Edge

        /// The style of its background and the line along the side that faces the game, or `nil` for the
        /// theme's.
        public let style: String?
    }

    /// A document that takes the whole screen, such as a main menu, a desktop, or a HUD, with windows open
    /// over it.
    public struct Shell: Sendable, Equatable {
        /// Whether the shell takes every click that no window does, and Tab at once, as a main menu or a
        /// credits screen does. Without it, as on a HUD, the game gets what isn't on something of the
        /// shell's.
        public let isModal: Bool

        /// The style that fills the shell behind everything on it, or `nil` when it leaves what's behind it
        /// to the host.
        public let style: String?
    }

    /// A width and height in pixels.
    public struct Size: Sendable, Equatable {
        /// The width.
        public let width: Float

        /// The height.
        public let height: Float
    }

    /// The named resources used by a document.
    public struct Resources: Sendable {
        /// Image resources keyed by their document-local names.
        public internal(set) var images: [String: ImageResource]

        /// Localized strings keyed by their document-local names.
        public let strings: [String: StringResource]

        /// Font files keyed by name, which only an appearance gives: those its styles name, for
        /// the styles the document uses. ``UIView`` loads them through its `loadFont`.
        public let fonts: [String: FontResource]

        init(
            images: [String: ImageResource],
            strings: [String: StringResource],
            fonts: [String: FontResource] = [:]
        ) {
            self.images = images
            self.strings = strings
            self.fonts = fonts
        }
    }

    /// The state a button image shows.
    ///
    /// The raw value is the state's slice in a four-state image, counted from the left.
    public enum ButtonState: Int, Sendable {
        /// The button is idle.
        case normal = 0

        /// The pointer is holding the button down.
        case pressed = 1

        /// The pointer is over the button.
        case hovered = 2

        /// The button is disabled.
        case disabled = 3
    }

    /// A font file an appearance names, which the host loads.
    ///
    /// Only an appearance's `<Font>` makes one; a window document can't name a font file.
    public struct FontResource: Sendable, Hashable {
        /// A host-defined path to the font file.
        public let path: String

        /// The pixel size the glyphs are made at when loaded, above 0. Text draws at its own size,
        /// scaled from this one.
        public let size: Int

        /// The same font at the size that keeps text sharp at a scale. Load this one instead, so a cache of
        /// fonts by resource keeps each scale's apart.
        ///
        /// - Parameter scale: The interface's scale.
        public func scaled(by scale: InterfaceScale) -> FontResource {
            FontResource(path: path, size: Int(clamping: (Float(size) * scale.factor).rounded(.up)))
        }
    }

    /// A reference to an image asset resolved by the host game.
    ///
    /// A resource has a path, an asset ID, or both. The host decides which to use.
    public struct ImageResource: Sendable {
        /// A host-defined asset path.
        public let path: String?

        /// A host-defined asset identifier, kept exactly as the document writes it.
        public let assetID: String?

        /// How many equal-width slices the image holds: one, four, or six.
        ///
        /// The first four slices hold one ``ButtonState`` each. An image with one
        /// slice shows it in every state. Some Maxis images hold six slices, and
        /// the last two are not used. The value defaults to one.
        public let stateCount: Int

        /// Returns the part of the image to draw for a button state.
        ///
        /// - Parameters:
        ///   - state: The button's state.
        ///   - textureWidth: The loaded image's width, in pixels.
        ///   - textureHeight: The loaded image's height, in pixels.
        /// - Returns: The state's slice, or the whole image when it has one slice.
        public func sourceRectangle(
            for state: ButtonState,
            textureWidth: Float,
            textureHeight: Float
        ) -> Rectangle {
            let sliceWidth = textureWidth / Float(stateCount)
            let slice = stateCount >= 4 ? state.rawValue : 0
            return Rectangle(x: Float(slice) * sliceWidth, y: 0, width: sliceWidth, height: textureHeight)
        }
    }

    /// A localized string reference resolved by the host game.
    public struct StringResource: Sendable {
        /// The host-defined string table or localization domain.
        public let table: String

        /// The string's index within its table.
        public let index: Int
    }

    /// A named collection of visual properties.
    ///
    /// A document writes each color as a role, such as `accent`, which takes the theme's color for
    /// that purpose, or as `#RRGGBB` or `#RRGGBBAA` for a color that must be exactly that. Each
    /// color can have a `dark` twin, used in its place on a dark theme. A font size is a role, such
    /// as `title`, or a size in pixels.
    ///
    /// `textColor`, `fontSize`, and the other plain properties give what the document wrote when it
    /// wrote a fixed value, which is what a game reading its own document's colors wants. They are
    /// `nil` for a role. `resolved(in:)` gives a color or size either way, for a theme.
    public struct Style: Sendable {
        /// The colors as written, used on any theme unless a dark twin replaces them.
        public let colors: StyleColors

        /// The `dark` twins as written, each used in place of its color on a dark theme.
        public let darkColors: StyleColors

        /// The font size as written: a role or a size in pixels.
        public let size: StyleSize?

        /// The kind of typeface the text uses, or `nil` for the interface font or a named one.
        public let font: Typeface?

        /// The appearance font the text uses, by its `<Font>` name, or `nil`. Only a style an
        /// appearance defines can name one, and a style with one has no `font`.
        public let fontName: String?

        init(
            colors: StyleColors,
            darkColors: StyleColors = StyleColors(),
            size: StyleSize?,
            font: Typeface?,
            fontName: String? = nil
        ) {
            self.colors = colors
            self.darkColors = darkColors
            self.size = size
            self.font = font
            self.fontName = fontName
        }

        /// The primary text color, when written as a fixed color.
        public var textColor: Color? { colors.textColor?.fixedColor }

        /// The selected text color, when written as a fixed color.
        public var selectedTextColor: Color? { colors.selectedTextColor?.fixedColor }

        /// The highlighted text color, when written as a fixed color.
        public var highlightedTextColor: Color? { colors.highlightedTextColor?.fixedColor }

        /// The disabled text color, when written as a fixed color.
        public var disabledTextColor: Color? { colors.disabledTextColor?.fixedColor }

        /// The background color, when written as a fixed color.
        public var backgroundColor: Color? { colors.backgroundColor?.fixedColor }

        /// The background of a selected button, when written as a fixed color.
        public var selectedBackgroundColor: Color? { colors.selectedBackgroundColor?.fixedColor }

        /// The border color, when written as a fixed color.
        public var borderColor: Color? { colors.borderColor?.fixedColor }

        /// The color of a progress bar's filled part and a slider's thumb, when written as a fixed
        /// color.
        public var fillColor: Color? { colors.fillColor?.fixedColor }

        /// The font size in pixels, when written as one. It is positive in a loaded document.
        public var fontSize: Int? { size?.fixedSize }

        /// Returns the color for a button label in `state`, from the fixed colors.
        ///
        /// Pressed and hovered buttons fall back to `textColor`. A disabled button
        /// has no fallback, so it does not look enabled by accident.
        public func textColor(for state: ButtonState) -> Color? {
            switch state {
            case .normal:
                textColor
            case .pressed:
                selectedTextColor ?? textColor
            case .hovered:
                highlightedTextColor ?? textColor
            case .disabled:
                disabledTextColor
            }
        }

        /// Returns this style with every role and dark twin turned into the color or size `theme`
        /// gives it, so the plain properties hold everything the document asked for.
        ///
        /// On a dark theme, each dark twin that is set replaces its color. Roles take the theme's
        /// colors and sizes: `text`, `secondaryText`, `accent`, `panel`, `inputBackground`, and
        /// `border` are the theme's properties of those names, `disabledText` is `secondaryText`,
        /// `highlightedText` is `accentText`, `good` and `warning` are `good` and `error`, and `selection` is `selectedItem`. The size roles `caption`,
        /// `body`, `title`, and `largeTitle` are the theme's `tooltip`, `body`, `title`, and
        /// `largeTitle` sizes. Resolve again when the theme changes.
        public func resolved(in theme: InterfaceTheme) -> Style {
            let shown = theme.isDark ? colors.replacing(with: darkColors) : colors
            return Style(
                colors: shown.resolved(in: theme),
                darkColors: StyleColors(),
                size: size.map { .fixed($0.resolved(in: theme)) },
                font: font,
                fontName: fontName
            )
        }
    }

    /// A style's colors, each written as a role or a fixed color, or left out.
    public struct StyleColors: Sendable, Equatable {
        /// The primary text color.
        public let textColor: StyleColor?

        /// The selected text color.
        public let selectedTextColor: StyleColor?

        /// The highlighted text color.
        public let highlightedTextColor: StyleColor?

        /// The disabled text color.
        public let disabledTextColor: StyleColor?

        /// The background color.
        public let backgroundColor: StyleColor?

        /// The background of a selected button.
        public let selectedBackgroundColor: StyleColor?

        /// The border color.
        public let borderColor: StyleColor?

        /// The color of a progress bar's filled part and a slider's thumb.
        public let fillColor: StyleColor?

        /// Creates a set of colors, all left out unless given.
        ///
        /// Each parameter sets the property of the same name.
        public init(
            textColor: StyleColor? = nil,
            selectedTextColor: StyleColor? = nil,
            highlightedTextColor: StyleColor? = nil,
            disabledTextColor: StyleColor? = nil,
            backgroundColor: StyleColor? = nil,
            selectedBackgroundColor: StyleColor? = nil,
            borderColor: StyleColor? = nil,
            fillColor: StyleColor? = nil
        ) {
            self.textColor = textColor
            self.selectedTextColor = selectedTextColor
            self.highlightedTextColor = highlightedTextColor
            self.disabledTextColor = disabledTextColor
            self.backgroundColor = backgroundColor
            self.selectedBackgroundColor = selectedBackgroundColor
            self.borderColor = borderColor
            self.fillColor = fillColor
        }

        /// These colors with each one `twins` sets in its place.
        func replacing(with twins: StyleColors) -> StyleColors {
            StyleColors(
                textColor: twins.textColor ?? textColor,
                selectedTextColor: twins.selectedTextColor ?? selectedTextColor,
                highlightedTextColor: twins.highlightedTextColor ?? highlightedTextColor,
                disabledTextColor: twins.disabledTextColor ?? disabledTextColor,
                backgroundColor: twins.backgroundColor ?? backgroundColor,
                selectedBackgroundColor: twins.selectedBackgroundColor ?? selectedBackgroundColor,
                borderColor: twins.borderColor ?? borderColor,
                fillColor: twins.fillColor ?? fillColor
            )
        }

        /// These colors with every role turned into the theme's color.
        func resolved(in theme: InterfaceTheme) -> StyleColors {
            StyleColors(
                textColor: textColor.map { .fixed($0.resolved(in: theme)) },
                selectedTextColor: selectedTextColor.map { .fixed($0.resolved(in: theme)) },
                highlightedTextColor: highlightedTextColor.map { .fixed($0.resolved(in: theme)) },
                disabledTextColor: disabledTextColor.map { .fixed($0.resolved(in: theme)) },
                backgroundColor: backgroundColor.map { .fixed($0.resolved(in: theme)) },
                selectedBackgroundColor: selectedBackgroundColor.map { .fixed($0.resolved(in: theme)) },
                borderColor: borderColor.map { .fixed($0.resolved(in: theme)) },
                fillColor: fillColor.map { .fixed($0.resolved(in: theme)) }
            )
        }
    }

    /// A color in a style: the theme's color for a purpose, or exactly the color written.
    public enum StyleColor: Sendable, Equatable {
        /// The theme's color for this purpose.
        case role(ColorRole)

        /// Exactly this color, on every theme.
        case fixed(Color)

        /// The color, when it is a fixed one.
        public var fixedColor: Color? {
            if case let .fixed(color) = self {
                return color
            }
            return nil
        }

        /// Returns the color this stands for in `theme`.
        public func resolved(in theme: InterfaceTheme) -> Color {
            switch self {
            case let .fixed(color):
                color
            case let .role(role):
                role.color(in: theme)
            }
        }
    }

    /// What a style's color is for, which a theme gives a color.
    public enum ColorRole: String, Sendable, CaseIterable {
        /// Ordinary text.
        case text

        /// Quieter text, such as a status line.
        case secondaryText

        /// Text on something turned off.
        case disabledText

        /// Text on the accent color.
        case highlightedText

        /// The accent: focus, selection marks, and fills.
        case accent

        /// A window's background.
        case panel

        /// The inside of text fields and lists.
        case inputBackground

        /// Lines around controls.
        case border

        /// A selected item's background.
        case selection

        /// Good news, such as money coming in.
        case good

        /// Bad news, such as money running out.
        case warning

        /// Returns the color `theme` gives this role.
        public func color(in theme: InterfaceTheme) -> Color {
            switch self {
            case .text: theme.text
            case .secondaryText: theme.secondaryText
            case .disabledText: theme.secondaryText
            case .highlightedText: theme.accentText
            case .accent: theme.accent
            case .panel: theme.panel
            case .inputBackground: theme.inputBackground
            case .border: theme.border
            case .selection: theme.selectedItem
            case .good: theme.good
            case .warning: theme.error
            }
        }
    }

    /// A font size in a style: the theme's size for a kind of text, or a size in pixels.
    public enum StyleSize: Sendable, Equatable {
        /// The theme's size for this kind of text.
        case role(SizeRole)

        /// This many pixels. A loaded document only holds positive sizes.
        case fixed(Int)

        /// The size in pixels, when it is a fixed one.
        public var fixedSize: Int? {
            if case let .fixed(size) = self {
                return size
            }
            return nil
        }

        /// Returns the size in pixels this stands for in `theme`.
        public func resolved(in theme: InterfaceTheme) -> Int {
            switch self {
            case let .fixed(size):
                size
            case let .role(role):
                role.size(in: theme)
            }
        }
    }

    /// What a style's text is, which a theme gives a size.
    public enum SizeRole: String, Sendable, CaseIterable {
        /// Small text, such as a hint.
        case caption

        /// Ordinary text, and the size text has without a style.
        case body

        /// A heading.
        case title

        /// A large heading.
        case largeTitle

        /// Returns the size `theme` gives this role.
        public func size(in theme: InterfaceTheme) -> Int {
            switch self {
            case .caption: theme.textSizes.tooltip
            case .body: theme.textSizes.body
            case .title: theme.textSizes.title
            case .largeTitle: theme.textSizes.largeTitle
            }
        }
    }

    /// The kind of typeface a style asks for. The host's theme supplies the actual fonts.
    public enum Typeface: String, Sendable {
        /// The theme's interface font.
        case interface

        /// A fixed-width font, for code and terminals. Without one in the theme, text uses the
        /// interface font.
        case monospace

        /// The font of window titles, which is usually bolder, for headings and values.
        case title
    }

    /// A rectangle placed in the window's pixel coordinate space.
    ///
    /// A button or visual with an image may leave out its size to use the image's, and something in a
    /// ``Stack`` may leave it to the stack.
    /// ``UIView/bounds(named:at:)`` reports the final bounds.
    public struct Frame: Sendable, Equatable {
        /// The horizontal position.
        public let x: Float

        /// The vertical position.
        public let y: Float

        /// The width, or `nil` to use the image's or the stack's.
        public let width: Float?

        /// The height, or `nil` to use the image's or what its contents need.
        public let height: Float?

        /// Optional offsets from the window edges used during resizing.
        public let edgeOffsets: EdgeOffsets?

        /// How far right of the window's center the middle of this sits, or `nil` when it isn't centered
        /// across. It replaces ``x``, and is negative to sit left of the center.
        public let centerOffsetX: Float?

        /// How far below the window's center the middle of this sits, or `nil` when it isn't centered
        /// down. It replaces ``y``, and is negative to sit above the center.
        public let centerOffsetY: Float?

        init(
            x: Float,
            y: Float,
            width: Float?,
            height: Float?,
            edgeOffsets: EdgeOffsets?,
            centerOffsetX: Float? = nil,
            centerOffsetY: Float? = nil
        ) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.edgeOffsets = edgeOffsets
            self.centerOffsetX = centerOffsetX
            self.centerOffsetY = centerOffsetY
        }
    }

    /// Distances from a frame to the corresponding window edges.
    ///
    /// An offset replaces the frame's position on its axis. A right offset alone
    /// anchors the frame to the right edge, and left and right together stretch it
    /// between them. Top and bottom work the same way. ``UIView`` applies these
    /// using the size from ``UIView/setWindowSize(_:)``.
    public struct EdgeOffsets: Sendable, Equatable {
        /// The distance from the left edge.
        public let left: Float?

        /// The distance from the right edge.
        public let right: Float?

        /// The distance from the top edge.
        public let top: Float?

        /// The distance from the bottom edge.
        public let bottom: Float?
    }

    /// A decorative image positioned independently from a control.
    public struct Visual: Sendable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The name of an image in `resources.images`, or `nil` for a picture the host supplies with
        /// ``UIView/setImage(_:named:)``.
        public internal(set) var image: String?

        /// The visual's position and optional size and resize offsets.
        public let frame: Frame

        /// Whether the visual stays hidden until the host shows it.
        public let isInitiallyHidden: Bool
    }

    /// A filled, outlined rectangle behind everything else in its document, which groups what's on it.
    ///
    /// It takes no input, so clicks and the wheel reach what's on it as if it weren't there.
    public struct Box: Sendable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The name of a style in `styles`, whose background and border the box is drawn in, or `nil`
        /// for the theme's.
        public internal(set) var style: String?

        /// The box's position, size, and resize offsets. One that's around a stack has no size here.
        public let frame: Frame

        /// The name of the stack the box is drawn around and follows, or `nil` when it has a frame of
        /// its own.
        public internal(set) var around: String?

        /// The room between the stack and the box's edges, in pixels.
        public let padding: Float
    }

    /// A supported control category.
    public enum ControlType: Sendable {
        /// Text drawn at its position.
        case text

        /// Text drawn on a background, with an inset.
        case formattedText

        /// A clickable button.
        case button

        /// A box the player checks and unchecks, with its label beside it.
        case checkbox

        /// A one-line text input.
        case textField

        /// A button that shows one choice and opens a list to pick another. The host fills the list.
        case popup

        /// A multi-line text input.
        case textArea

        /// A scrollable list of text the host fills.
        case list

        /// A thumb on a track for choosing a value. It runs along its longer side, and never
        /// scrolls anything: lists and text areas have scroll bars of their own.
        case slider

        /// A bar filled in proportion to a value.
        case progressBar

        /// A named area Hudini positions and the host draws into.
        case region

        /// Items of one size, pictures, colors, or plain tiles, in rows that wrap and scroll, one
        /// of them chosen. Its `grid` holds the rest.
        case grid

        /// Whether a control of this type can do this with text wider than it is. A button has
        /// one line, so it only shortens.
        func allows(_ overflow: TextOverflow) -> Bool {
            switch self {
            case .text, .formattedText: true
            case .button: overflow == .shorten
            case .checkbox, .popup, .textField, .textArea, .list, .slider, .progressBar, .region, .grid: false
            }
        }
    }

    /// A button in a desktop's menu bar, which a document describes with a `<StatusItem>` root in
    /// place of a window.
    ///
    /// The spec's status items may also drop down menus or open a panel of controls. Hudini reads
    /// the ones that are buttons, holding nothing.
    public struct StatusItem: Sendable, Equatable {
        /// The name a press reports, unique in its document.
        public let name: String

        /// The text the bar shows, or `nil` for none.
        public let title: String?

        /// The name of the `<Image>` the bar draws as a symbol, or `nil` for none.
        public let image: String?
    }

    /// Text content expressed literally or by a localized-string reference.
    public enum Text: Sendable, Equatable {
        /// Literal text.
        case literal(String)

        /// The name of a string in `resources.strings`.
        case string(String)
    }

    /// A button on the window's title bar.
    public struct ToolbarItem: Sendable, Equatable {
        /// The stable document-local name, which a click reports.
        public let name: String

        /// The text on the button.
        public let title: String

        /// The name of the tab the item shows, or `nil` for an ordinary item.
        public let tab: String?
    }

    /// A set of controls and visuals that a toolbar item shows in place of the other tabs'.
    ///
    /// A tab has no title: the toolbar item that names it gives its text.
    public struct Tab: Sendable, Equatable {
        /// The stable document-local name, which a toolbar item's `tab` refers to.
        public let name: String

        /// The names of the controls and visuals the tab holds, in document order.
        public let contents: [String]
    }

    /// A set of controls and visuals the player submits together, as a sign-in does its name and
    /// password. It has no place of its own: its controls keep theirs.
    public struct Form: Sendable, Equatable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The name of the button in the form that submits it, or `nil` for none.
        public internal(set) var submit: String?

        /// The name of the button in the form that Enter presses, or `nil` for none.
        public let defaultButton: String?

        /// The name of the button in the form that Escape presses, or `nil` for none.
        public let cancelButton: String?

        /// Whether submitting the form empties its text fields and text areas, as a chat does.
        public let clears: Bool

        /// The names of the controls and visuals the form holds, in document order. A grid's own
        /// controls are in its ``Grid/contents``, a stack's in its ``Stack/contents``, and a scrolling
        /// page's in its ``Scroll/contents``.
        public internal(set) var contents: [String]

        init(
            name: String,
            submit: String?,
            defaultButton: String? = nil,
            cancelButton: String? = nil,
            clears: Bool,
            contents: [String]
        ) {
            self.name = name
            self.submit = submit
            self.defaultButton = defaultButton
            self.cancelButton = cancelButton
            self.clears = clears
            self.contents = contents
        }

        /// The names of what the form holds, with what its grids, stacks, scrolling pages, and instances hold
        /// after each of them.
        func controlNames(in script: UIScript) -> [String] {
            func names(in contents: [String]) -> [String] {
                contents.flatMap { name in
                    [name] + names(in: script.control(named: name)?.grid?.contents ?? script.stack(named: name)?.contents
                        ?? script.scroll(named: name)?.contents ?? script.instance(named: name)?.contents ?? [])
                }
            }
            return names(in: contents)
        }
    }

    /// A row or column of controls, visuals, and other stacks, one after another. It draws nothing
    /// of its own.
    ///
    /// Widths go from the outside in: what's in a column is as wide as the column unless it has a
    /// `width`, and what's in a row without one shares the room left over. Heights go from the
    /// inside out: a text is as tall as its lines, a grid as its rows, and a stack as its contents.
    public struct Stack: Sendable, Equatable {
        /// Which way a stack's contents run.
        public enum Axis: Sendable {
            /// Top to bottom, from a `<VStack>`.
            case vertical

            /// Left to right, from an `<HStack>`.
            case horizontal
        }

        /// How the shorter contents of a row sit beside its tallest.
        public enum Alignment: String, Sendable {
            /// Against the row's top.
            case top

            /// Centered down the row.
            case center

            /// Against the row's bottom.
            case bottom
        }

        /// The stable document-local name.
        public internal(set) var name: String

        /// Which way its contents run.
        public let axis: Axis

        /// The room between its contents, in pixels.
        public let spacing: Float

        /// How a row's contents line up. A column has nothing to line up, and leaves it at the top.
        public let alignment: Alignment

        /// Its position, width, and resize offsets. The height is always `nil`, since it comes from
        /// the contents. In another stack, only the width is the document's.
        public let frame: Frame

        /// The names of the controls, visuals, and stacks it holds, in document order.
        public internal(set) var contents: [String]

        /// The room between a stack's contents when a document leaves out `spacing`.
        public static let defaultSpacing: Float = 8

        /// How many stacks may sit inside one another.
        public static let maximumDepth = 16
    }

    /// A `<Scene>` from a document of its own, placed in this one.
    ///
    /// What's in it is measured from its corner, draws with it as one piece, and has names that begin with its
    /// own, such as `mail/icon` for the `icon` of the instance `mail`. A ``UIView`` reports events under those
    /// names, and leaves what's in an instance alone when a game asks for it by one.
    public struct Instance: Sendable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The scene's path, from the document that was read, with `/` between folders.
        public internal(set) var scene: String

        /// Its position, and its size and resize offsets where the document gives them.
        public let frame: Frame

        /// The size the scene was designed at, which the instance has where its frame gives none.
        public internal(set) var size = Size(width: 0, height: 0)

        /// The smallest size the scene lays out at, or `nil` for any. An instance smaller than that has what's
        /// in it run past its edges.
        public internal(set) var minSize: Size?

        /// What the scene lets a game or document change, in the scene's order. Every instance can be given
        /// `shown` and `enabled` too, which aren't listed.
        public internal(set) var properties: [Property] = []

        /// The names of what the scene holds, apart from what's in containers of the scene's.
        public internal(set) var contents: [String] = []

        // How many controls come before it in the document, which is where it's drawn.
        var place: Int

        // The values its document gives the scene's properties.
        var assignments: [PropertyAssignment]

        // Whether the game gives it rows, and it's placed once for each.
        let repeats: Bool

        // The line it's on in the document that places it.
        let line: Int

        /// How many scenes may sit inside one another.
        public static let maximumDepth = 16

        /// How many controls, visuals, and other parts a document may have with every scene in it.
        public static let maximumParts = 10_000
    }

    /// An `<Instance>` that repeats: its scene is placed once for each row a game gives it, in its place in a
    /// stack or grid.
    ///
    /// Give it rows with ``UIView/setRows(_:of:)``. Each is an ``Instance``, named after this and the row, such as
    /// `apps/mail`.
    public struct Repeater: Sendable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The scene's path, from the document that was read, with `/` between folders.
        public let scene: String

        /// What each row can set, in the scene's order. Every row can be given `shown` and `enabled` too, which
        /// aren't listed.
        public let properties: [Property]

        // The stack or grid it's in.
        var container: String

        // Whether its scene has a form or scrolling page, which it can't bring into another.
        let mayHaveForms: Bool
        let mayHaveScrolls: Bool
    }

    /// A page longer than the room it has, which scrolls up and down under it.
    ///
    /// Positions in it are the page's own, from the room's top-left corner while the page is at its
    /// top. The page ends as far below its lowest content as its highest is from the top.
    public struct Scroll: Sendable, Equatable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The room it has: its position, size, and resize offsets.
        public let frame: Frame

        /// The names of the controls, visuals, boxes, stacks, and forms on the page, in document order.
        public internal(set) var contents: [String]
    }

    /// A list down the side of a window, beside its content.
    public struct Sidebar: Sendable, Equatable {
        /// The stable document-local name.
        public let name: String

        /// How wide the sidebar is, in pixels. It sits beside the content, so the window's size
        /// and every position in the document are the content's.
        public let width: Float

        /// What the sidebar's rows are.
        public let content: Content

        /// What a sidebar's rows are.
        ///
        /// The UIScript spec has other kinds of sidebar: rows the host fills, and a sidebar that
        /// holds controls of its own. Hudini reads a sidebar of panes, and refuses the others.
        public enum Content: Sendable, Equatable {
            /// Each row is a pane, in document order. The first starts selected.
            case panes([Pane])
        }

        /// The sidebar's panes, in document order.
        public var panes: [Pane] {
            switch content {
            case let .panes(panes): panes
            }
        }
    }

    /// A set of controls and visuals that a sidebar row shows in place of the other panes'.
    public struct Pane: Sendable, Equatable {
        /// The stable document-local name, which a control's `pane` refers to.
        public let name: String

        /// The text of the pane's sidebar row.
        public let title: String

        /// The names of the controls and visuals the pane holds, in document order.
        public let contents: [String]
    }

    /// What a grid control holds beyond the rules for controls: the size of its cells, and the
    /// controls in them.
    public struct Grid: Sendable, Equatable {
        /// The size of every cell, in pixels. A control in the grid fills its cell.
        public let cellSize: Size

        /// The room between cells, across and down, in pixels.
        public let spacing: Float

        /// The names of the controls the grid holds, in document order, which is the order of
        /// their cells.
        public internal(set) var contents: [String]

        /// The room between cells when a document leaves out `spacing`.
        public static let defaultSpacing: Float = 8

        /// Creates a grid's layout.
        ///
        /// Each parameter sets the property of the same name.
        public init(cellSize: Size, spacing: Float = defaultSpacing, contents: [String]) {
            self.cellSize = cellSize
            self.spacing = spacing
            self.contents = contents
        }

        /// How many columns of cells fit across `width`.
        public func columns(across width: Float) -> Int {
            guard width >= cellSize.width else {
                return 0
            }
            return Int((width + spacing) / (cellSize.width + spacing))
        }

        /// How many cells fit in a grid of this size: as many columns as fit across, in as many
        /// rows as fit down.
        public func capacity(width: Float, height: Float) -> Int {
            // A little over, so a grid made exactly as tall as its rows never loses one to rounding.
            let rows = height >= cellSize.height ? Int((height + spacing) / (cellSize.height + spacing) + 0.001) : 0
            return columns(across: width) * rows
        }

        /// Where the cell at `index` sits, relative to the grid's top-left corner, in a grid
        /// `width` wide. Cells run from the left, row after row.
        public func cell(at index: Int, width: Float) -> Rectangle {
            let columns = max(1, columns(across: width))
            return Rectangle(
                x: Float(index % columns) * (cellSize.width + spacing),
                y: Float(index / columns) * (cellSize.height + spacing),
                width: cellSize.width,
                height: cellSize.height
            )
        }
    }

    /// An editable window title, as an address bar is.
    public struct TitleField: Sendable, Equatable {
        /// The stable document-local name, which a submitted edit reports.
        public let name: String

        /// The text shown while the title is empty.
        public let placeholder: String?
    }

    /// A control described by a UIScript document.
    public struct Control: Sendable {
        /// The stable document-local name.
        public internal(set) var name: String

        /// The control category.
        public let type: ControlType

        /// An optional legacy identifier retained for `.uis` conversion or host use.
        public let legacyID: Int?

        /// The control's position and optional size and resize offsets.
        public let frame: Frame

        /// The name of a style in the document's styles.
        public internal(set) var style: String?

        /// Literal or localized text displayed by the control.
        public internal(set) var text: Text?

        /// Literal or localized guidance displayed while a text field or text area is empty, or a
        /// popup has nothing picked.
        public internal(set) var placeholder: Text?

        /// The name of an image in `resources.images`: a button's, or a checkbox's box while it's
        /// unchecked.
        public internal(set) var image: String?

        /// The name of the image a checkbox's box shows while it's checked, or `nil` for a drawn
        /// box. A checkbox has both images or neither.
        public internal(set) var checkedImage: String?

        /// The name of a localized string in `resources.strings`.
        public internal(set) var tooltip: String?

        /// The most characters a text field or text area accepts.
        public let maximumLength: Int?

        /// Whether a text field or text area only displays text.
        public let isReadOnly: Bool

        /// Whether a text field hides its text behind a mask character.
        public let isSecure: Bool

        /// Whether clicking an item in a list selects it.
        public let isSelectable: Bool

        /// How text sits within its control. A button's is centered unless its document says otherwise, and
        /// every other control's is at the left.
        public let alignment: TextAlignment

        /// What a text, formatted text, or button does with text wider than it is, or `nil` to let
        /// it run past the edge.
        public let overflow: TextOverflow?

        /// The values a slider or progress bar covers, or `nil` for the default of 0 to 1.
        public let valueRange: ClosedRange<Float>?

        /// The step a slider's value snaps to, counted from the bottom of its range, or `nil` for
        /// any value in the range.
        public let step: Float?

        /// Whether a text area stays at its last line when its text changes while it shows it.
        public let follows: Bool

        /// A grid's cell size, spacing, and the controls it holds, or `nil` for every other control.
        public internal(set) var grid: Grid?

        /// Whether the control stays hidden until the host shows it.
        public let isInitiallyHidden: Bool
    }
}

/// Errors raised while reading or validating a UIScript document.
public enum UIScriptError: Error, LocalizedError, Sendable, Equatable {
    /// The document is not UTF-8.
    case unsupportedEncoding

    /// The document declares a DOCTYPE, which UIScript does not allow.
    case doctypeNotAllowed

    /// The document is not well-formed XML.
    case malformed(line: Int, column: Int)

    /// A `.uis` file has broken syntax.
    case malformedUIS(line: Int, reason: String)

    /// The root element is not ``UIScript``.
    case invalidRoot(String)

    /// The document's version is newer than this reader supports.
    case unsupportedVersion(Int)

    /// An appearance document's root element is not ``Appearance``.
    case invalidAppearanceRoot(String)

    /// An appearance document declares a version newer than this reader supports.
    case unsupportedAppearanceVersion(Int)

    /// An element that doesn't belong in an appearance, or that isn't directly under its root. An
    /// appearance holds `Image`, `Style`, `Font`, `Fonts`, and `ScrollBar`.
    case unexpectedAppearanceElement(String, line: Int)

    /// The document names something in `requires` that this reader doesn't know.
    ///
    /// No `requires` names are defined today besides the retired ones, so an
    /// unknown one comes from a newer spec or a mistake.
    case unsupportedFeature(String)

    /// An element is not part of the format.
    case unknownElement(String, line: Int)

    /// An element appears inside one that holds nothing, or inside an element that is itself
    /// inside another.
    case unexpectedNesting(String, line: Int)

    /// A tab or pane holds something other than controls, visuals, and forms, a form holds something
    /// other than controls and visuals, or a grid holds something other than controls, or another
    /// grid.
    case invalidChild(String, parent: String, line: Int)

    /// A control in a grid has a position, size, or edge offset of its own. The grid places it in
    /// a cell.
    case placedGridControl(owner: String, attribute: String, line: Int)

    /// A grid holds more controls than its cells fit. A grid doesn't scroll.
    case gridOverflow(grid: String, holds: Int, fits: Int)

    /// A sidebar holds anything, or has no panes. A sidebar's rows are the document's panes.
    case unsupportedSidebar(line: Int)

    /// Something in a stack has a position or edge offset. The stack places it.
    case placedStackContent(owner: String, attribute: String, line: Int)

    /// A stack in no other has no width, from `width` or from left and right edge offsets.
    case missingStackWidth(owner: String)

    /// A stack sits inside more stacks than ``UIScript/Stack/maximumDepth`` allows.
    case stacksTooDeep(name: String, line: Int)

    /// A scrolling page is on another one.
    case nestedScroll(line: Int)

    /// Something on a scrolling page has an `edgeOffsetBottom`. A page is as long as its contents, so it
    /// has no bottom edge to measure from.
    case bottomOffsetInScroll(owner: String, line: Int)

    /// Something on a scrolling page has a `centerOffsetY`. A page is as long as its contents, so it has no
    /// middle to measure from.
    case centerOffsetInScroll(owner: String, line: Int)

    /// A box goes around a stack that isn't on the same scrolling page as the box.
    case boxAcrossScroll(box: String, stack: String)

    /// A document has panes but no sidebar to switch them.
    case panesWithoutSidebar(line: Int)

    /// A pane holds controls and is also named by a control's `pane`. A pane uses one form.
    case paneUsesBothForms(pane: String)

    /// A control inside a tab, pane, form, or stack names a pane, which would put it in two of them.
    case containedControlNamesPane(owner: String, line: Int)

    /// A form or stack has `pane`. One in a pane goes inside the `Pane`.
    case paneAttributeOnForm(form: String, line: Int)

    /// A form's `submit` doesn't name a button in the form.
    case invalidFormSubmit(form: String, submit: String)

    /// A form's `default` or `cancel` doesn't name a button in the form.
    case invalidFormButton(form: String, attribute: String, button: String)

    /// A document places a scene, and the game gave no way to read one, with the `loadScene` of
    /// ``UIScript/init(data:appearance:loadScene:)``.
    case noSceneLoader(scene: String, line: Int)

    /// A scene that a document places couldn't be read.
    case unreadableScene(String, reason: String, line: Int)

    /// A document places one that describes something other than a scene, such as a window.
    case notAScene(String, line: Int)

    /// A scene places itself, or one that does. The paths go from it to itself.
    case recursiveScene([String], line: Int)

    /// A scene sits inside more scenes than ``UIScript/Instance/maximumDepth`` allows.
    case scenesTooDeep(String, line: Int)

    /// A document has more in it, with every scene, than ``UIScript/Instance/maximumParts`` allows.
    case tooManyParts(line: Int)

    /// An instance in a `Form` or on a `Scroll` places a scene that has one too, and neither holds another.
    case nestedByInstance(String, instance: String, scene: String, line: Int)

    /// An instance that repeats isn't in a stack or grid, so its rows would have nowhere to go.
    case repeatsOutsideStackOrGrid(String, line: Int)

    /// A name has a `/`, which is kept for what's in an instance.
    case nameWithSlash(String, line: Int)

    /// A `<Property>` is in a document that isn't a scene, so nothing could set it.
    case propertyOutsideScene(line: Int)

    /// A property has a name with a `.`, or `shown` or `enabled`, which every instance has already.
    case invalidPropertyName(String, line: Int)

    /// A property's `sets` names nothing in its scene, or a part that it doesn't have.
    case invalidPropertyTarget(property: String, sets: String, line: Int)

    /// A document sets a property that the scene it places doesn't have.
    case unknownProperty(String, scene: String, line: Int)

    /// A document sets the same property of an instance twice.
    case propertySetTwice(String, instance: String, line: Int)

    /// A document gives a property something other than what it takes, such as words for a slider's value, or
    /// the name of an image the document doesn't have.
    case invalidPropertyValue(property: String, value: String, kind: UIScript.Property.Kind, line: Int)

    /// A scene that the document places is refused, for the reason given. The path is the scene's.
    indirect case inScene(String, UIScriptError)

    /// A form in a scene has a `default` or `cancel`. A scene can't know whether what it's placed in may take
    /// Enter or Escape.
    case formKeyInScene(form: String, attribute: String)

    /// A form in a panel has a `default` or `cancel`. A panel is always there, so it would take Enter or
    /// Escape from the game.
    case formKeyInPanel(form: String, attribute: String)

    /// A form in a drawer has a `default` or `cancel`. The game goes on beside a drawer, and may have opened it
    /// itself, so it would take Enter or Escape from the game.
    case formKeyInDrawer(form: String, attribute: String)

    /// A form in a shell that isn't modal has a `default` or `cancel`. That shell is always there, as a panel
    /// is, so it would take Enter or Escape from the game.
    case formKeyInShell(form: String, attribute: String)

    /// A control has `tab`. Tabs only nest: their controls go inside the `Tab`.
    case tabAttributeOnControl(owner: String, line: Int)

    /// No toolbar item names a tab, so it could never be shown.
    case tabWithoutItem(String)

    /// More than one toolbar item names a tab.
    case tabWithSeveralItems(String)

    /// Text appears outside of an attribute.
    case unexpectedText(line: Int)

    /// A required element is absent.
    case missingElement(String)

    /// Two elements appear that a document may only have one of, such as `Window` and `Panel`.
    case conflictingElements(first: String, second: String, line: Int)

    /// An element appears in a document that describes a scene, which can't have it.
    case notAllowedInScene(String, line: Int)

    /// An element appears in a document that describes a panel, which can't have it.
    case notAllowedInPanel(String, line: Int)

    /// An element appears in a document that describes a drawer, which can't have it.
    case notAllowedInDrawer(String, line: Int)

    /// A title field appears in a document that describes a shell, which has no title to edit.
    case notAllowedInShell(String, line: Int)

    /// An element that may appear once appears again.
    case duplicateElement(String, line: Int)

    /// An element lacks a required attribute.
    case missingAttribute(element: String, attribute: String, line: Int)

    /// An attribute's value cannot be used.
    case invalidAttribute(element: String, attribute: String, value: String, line: Int)

    /// An element has two attributes that cannot be used together.
    case conflictingAttributes(element: String, first: String, second: String, line: Int)

    /// The initial window size has a nonpositive dimension.
    case invalidWindowSize

    /// The minimum window size has a nonpositive dimension or exceeds the window size.
    case invalidMinimumWindowSize

    /// A style has a nonpositive font size.
    case invalidFontSize(style: String)

    /// Two controls, visuals, title bar elements, tabs, or panes share a name, or two resources of
    /// a kind do.
    case duplicateName(String)

    /// An image resource has neither a path nor an asset ID.
    case invalidImageResource(image: String)

    /// An image resource has a state count other than one, four, or six.
    case invalidStateCount(image: String)

    /// An image is attached to a control other than a button or checkbox.
    case invalidImage(owner: String)

    /// A control has an `overflow` it can't follow: any on a control other than a text, formatted
    /// text, or button, or `wrap` on a button.
    case invalidOverflow(owner: String, value: String)

    /// A `checkedImage` is attached to a control other than a checkbox.
    case invalidCheckedImage(owner: String)

    /// A checkbox has only one of `image` and `checkedImage`, so its box would change looks or stay
    /// the same when it's checked.
    case unpairedCheckboxImage(owner: String)

    /// A control other than a button with an image, or a visual without one, leaves out its width
    /// or height.
    case missingSize(owner: String)

    /// A visual or control has a negative frame size.
    case invalidFrame(owner: String)

    /// A name refers to a missing resource or style.
    case unknownReference(owner: String, property: String, reference: String)

    /// A placeholder is attached to a control other than a text field, text area, or popup.
    case invalidPlaceholder(owner: String)

    /// A maximum length is not positive or is attached to a control other than a text field or
    /// text area.
    case invalidMaximumLength(owner: String)

    /// A control other than a text field or text area is marked read-only.
    case invalidReadOnly(owner: String)

    /// `follows` appears on a control other than a text area.
    case invalidFollows(owner: String)

    /// `secure` appears on a control other than a text field.
    case invalidSecure(owner: String)

    /// `selectable` appears on a control other than a list.
    case invalidSelectable(owner: String)

    /// A control has `scrolls` or `direction`, which scrolled a list or text area by hand before
    /// they had scroll bars of their own. The spec dropped both on 2026-11-24.
    case retiredScrolling(owner: String)

    /// A value range is empty, or is attached to a control other than a slider or progress bar.
    case invalidValueRange(owner: String)

    /// A step isn't above 0, is more than its slider's range, or is on a control other than a
    /// slider.
    case invalidStep(owner: String)

    /// A menu holds another menu. Submenus are part of the spec, but Hudini doesn't read them yet.
    case unsupportedSubmenu(menu: String, line: Int)

    /// A status item's document has menus, controls, or visuals. A status item is a button, and
    /// holds nothing.
    case unsupportedStatusItem(String, line: Int)

    /// An appearance has two `<Theme>`s for the same look: two with no `mode`, or two with the
    /// same one.
    case duplicateTheme(mode: String?, line: Int)

    /// An element appears in a document that describes a status item, which has no title bar or
    /// sidebar.
    case notAllowedInStatusItem(String, line: Int)

    /// A status item has neither a `title` nor an `image`, so the bar would show nothing.
    case statusItemWithoutTitleOrImage(String)

    /// An item or separator inside a menu also names a menu with `menu`, which only a flat one
    /// does.
    case nestedMenuEntryNamesMenu(line: Int)

    /// A menu holds items or separators and is also named by a flat one's `menu`. A menu uses one
    /// form or the other.
    case menuUsesBothForms(menu: String)

    /// Two of the bar's menus, or two items in one menu, share a hotkey, ignoring case. `place`
    /// says which.
    case duplicateHotkey(String, in: String)

    /// Two menu items share a shortcut, ignoring case.
    case duplicateShortcut(String)

    /// A message that names the problem and, where it has one, the line it's on.
    public var errorDescription: String? {
        switch self {
        case .unsupportedEncoding:
            "UIScript and appearance documents must be UTF-8."
        case .doctypeNotAllowed:
            "UIScript and appearance documents must not declare a DOCTYPE."
        case let .malformed(line, column):
            "The document is not well-formed XML near line \(line), column \(column)."
        case let .malformedUIS(line, reason):
            ".uis line \(line): \(reason)"
        case let .invalidRoot(name):
            "UIScript root element must be 'UIScript', not '\(name)'."
        case let .unsupportedVersion(version):
            "UIScript version \(version) is newer than this reader supports (\(UIScript.supportedVersion)). Update Hudini to load this document."
        case let .invalidAppearanceRoot(name):
            "Appearance root element must be 'Appearance', not '\(name)'."
        case let .unsupportedAppearanceVersion(version):
            "Appearance version \(version) is newer than this reader supports (\(Appearance.supportedVersion)). Update Hudini to load it."
        case let .unexpectedAppearanceElement(name, line):
            "Appearance line \(line): '\(name)' doesn't belong there. An appearance holds 'Image', 'Style', 'Font', 'Fonts', 'ScrollBar', and 'Theme', directly under its root."
        case let .unsupportedFeature(feature):
            "UIScript document requires '\(feature)', which this reader doesn't know. Remove it from the document's requires, or use a reader that knows it."
        case let .unknownElement(name, line):
            UIScript.retiredElements.contains(name)
                ? "UIScript line \(line): element '\(name)' was removed from UIScript on 2026-12-10."
                : "UIScript line \(line): element '\(name)' is not supported."
        case let .unexpectedNesting(name, line):
            "UIScript line \(line): element '\(name)' can't be nested there. Only a 'Tab', a 'Pane', a 'Form', a 'Scroll', a stack, a 'Grid', or a 'Menu' holds elements."
        case let .invalidChild(name, "Grid", line):
            "UIScript line \(line): a 'Grid' holds controls other than grids, not '\(name)'."
        case let .invalidChild(name, "Form", line):
            "UIScript line \(line): a 'Form' holds controls, visuals, stacks, and a 'Scroll', not '\(name)'."
        case let .invalidChild("Form", "Scroll", line):
            "UIScript line \(line): the 'Scroll' is in a form, so it can't hold another 'Form'."
        case let .nestedScroll(line):
            "UIScript line \(line): a 'Scroll' can't be inside another."
        case let .bottomOffsetInScroll(owner, line):
            "UIScript line \(line): '\(owner)' is on a scrolling page, which is as long as its contents, so it can't have 'edgeOffsetBottom'."
        case let .centerOffsetInScroll(owner, line):
            "UIScript line \(line): '\(owner)' is on a scrolling page, which is as long as its contents, so it can't have 'centerOffsetY'."
        case let .boxAcrossScroll(box, stack):
            "UIScript box '\(box)' goes around '\(stack)', so both belong on the same 'Scroll', or both outside one."
        case let .invalidChild(name, "VStack", line), let .invalidChild(name, "HStack", line):
            "UIScript line \(line): a stack holds controls, visuals, and other stacks, not '\(name)'."
        case let .placedStackContent(owner, attribute, line):
            "UIScript line \(line): '\(owner)' is in a stack, which places it, so it can't have '\(attribute)'."
        case let .missingStackWidth(owner):
            "UIScript stack '\(owner)' needs a width, or both edgeOffsetLeft and edgeOffsetRight."
        case let .stacksTooDeep(name, line):
            "UIScript line \(line): stack '\(name)' is inside too many others. Stacks go up to \(UIScript.Stack.maximumDepth) deep."
        case let .invalidChild(name, parent, line):
            "UIScript line \(line): a '\(parent)' holds controls, visuals, stacks, forms, and a 'Scroll', not '\(name)'."
        case let .placedGridControl(owner, attribute, line):
            "UIScript line \(line): '\(owner)' is in a grid, which places it in a cell, so it can't have '\(attribute)'."
        case let .gridOverflow(grid, holds, fits):
            "Grid '\(grid)' holds \(holds) controls, but its cells fit \(fits). A grid doesn't scroll, so make it larger or its cells smaller."
        case let .unsupportedSidebar(line):
            "UIScript line \(line): a 'Sidebar' lists the document's panes, so it needs at least one, and holds nothing itself."
        case let .panesWithoutSidebar(line):
            "UIScript line \(line): panes need a 'Sidebar' to switch them."
        case let .paneUsesBothForms(pane):
            "Pane '\(pane)' holds controls and is also named by a control's 'pane'. A pane uses one form or the other."
        case let .containedControlNamesPane(owner, line):
            "UIScript line \(line): '\(owner)' is inside a tab, pane, form, or stack, so it can't also name a 'pane'."
        case let .paneAttributeOnForm(form, line):
            "UIScript line \(line): '\(form)' has 'pane'. Put it inside the 'Pane' instead."
        case let .invalidFormSubmit(form, submit):
            "Form '\(form)' submits with '\(submit)', which isn't a button in the form."
        case let .invalidFormButton(form, attribute, button):
            "Form '\(form)' has '\(button)' as its \(attribute), which isn't a button in the form."
        case let .noSceneLoader(scene, line):
            "UIScript line \(line): '\(scene)' can't be placed, since the game gave no way to read scenes."
        case let .unreadableScene(scene, reason, line):
            "UIScript line \(line): couldn't read the scene '\(scene)': \(reason)"
        case let .notAScene(scene, line):
            "UIScript line \(line): '\(scene)' doesn't have a 'Scene', so it can't be placed."
        case let .recursiveScene(scenes, line):
            "UIScript line \(line): a scene can't be inside itself: \(scenes.map { "'\($0)'" }.joined(separator: " places "))."
        case let .scenesTooDeep(scene, line):
            "UIScript line \(line): '\(scene)' is inside more than \(UIScript.Instance.maximumDepth) scenes."
        case let .tooManyParts(line):
            "UIScript line \(line): with this scene, the document has more than \(UIScript.Instance.maximumParts) parts."
        case let .nestedByInstance(element, instance, scene, line):
            "UIScript line \(line): '\(instance)' is in a '\(element)', which can't hold another, and '\(scene)' has one."
        case let .repeatsOutsideStackOrGrid(name, line):
            "UIScript line \(line): '\(name)' repeats, so it has to be in a stack or grid, which gives each row a place."
        case let .nameWithSlash(name, line):
            "UIScript line \(line): the name '\(name)' has a '/', which is kept for what's in an instance."
        case let .propertyOutsideScene(line):
            "UIScript line \(line): only a document with a 'Scene' can have a 'Property'."
        case let .invalidPropertyName(name, line):
            "UIScript line \(line): a property can't be named '\(name)'. Every instance has 'shown' and 'enabled', and a name can't have a '.'."
        case let .invalidPropertyTarget(property, sets, line):
            "UIScript line \(line): the property '\(property)' sets '\(sets)', which isn't something in the scene that can be set."
        case let .unknownProperty(property, scene, line):
            "UIScript line \(line): '\(scene)' has no property '\(property)'."
        case let .propertySetTwice(property, instance, line):
            "UIScript line \(line): '\(instance)' sets '\(property)' twice."
        case let .invalidPropertyValue(property, value, kind, line):
            "UIScript line \(line): '\(property)' can't be '\(value)'. It takes \(kind.valueDescription)."
        case let .inScene(scene, error):
            "In the scene '\(scene)': \(error.localizedDescription)"
        case let .formKeyInScene(form, attribute):
            "Form '\(form)' has a \(attribute), which only a window's form takes. A scene can't know what else wants the key."
        case let .formKeyInPanel(form, attribute):
            "Form '\(form)' has a \(attribute), which only a window's form takes. In a panel it would take the key from the game."
        case let .formKeyInDrawer(form, attribute):
            "Form '\(form)' has a \(attribute), which only a window's form takes. In a drawer it would take the key from the game."
        case let .formKeyInShell(form, attribute):
            "Form '\(form)' has a \(attribute), which only a modal shell's form takes. In any other it would take the key from the game."
        case let .tabAttributeOnControl(owner, line):
            "UIScript line \(line): '\(owner)' has 'tab'. A tab holds its controls, so put it inside the 'Tab'."
        case let .tabWithoutItem(tab):
            "Tab '\(tab)' needs a toolbar item that names it with 'tab', or it can never be shown."
        case let .tabWithSeveralItems(tab):
            "Tab '\(tab)' is named by more than one toolbar item. Each tab has exactly one."
        case let .unexpectedText(line):
            "Line \(line): text must be written in an attribute."
        case .missingElement("Window"):
            "UIScript document needs a 'Window', a 'Panel', a 'Drawer', a 'Shell', a 'Scene', or a 'StatusItem' element."
        case let .missingElement(name):
            "UIScript document needs a '\(name)' element."
        case let .conflictingElements(first, second, line):
            "UIScript line \(line): a document can't have both '\(first)' and '\(second)'."
        case let .notAllowedInScene(name, line):
            "UIScript line \(line): a scene has no title bar, tabs, sidebar, or menus, so it can't have '\(name)'."
        case let .notAllowedInPanel(name, line):
            "UIScript line \(line): a panel has no title bar or sidebar, so it can't have '\(name)'."
        case let .notAllowedInDrawer(name, line):
            "UIScript line \(line): a drawer has no title, sidebar, or menus, so it can't have '\(name)'."
        case let .notAllowedInShell(name, line):
            "UIScript line \(line): a shell has no title, so it can't have '\(name)'."
        case let .duplicateElement(name, line):
            "Line \(line): only one '\(name)' element is allowed."
        case let .missingAttribute(element, attribute, line):
            "Line \(line): '\(element)' needs a '\(attribute)' attribute."
        case let .invalidAttribute(element, attribute, value, line):
            "Line \(line): '\(element)' cannot use '\(value)' for '\(attribute)'."
        case let .conflictingAttributes(element, first, second, line):
            "UIScript line \(line): '\(element)' cannot have both '\(first)' and '\(second)'."
        case .invalidWindowSize:
            "UIScript window size must be positive."
        case .invalidMinimumWindowSize:
            "UIScript minimum window size must be positive and no larger than the window size."
        case let .invalidFontSize(style):
            "The font size for style '\(style)' must be positive."
        case let .duplicateName(name):
            "The name '\(name)' is used more than once."
        case let .invalidImageResource(image):
            "Image '\(image)' needs a 'path' or an 'assetID'."
        case let .invalidStateCount(image):
            "The state count for image '\(image)' must be 1, 4, or 6."
        case let .invalidImage(owner):
            "UIScript image for '\(owner)' requires a button or checkbox control."
        case let .invalidCheckedImage(owner):
            "UIScript checked image for '\(owner)' requires a checkbox control."
        case let .invalidOverflow(owner, value):
            "UIScript control '\(owner)' can't have overflow '\(value)'. Text and FormattedText wrap or shorten, and a Button only shortens."
        case let .unpairedCheckboxImage(owner):
            "UIScript checkbox '\(owner)' needs both image and checkedImage, or neither."
        case let .missingSize(owner):
            "UIScript control '\(owner)' needs a width and height. Only a button or visual with an image can take them from it."
        case let .invalidFrame(owner):
            "UIScript frame for '\(owner)' cannot have a negative size."
        case let .unknownReference(owner, property, reference):
            "The \(property) for '\(owner)' refers to unknown '\(reference)'."
        case let .invalidPlaceholder(owner):
            "UIScript placeholder for '\(owner)' requires a text field, text area, or popup control."
        case let .invalidMaximumLength(owner):
            "UIScript maximum length for '\(owner)' must be positive and requires a text field or text area control."
        case let .invalidReadOnly(owner):
            "UIScript readOnly for '\(owner)' requires a text field or text area control."
        case let .invalidFollows(owner):
            "UIScript follows for '\(owner)' requires a text area control."
        case let .invalidSecure(owner):
            "UIScript secure for '\(owner)' requires a text field control."
        case let .invalidSelectable(owner):
            "UIScript selectable for '\(owner)' requires a list control."
        case let .retiredScrolling(owner):
            "UIScript '\(owner)' has scrolls or direction. Lists and text areas show their own scroll bars, so nothing scrolls them by hand any more; remove it."
        case let .invalidStep(owner):
            "UIScript step for '\(owner)' must be above 0 and no more than its range, and requires a slider."
        case let .invalidValueRange(owner):
            "UIScript value range for '\(owner)' must have minValue below maxValue and requires a slider or progress bar."
        case let .unsupportedSubmenu(menu, line):
            "UIScript line \(line): menu '\(menu)' holds another menu. Submenus are part of UIScript, but Hudini doesn't read them yet."
        case let .unsupportedStatusItem(name, line):
            "UIScript line \(line): status item '\(name)' is a button, so its document has no menus, controls, or visuals."
        case let .duplicateTheme(mode?, line):
            "Appearance line \(line): only one 'Theme' with mode '\(mode)' is allowed."
        case let .duplicateTheme(nil, line):
            "Appearance line \(line): only one 'Theme' without a mode is allowed."
        case let .notAllowedInStatusItem(name, line):
            "UIScript line \(line): a status item has no title bar or sidebar, so it can't have '\(name)'."
        case let .statusItemWithoutTitleOrImage(name):
            "Status item '\(name)' needs a 'title', an 'image', or both."
        case let .nestedMenuEntryNamesMenu(line):
            "UIScript line \(line): an item or separator inside a 'Menu' can't also name one with 'menu'."
        case let .menuUsesBothForms(menu):
            "Menu '\(menu)' holds items and is also named by an item's 'menu'. Use one form or the other."
        case let .duplicateHotkey(hotkey, place):
            "The hotkey '\(hotkey)' is used more than once in \(place)."
        case let .duplicateShortcut(shortcut):
            "The shortcut '\(shortcut)' is used by more than one menu item."
        }
    }
}

extension UIScript.TextAlignment {
    /// How far from the left of `room` pixels to start something `width` pixels wide.
    func offset(ofWidth width: Int, in room: Int) -> Int {
        switch self {
        case .left: 0
        case .center: (room - width) / 2
        case .right: room - width
        }
    }
}
