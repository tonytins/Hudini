import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
import Raylib

/// Reads the XML form of a UIScript document, or of an appearance, into the model, without
/// validating references.
enum UIScriptParser {
    static func parse(_ data: Data) throws -> UIScript {
        let (root, elements) = try collect(data, kind: .uiScript)
        try refuseSlashes(in: elements)
        return try buildScript(root: root, elements: elements)
    }

    // `mail/icon` is the `icon` in the instance `mail`, and a resource of a scene's is kept under its path.
    private static func refuseSlashes(in elements: [Element]) throws {
        for element in elements {
            if let name = element.attributes["name"], name.contains("/") {
                throw UIScriptError.nameWithSlash(name, line: element.line)
            }
            try refuseSlashes(in: element.children)
        }
    }

    static func parseAppearance(_ data: Data) throws -> Appearance {
        let (root, elements) = try collect(data, kind: .appearance)
        return try buildAppearance(root: root, elements: elements)
    }

    // Checks what the XML parser can't, parses, and returns the root and the elements under it.
    private static func collect(_ data: Data, kind: DocumentKind) throws -> (root: Element, elements: [Element]) {
        // Encodings such as UTF-16 hold zero bytes and could hide a DOCTYPE from the check below.
        guard !data.contains(0), String(data: data, encoding: .utf8) != nil else {
            throw UIScriptError.unsupportedEncoding
        }
        // XMLParser expands internal entities without telling its delegate, so a
        // document must not be able to declare any.
        guard data.range(of: Data("<!DOCTYPE".utf8)) == nil else {
            throw UIScriptError.doctypeNotAllowed
        }

        let collector = ElementCollector(kind: kind)
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = collector
        let succeeded = parser.parse()
        if let failure = collector.failure {
            throw failure
        }
        guard succeeded, let root = collector.root else {
            throw UIScriptError.malformed(line: parser.lineNumber, column: parser.columnNumber)
        }
        return (root, collector.elements)
    }

    private static func buildAppearance(root: Element, elements: [Element]) throws -> Appearance {
        let rootReader = AttributeReader(root)
        let version = try rootReader.integer("version") ?? 1
        var images: [String: UIScript.ImageResource] = [:]
        var styles: [String: UIScript.Style] = [:]
        var scrollBar: Appearance.ScrollBar?
        var fonts: [String: UIScript.FontResource] = [:]
        var themeFonts: Appearance.ThemeFonts?
        var themes: [Appearance.Theme] = []
        var ignoredAttributes = rootReader.unusedAttributes()

        for element in elements {
            let reader = AttributeReader(element)
            switch element.name {
            case "Image":
                let name = try reader.requiredString("name")
                guard images[name] == nil else {
                    throw UIScriptError.duplicateName(name)
                }
                images[name] = try makeImage(reader)
            case "Style":
                let name = try reader.requiredString("name")
                guard styles[name] == nil else {
                    throw UIScriptError.duplicateName(name)
                }
                styles[name] = try makeStyle(reader, allowsNamedFont: true)
            case "Font":
                let name = try reader.requiredString("name")
                guard !Appearance.reservedFontNames.contains(name) else {
                    throw reader.invalid("name", name)
                }
                guard fonts[name] == nil else {
                    throw UIScriptError.duplicateName(name)
                }
                fonts[name] = try makeFont(reader)
            case "Fonts":
                guard themeFonts == nil else {
                    throw UIScriptError.duplicateElement("Fonts", line: element.line)
                }
                themeFonts = Appearance.ThemeFonts(default: reader.string("default"), monospace: reader.string("monospace"), title: reader.string("title"))
            case "ScrollBar":
                guard scrollBar == nil else {
                    throw UIScriptError.duplicateElement("ScrollBar", line: element.line)
                }
                scrollBar = try makeScrollBar(reader)
            case "Theme":
                let theme = try makeTheme(reader)
                guard !themes.contains(where: { $0.mode == theme.mode }) else {
                    throw UIScriptError.duplicateTheme(mode: theme.mode?.rawValue, line: element.line)
                }
                themes.append(theme)
            default:
                throw UIScriptError.unexpectedAppearanceElement(element.name, line: element.line)
            }
            ignoredAttributes += reader.unusedAttributes()
        }
        return Appearance(
            version: version,
            images: images,
            styles: styles,
            scrollBar: scrollBar,
            fonts: fonts,
            themeFonts: themeFonts,
            themes: themes,
            ignoredAttributes: ignoredAttributes
        )
    }

    private static func makeTheme(_ reader: AttributeReader) throws -> Appearance.Theme {
        var mode: Appearance.Theme.Mode?
        if let value = reader.string("mode") {
            guard let named = Appearance.Theme.Mode(rawValue: value) else {
                throw reader.invalid("mode", value)
            }
            mode = named
        }
        var colors: [Appearance.Theme.ColorName: Color] = [:]
        for name in Appearance.Theme.ColorName.allCases {
            colors[name] = try reader.color(name.rawValue)
        }
        var textSizes: [Appearance.Theme.SizeName: Int] = [:]
        for name in Appearance.Theme.SizeName.allCases {
            if let size = try reader.integer(name.attribute) {
                guard size > 0 else {
                    throw reader.invalid(name.attribute, String(size))
                }
                textSizes[name] = size
            }
        }
        let cornerRadius = try reader.number("cornerRadius")
        if let cornerRadius, cornerRadius < 0 {
            throw reader.invalid("cornerRadius", reader.string("cornerRadius") ?? "")
        }
        return Appearance.Theme(
            mode: mode,
            colors: colors,
            textSizes: textSizes,
            cornerRadius: cornerRadius,
            fontSpacing: try reader.number("fontSpacing")
        )
    }

    private static func makeFont(_ reader: AttributeReader) throws -> UIScript.FontResource {
        let path = try reader.requiredString("path")
        guard let size = try reader.integer("size") else {
            throw reader.missing("size")
        }
        guard size > 0 else {
            throw reader.invalid("size", String(size))
        }
        return UIScript.FontResource(path: path, size: size)
    }

    private static func makeScrollBar(_ reader: AttributeReader) throws -> Appearance.ScrollBar {
        // A packed slider image draws the track and thumb, and sets the bar's width, by itself.
        let slider = reader.string("slider")
        if slider != nil {
            for other in ["thumb", "track", "thumbCap", "width"] where reader.string(other) != nil {
                throw reader.conflicting("slider", other)
            }
        }
        let width = try reader.number("width") ?? Appearance.defaultScrollBarWidth
        guard width > 0 else {
            throw reader.invalid("width", reader.string("width") ?? "")
        }
        let thumbCap = try reader.number("thumbCap") ?? 0
        guard thumbCap >= 0 else {
            throw reader.invalid("thumbCap", reader.string("thumbCap") ?? "")
        }
        return Appearance.ScrollBar(
            width: width,
            up: reader.string("up"),
            down: reader.string("down"),
            thumb: reader.string("thumb"),
            thumbCap: thumbCap,
            track: reader.string("track"),
            slider: slider
        )
    }

    private static func makeImage(_ reader: AttributeReader) throws -> UIScript.ImageResource {
        UIScript.ImageResource(
            path: reader.string("path"),
            assetID: reader.string("assetID"),
            stateCount: try reader.integer("stateCount") ?? 1
        )
    }

    private static func buildScript(root: Element, elements: [Element]) throws -> UIScript {
        let rootReader = AttributeReader(root)
        let version = try rootReader.integer("version") ?? 1
        let requiredFeatures = rootReader.string("requires")?
            .split(whereSeparator: \.isWhitespace)
            .map(String.init) ?? []

        var window: UIScript.Window?
        // The element that gave the window, or what takes its place, so a second one reports both names.
        var windowElement: Element?
        var role = UIScript.Role.window
        var titleFieldLine = 0
        // The first title bar, tab, sidebar, or pane element, which a panel refuses wherever it
        // appears.
        var firstWindowOnlyElement: Element?
        var images: [String: UIScript.ImageResource] = [:]
        var strings: [String: UIScript.StringResource] = [:]
        var styles: [String: UIScript.Style] = [:]
        var visuals: [UIScript.Visual] = []
        var boxes: [UIScript.Box] = []
        var controls: [UIScript.Control] = []
        var toolbarItems: [UIScript.ToolbarItem] = []
        var titleField: UIScript.TitleField?
        var tabs: [UIScript.Tab] = []
        var forms: [UIScript.Form] = []
        var stacks: [UIScript.Stack] = []
        var scrolls: [UIScript.Scroll] = []
        var instances: [UIScript.Instance] = []
        var propertyDeclarations: [UIScript.PropertyDeclaration] = []
        var sidebarElement: Element?
        var sidebarName = ""
        var sidebarWidth: Float = 0
        // Panes in document order, with the element each came from and whether it holds anything.
        var panes: [(pane: UIScript.Pane, element: Element)] = []
        // The controls that name a pane with `pane`, in document order.
        var flatPaneControls: [(control: String, pane: String)] = []
        // Menus in document order, with whether each holds anything, and the items and separators
        // that join a menu by naming it with `menu`.
        var menus: [(menu: UIScript.Menu, holdsEntries: Bool)] = []
        var flatMenuEntries: [(entry: UIScript.Menu.Entry, menu: String, owner: String)] = []
        // The first menu, control, or visual, which a status item refuses.
        var firstContentElement: Element?
        var ignoredAttributes = rootReader.unusedAttributes()

        // Reads a visual, box, control, stack, form, scroll, or instance, directly under the root or inside
        // `container`, a tab, pane, form, scroll, stack, or grid, and returns its name. A form or scroll
        // holds what a tab does, except another of its kind, however deep, which `isInForm` and
        // `isInScroll` say. A grid holds the controls in its cells, which follow it
        // in `controls` and take `cellSize` for their size. `stackDepth` counts the stacks around it.
        func readContent(
            _ element: Element,
            in container: Element?,
            cellSize: UIScript.Size? = nil,
            stackDepth: Int = 0,
            isInForm: Bool = false,
            isInScroll: Bool = false
        ) throws -> String {
            let reader = AttributeReader(element)
            defer { ignoredAttributes += reader.unusedAttributes() }
            let isInGrid = cellSize != nil
            let isInStack = stackDepth > 0 && !isInGrid
            if isInScroll, !isInGrid, !isInStack, reader.string("edgeOffsetBottom") != nil {
                throw UIScriptError.bottomOffsetInScroll(owner: try reader.requiredString("name"), line: element.line)
            }
            if isInScroll, !isInGrid, !isInStack, reader.string("centerOffsetY") != nil {
                throw UIScriptError.centerOffsetInScroll(owner: try reader.requiredString("name"), line: element.line)
            }
            // A box goes behind a stack or grid, not in it.
            if element.name == "Box" {
                if let container, isInGrid || isInStack {
                    throw UIScriptError.invalidChild(element.name, parent: container.name, line: element.line)
                }
                let box = try makeBox(reader, line: element.line)
                if let child = element.children.first {
                    throw UIScriptError.unexpectedNesting(child.name, line: child.line)
                }
                boxes.append(box)
                return box.name
            }
            if isInStack {
                for attribute in Self.positionAttributes where reader.string(attribute) != nil {
                    throw UIScriptError.placedStackContent(
                        owner: try reader.requiredString("name"), attribute: attribute, line: element.line
                    )
                }
            }
            if let axis = Self.stackAxes[element.name], !isInGrid {
                let name = try reader.requiredString("name")
                if reader.string("tab") != nil {
                    throw UIScriptError.tabAttributeOnControl(owner: name, line: element.line)
                }
                if reader.string("pane") != nil {
                    throw UIScriptError.paneAttributeOnForm(form: name, line: element.line)
                }
                guard stackDepth < UIScript.Stack.maximumDepth else {
                    throw UIScriptError.stacksTooDeep(name: name, line: element.line)
                }
                // A stack comes before the stacks inside it.
                let index = stacks.count
                let stack = try makeStack(name: name, axis: axis, reader, isStacked: isInStack)
                let contents = try element.children.map { try readContent($0, in: element, stackDepth: stackDepth + 1, isInScroll: isInScroll) }
                stacks.insert(stack(contents), at: index)
                return name
            }
            if element.name == "Visual" {
                if isInGrid {
                    throw UIScriptError.invalidChild(element.name, parent: "Grid", line: element.line)
                }
                let visual = UIScript.Visual(
                    name: try reader.requiredString("name"),
                    image: reader.string("image"),
                    frame: try makeFrame(reader, isStacked: isInStack),
                    isInitiallyHidden: false
                )
                if let child = element.children.first {
                    throw UIScriptError.unexpectedNesting(child.name, line: child.line)
                }
                visuals.append(visual)
                return visual.name
            }
            if element.name == "Scroll", !isInGrid, !isInStack {
                guard !isInScroll else {
                    throw UIScriptError.nestedScroll(line: element.line)
                }
                let name = try reader.requiredString("name")
                // Refused rather than ignored: the page would show on every tab or pane.
                if reader.string("tab") != nil {
                    throw UIScriptError.tabAttributeOnControl(owner: name, line: element.line)
                }
                if reader.string("pane") != nil {
                    throw UIScriptError.paneAttributeOnForm(form: name, line: element.line)
                }
                let frame = try makeFrame(reader)
                let contents = try element.children.map {
                    try readContent($0, in: element, isInForm: isInForm, isInScroll: true)
                }
                scrolls.append(UIScript.Scroll(name: name, frame: frame, contents: contents))
                return name
            }
            if element.name == "Form", !isInGrid, !isInStack, !isInForm {
                let name = try reader.requiredString("name")
                // Refused rather than ignored: the form would show on every tab or pane.
                if reader.string("tab") != nil {
                    throw UIScriptError.tabAttributeOnControl(owner: name, line: element.line)
                }
                if reader.string("pane") != nil {
                    throw UIScriptError.paneAttributeOnForm(form: name, line: element.line)
                }
                let contents = try element.children.map {
                    try readContent($0, in: element, isInForm: true, isInScroll: isInScroll)
                }
                forms.append(UIScript.Form(
                    name: name,
                    submit: reader.string("submit"),
                    defaultButton: reader.string("default"),
                    cancelButton: reader.string("cancel"),
                    clears: try reader.boolean("clears") ?? false,
                    contents: contents
                ))
                return name
            }
            if isInGrid, element.name == "Instance" || controlTypes[element.name] != nil {
                let name = try reader.requiredString("name")
                for attribute in Self.placementAttributes where reader.string(attribute) != nil {
                    throw UIScriptError.placedGridControl(owner: name, attribute: attribute, line: element.line)
                }
            }
            if element.name == "Instance" {
                var assignments: [UIScript.PropertyAssignment] = []
                for child in element.children {
                    let childReader = AttributeReader(child)
                    let assignment = try makeAssignment(child, childReader)
                    guard !assignments.contains(where: { $0.property == assignment.property }) else {
                        throw UIScriptError.propertySetTwice(
                            assignment.property, instance: try reader.requiredString("name"), line: child.line
                        )
                    }
                    assignments.append(assignment)
                    ignoredAttributes += childReader.unusedAttributes()
                }
                let instance = try makeInstance(
                    reader, cellSize: cellSize, isStacked: isInStack, assignments: assignments, place: controls.count,
                    line: element.line
                )
                instances.append(instance)
                return instance.name
            }
            guard let type = controlTypes[element.name], !(isInGrid && type == .grid) else {
                guard let container else {
                    throw UIScriptError.unknownElement(element.name, line: element.line)
                }
                throw UIScriptError.invalidChild(element.name, parent: container.name, line: element.line)
            }
            if reader.string("tab") != nil {
                throw UIScriptError.tabAttributeOnControl(owner: try reader.requiredString("name"), line: element.line)
            }
            let gridLayout = type == .grid ? try makeGridLayout(reader) : nil
            // A grid comes before its controls, so they're drawn over it and take input first.
            let index = controls.count
            let firstInstance = instances.count
            let contents = try gridLayout.map { layout in
                try element.children.map { try readContent($0, in: element, cellSize: layout.cellSize) }
            } ?? []
            let control = try makeControl(
                type: type,
                reader,
                cellSize: cellSize,
                isStacked: isInStack,
                grid: gridLayout.map { UIScript.Grid(cellSize: $0.cellSize, spacing: $0.spacing, contents: contents) }
            )
            if type != .grid, let child = element.children.first {
                throw UIScriptError.unexpectedNesting(child.name, line: child.line)
            }
            if let pane = reader.string("pane") {
                guard container == nil else {
                    throw UIScriptError.containedControlNamesPane(owner: control.name, line: element.line)
                }
                flatPaneControls.append((control.name, pane))
            }
            controls.insert(control, at: index)
            for index in instances[firstInstance...].indices {
                instances[index].place += 1
            }
            return control.name
        }

        for element in elements {
            let reader = AttributeReader(element)
            switch element.name {
            case "Window", "Scene", "Panel", "Drawer", "Shell", "StatusItem":
                if let windowElement {
                    guard windowElement.name == element.name else {
                        throw UIScriptError.conflictingElements(
                            first: windowElement.name, second: element.name, line: element.line
                        )
                    }
                    throw UIScriptError.duplicateElement(element.name, line: element.line)
                }
                windowElement = element
                switch element.name {
                case "Scene":
                    window = try makeFixedWindow(reader)
                    role = .scene
                case "Panel":
                    window = try makeFixedWindow(reader)
                    role = .panel(UIScript.Panel(edge: try makeEdge(reader), style: reader.string("style")))
                case "Drawer":
                    window = try makeFixedWindow(reader)
                    role = .drawer(UIScript.Drawer(edge: try makeEdge(reader), style: reader.string("style")))
                case "Shell":
                    window = try makeFixedWindow(reader)
                    role = .shell(UIScript.Shell(isModal: try reader.boolean("modal") ?? false, style: reader.string("style")))
                case "StatusItem":
                    // A status item that's a button has no size. `width` and `height` size a
                    // panel, which Hudini doesn't open, so they're left unread and listed.
                    window = UIScript.Window(size: UIScript.Size(width: 0, height: 0), minSize: nil, isResizable: false)
                    role = .statusItem(UIScript.StatusItem(
                        name: try reader.requiredString("name"),
                        title: reader.string("title"),
                        image: reader.string("image")
                    ))
                default:
                    window = try makeWindow(reader)
                    role = .window
                }
            case "Image":
                let name = try reader.requiredString("name")
                guard images[name] == nil else {
                    throw UIScriptError.duplicateName(name)
                }
                images[name] = try makeImage(reader)
            case "String":
                let name = try reader.requiredString("name")
                guard strings[name] == nil else {
                    throw UIScriptError.duplicateName(name)
                }
                strings[name] = UIScript.StringResource(
                    table: try reader.requiredString("table"),
                    index: try reader.requiredInteger("index")
                )
            case "Style":
                let name = try reader.requiredString("name")
                guard styles[name] == nil else {
                    throw UIScriptError.duplicateName(name)
                }
                styles[name] = try makeStyle(reader)
            case "Property":
                propertyDeclarations.append(UIScript.PropertyDeclaration(
                    name: try reader.requiredString("name"), sets: try reader.requiredString("sets"), line: element.line
                ))
            case "ToolbarItem":
                firstWindowOnlyElement = firstWindowOnlyElement ?? element
                toolbarItems.append(UIScript.ToolbarItem(
                    name: try reader.requiredString("name"),
                    title: try reader.requiredString("title"),
                    tab: reader.string("tab")
                ))
            case "Tab":
                firstWindowOnlyElement = firstWindowOnlyElement ?? element
                let name = try reader.requiredString("name")
                tabs.append(UIScript.Tab(
                    name: name,
                    contents: try element.children.map { try readContent($0, in: element) }
                ))
            case "Pane":
                firstWindowOnlyElement = firstWindowOnlyElement ?? element
                let name = try reader.requiredString("name")
                let title = try reader.requiredString("title")
                let pane = UIScript.Pane(
                    name: name,
                    title: title,
                    contents: try element.children.map { try readContent($0, in: element) }
                )
                panes.append((pane, element))
            case "Sidebar":
                if sidebarElement != nil {
                    throw UIScriptError.duplicateElement("Sidebar", line: element.line)
                }
                firstWindowOnlyElement = firstWindowOnlyElement ?? element
                sidebarElement = element
                sidebarName = try reader.requiredString("name")
                sidebarWidth = try reader.requiredNumber("width")
                guard sidebarWidth > 0 else {
                    throw reader.invalid("width", reader.string("width") ?? "")
                }
                // A sidebar's rows are the document's panes, so it holds nothing itself. `edge`,
                // which the spec dropped, is left unread and listed.
                if !element.children.isEmpty {
                    throw UIScriptError.unsupportedSidebar(line: element.line)
                }
            case "Menu":
                firstContentElement = firstContentElement ?? element
                let menu = try makeMenu(element, reader, ignoredAttributes: &ignoredAttributes)
                menus.append((menu, !element.children.isEmpty))
            case "MenuItem", "MenuSeparator":
                firstContentElement = firstContentElement ?? element
                let entry = try makeMenuEntry(element, reader)
                let owner = if case let .item(item) = entry { item.name } else { "MenuSeparator" }
                flatMenuEntries.append((entry, try reader.requiredString("menu"), owner))
            case "TitleField":
                guard titleField == nil else {
                    throw UIScriptError.duplicateElement("TitleField", line: element.line)
                }
                firstWindowOnlyElement = firstWindowOnlyElement ?? element
                titleFieldLine = element.line
                titleField = UIScript.TitleField(
                    name: try reader.requiredString("name"),
                    placeholder: reader.string("placeholder")
                )
            default:
                // Read with its own reader, which lists its ignored attributes and checks what the
                // element holds.
                firstContentElement = firstContentElement ?? element
                _ = try readContent(element, in: nil)
                continue
            }
            if !Self.holders.contains(element.name), let child = element.children.first {
                throw UIScriptError.unexpectedNesting(child.name, line: child.line)
            }
            ignoredAttributes += reader.unusedAttributes()
        }

        guard let window else {
            throw UIScriptError.missingElement("Window")
        }
        if role != .scene, let property = propertyDeclarations.first {
            throw UIScriptError.propertyOutsideScene(line: property.line)
        }
        switch role {
        case .window:
            break
        case .scene:
            if let element = elements.first(where: { Self.notInScenes.contains($0.name) }) {
                throw UIScriptError.notAllowedInScene(element.name, line: element.line)
            }
        case .panel:
            if let firstWindowOnlyElement {
                throw UIScriptError.notAllowedInPanel(firstWindowOnlyElement.name, line: firstWindowOnlyElement.line)
            }
        case .drawer:
            if let element = elements.first(where: { Self.notInDrawers.contains($0.name) }) {
                throw UIScriptError.notAllowedInDrawer(element.name, line: element.line)
            }
        case .shell:
            if titleField != nil {
                throw UIScriptError.notAllowedInShell("TitleField", line: titleFieldLine)
            }
        case let .statusItem(statusItem):
            if let firstWindowOnlyElement {
                throw UIScriptError.notAllowedInStatusItem(firstWindowOnlyElement.name, line: firstWindowOnlyElement.line)
            }
            if let firstContentElement {
                throw UIScriptError.unsupportedStatusItem(statusItem.name, line: firstContentElement.line)
            }
        }
        let sidebar = try makeSidebar(
            element: sidebarElement, name: sidebarName, width: sidebarWidth,
            panes: panes, flatPaneControls: flatPaneControls
        )
        for (entry, menuName, owner) in flatMenuEntries {
            guard let index = menus.firstIndex(where: { $0.menu.name == menuName }) else {
                throw UIScriptError.unknownReference(owner: owner, property: "menu", reference: menuName)
            }
            guard !menus[index].holdsEntries else {
                throw UIScriptError.menuUsesBothForms(menu: menuName)
            }
            menus[index].menu.entries.append(entry)
        }
        return UIScript(
            version: version,
            requiredFeatures: requiredFeatures,
            window: window,
            role: role,
            resources: UIScript.Resources(images: images, strings: strings),
            styles: styles,
            visuals: visuals,
            boxes: boxes,
            controls: controls,
            toolbarItems: toolbarItems,
            titleField: titleField,
            tabs: tabs,
            forms: forms,
            stacks: stacks,
            scrolls: scrolls,
            instances: instances,
            propertyDeclarations: propertyDeclarations,
            sidebar: sidebar,
            menus: withStringTitles(menus.map(\.menu), from: strings),
            ignoredAttributes: ignoredAttributes
        )
    }

    /// The elements outside the controls that may hold others. A grid, form, stack, and scroll do too,
    /// which `readContent` checks.
    private static let holders: Set<String> = ["Tab", "Pane", "Sidebar", "Menu"]

    /// What a drawer has nowhere to show. Its toolbar items and tabs go in a bar across its top.
    private static let notInDrawers: Set<String> = ["TitleField", "Sidebar", "Pane", "Menu", "MenuItem", "MenuSeparator"]

    /// What a scene has no bar or frame to show, nor a window to switch the whole of.
    private static let notInScenes: Set<String> = notInDrawers.union(["ToolbarItem", "Tab"])

    /// Reads a menu in the bar and the items and separators it holds. A `role` this reader doesn't
    /// know is ignored and listed, so the menu shows as the document's own.
    private static func makeMenu(
        _ element: Element,
        _ reader: AttributeReader,
        ignoredAttributes: inout [UIScript.IgnoredAttribute]
    ) throws -> UIScript.Menu {
        let name = try reader.requiredString("name")
        var role: UIScript.Menu.Role?
        if let value = reader.string("role") {
            role = UIScript.Menu.Role(rawValue: value)
            if role == nil {
                ignoredAttributes.append(UIScript.IgnoredAttribute(element: element.name, attribute: "role", line: element.line))
            }
        }
        let entries = try element.children.map { child in
            switch child.name {
            case "MenuItem", "MenuSeparator":
                let childReader = AttributeReader(child)
                defer { ignoredAttributes += childReader.unusedAttributes() }
                if childReader.string("menu") != nil {
                    throw UIScriptError.nestedMenuEntryNamesMenu(line: child.line)
                }
                return try makeMenuEntry(child, childReader)
            case "Menu":
                throw UIScriptError.unsupportedSubmenu(menu: name, line: child.line)
            default:
                throw UIScriptError.invalidChild(child.name, parent: "Menu", line: child.line)
            }
        }
        let (title, titleString) = try menuTitle(reader)
        var menu = UIScript.Menu(name: name, title: title, hotkey: try menuHotkey(reader), role: role, entries: entries)
        menu.titleString = titleString
        return menu
    }

    /// Reads an item or a separator, without its `menu`, which only a flat one has.
    private static func makeMenuEntry(_ element: Element, _ reader: AttributeReader) throws -> UIScript.Menu.Entry {
        if let child = element.children.first {
            throw UIScriptError.unexpectedNesting(child.name, line: child.line)
        }
        guard element.name == "MenuItem" else {
            return .separator
        }
        var shortcut: UIScript.Shortcut?
        if let value = reader.string("shortcut") {
            guard let parsed = UIScript.Shortcut(value) else {
                throw reader.invalid("shortcut", value)
            }
            shortcut = parsed
        }
        let name = try reader.requiredString("name")
        let (title, titleString) = try menuTitle(reader)
        var item = UIScript.MenuItem(name: name, title: title, hotkey: try menuHotkey(reader), shortcut: shortcut)
        item.titleString = titleString
        return .item(item)
    }

    // A literal `title`, or a `string` naming a `<String>`, whose title stays empty until the
    // document's strings are known. A menu or item needs one or the other.
    private static func menuTitle(_ reader: AttributeReader) throws -> (title: String, string: String?) {
        switch try reader.text(literal: "title", reference: "string") {
        case let .literal(title)?:
            (title, nil)
        case let .string(name)?:
            ("", name)
        case nil:
            throw reader.missing("title")
        }
    }

    // Gives each menu and item that takes its title from a string its table and index as a title,
    // as a view shows a string it can't resolve. An unknown string stays empty for the document's
    // checks to refuse.
    private static func withStringTitles(
        _ menus: [UIScript.Menu],
        from strings: [String: UIScript.StringResource]
    ) -> [UIScript.Menu] {
        func placeholder(_ name: String?) -> String? {
            name.flatMap { strings[$0] }.map { "\($0.table)#\($0.index)" }
        }
        return menus.map { menu in
            var menu = menu
            menu.title = placeholder(menu.titleString) ?? menu.title
            menu.entries = menu.entries.map { entry in
                guard case var .item(item) = entry else {
                    return entry
                }
                item.title = placeholder(item.titleString) ?? item.title
                return .item(item)
            }
            return menu
        }
    }

    // One letter or digit.
    private static func menuHotkey(_ reader: AttributeReader) throws -> Character? {
        guard let value = reader.string("hotkey") else {
            return nil
        }
        guard value.count == 1, let hotkey = value.first, UIScript.Shortcut.isLetterOrDigit(hotkey) else {
            throw reader.invalid("hotkey", value)
        }
        return hotkey
    }

    /// Puts the panes in their sidebar, adding the controls that name a pane with `pane`, or
    /// returns `nil` when the document has neither.
    private static func makeSidebar(
        element: Element?,
        name: String,
        width: Float,
        panes: [(pane: UIScript.Pane, element: Element)],
        flatPaneControls: [(control: String, pane: String)]
    ) throws -> UIScript.Sidebar? {
        guard let element else {
            if let first = panes.first {
                throw UIScriptError.panesWithoutSidebar(line: first.element.line)
            }
            if let control = flatPaneControls.first {
                throw UIScriptError.unknownReference(owner: control.control, property: "pane", reference: control.pane)
            }
            return nil
        }
        // A sidebar's rows are its panes, so one without them would have none.
        guard !panes.isEmpty else {
            throw UIScriptError.unsupportedSidebar(line: element.line)
        }
        let paneNames = Set(panes.map(\.pane.name))
        for (control, pane) in flatPaneControls where !paneNames.contains(pane) {
            throw UIScriptError.unknownReference(owner: control, property: "pane", reference: pane)
        }
        let filled = panes.map { entry in
            let named = flatPaneControls.filter { $0.pane == entry.pane.name }.map(\.control)
            return (entry.pane, named)
        }
        if let (pane, _) = filled.first(where: { !$0.0.contents.isEmpty && !$0.1.isEmpty }) {
            throw UIScriptError.paneUsesBothForms(pane: pane.name)
        }
        return UIScript.Sidebar(
            name: name,
            width: width,
            content: .panes(filled.map { pane, named in
                UIScript.Pane(name: pane.name, title: pane.title, contents: pane.contents + named)
            })
        )
    }

    private static let controlTypes: [String: UIScript.ControlType] = [
        "Text": .text,
        "FormattedText": .formattedText,
        "Button": .button,
        "Checkbox": .checkbox,
        "Popup": .popup,
        "TextField": .textField,
        "TextArea": .textArea,
        "List": .list,
        "Slider": .slider,
        "ProgressBar": .progressBar,
        "Region": .region,
        "Grid": .grid
    ]

    private static func makeWindow(_ reader: AttributeReader) throws -> UIScript.Window {
        try makeWindow(reader, isResizable: reader.boolean("resizable") ?? false)
    }

    /// Reads the size of anything but a window. It takes `minWidth` and `minHeight`, which floor its layout when
    /// the host stretches it to the screen, but not `resizable`, which stays unread and is listed.
    private static func makeFixedWindow(_ reader: AttributeReader) throws -> UIScript.Window {
        try makeWindow(reader, isResizable: false)
    }

    /// Reads the edge of the screen a panel or drawer is against, one of those its kind may have.
    private static func makeEdge<Edge: RawRepresentable<String>>(_ reader: AttributeReader) throws -> Edge {
        let value = try reader.requiredString("edge")
        guard let edge = Edge(rawValue: value) else {
            throw reader.invalid("edge", value)
        }
        return edge
    }

    private static func makeWindow(_ reader: AttributeReader, isResizable: Bool) throws -> UIScript.Window {
        let size = UIScript.Size(
            width: try reader.requiredNumber("width"),
            height: try reader.requiredNumber("height")
        )
        let minWidth = try reader.number("minWidth")
        let minHeight = try reader.number("minHeight")
        switch (minWidth, minHeight) {
        case (nil, nil):
            return UIScript.Window(size: size, minSize: nil, isResizable: isResizable)
        case let (width?, height?):
            return UIScript.Window(size: size, minSize: UIScript.Size(width: width, height: height), isResizable: isResizable)
        case (nil, _):
            throw reader.missing("minWidth")
        case (_, nil):
            throw reader.missing("minHeight")
        }
    }

    // A window's style takes the spec's typefaces for `font`. An appearance's can also name one of
    // its `<Font>`s, which the appearance checks once it has read them all.
    private static func makeStyle(_ reader: AttributeReader, allowsNamedFont: Bool = false) throws -> UIScript.Style {
        var font: UIScript.Typeface?
        var fontName: String?
        if allowsNamedFont, let value = reader.string("font"), UIScript.Typeface(rawValue: value) == nil {
            fontName = value
        } else {
            font = try reader.typeface("font")
        }
        return UIScript.Style(
            colors: try makeStyleColors(reader, prefix: ""),
            darkColors: try makeStyleColors(reader, prefix: "dark"),
            size: try reader.styleSize("fontSize"),
            font: font,
            fontName: fontName
        )
    }

    // A dark twin is its color's attribute with `dark` before it, such as `darkTextColor`.
    private static func makeStyleColors(_ reader: AttributeReader, prefix: String) throws -> UIScript.StyleColors {
        func named(_ attribute: String) -> String {
            prefix.isEmpty ? attribute : prefix + attribute.prefix(1).uppercased() + attribute.dropFirst()
        }
        return UIScript.StyleColors(
            textColor: try reader.styleColor(named("textColor")),
            selectedTextColor: try reader.styleColor(named("selectedTextColor")),
            highlightedTextColor: try reader.styleColor(named("highlightedTextColor")),
            disabledTextColor: try reader.styleColor(named("disabledTextColor")),
            backgroundColor: try reader.styleColor(named("backgroundColor")),
            selectedBackgroundColor: try reader.styleColor(named("selectedBackgroundColor")),
            borderColor: try reader.styleColor(named("borderColor")),
            fillColor: try reader.styleColor(named("fillColor"))
        )
    }

    /// Reads a position and size. Something in a stack has only a size, and the stack places it.
    /// Without `readsHeight`, a `height` is left unread and listed.
    private static func makeFrame(
        _ reader: AttributeReader,
        isStacked: Bool = false,
        readsHeight: Bool = true
    ) throws -> UIScript.Frame {
        if isStacked {
            return UIScript.Frame(
                x: 0, y: 0, width: try reader.number("width"), height: try reader.number("height"), edgeOffsets: nil
            )
        }
        return UIScript.Frame(
            x: try reader.requiredNumber("x"),
            y: try reader.requiredNumber("y"),
            width: try reader.number("width"),
            height: readsHeight ? try reader.number("height") : nil,
            edgeOffsets: try makeEdgeOffsets(reader),
            centerOffsetX: try makeCenterOffset(reader, "centerOffsetX", insteadOf: ["edgeOffsetLeft", "edgeOffsetRight"]),
            centerOffsetY: try makeCenterOffset(reader, "centerOffsetY", insteadOf: ["edgeOffsetTop", "edgeOffsetBottom"])
        )
    }

    // What's in a stack takes none of these: the stack places it.
    private static let positionAttributes = [
        "x", "y", "edgeOffsetLeft", "edgeOffsetRight", "edgeOffsetTop", "edgeOffsetBottom", "centerOffsetX", "centerOffsetY"
    ]

    // A control in a grid takes none of these: the grid places it in a cell.
    private static let placementAttributes = positionAttributes + ["width", "height"]

    /// Reads a box, which has a frame of its own, or a stack to go around and never both.
    private static func makeBox(_ reader: AttributeReader, line: Int) throws -> UIScript.Box {
        let name = try reader.requiredString("name")
        // Refused rather than ignored: the box would show on every tab or pane.
        if reader.string("tab") != nil {
            throw UIScriptError.tabAttributeOnControl(owner: name, line: line)
        }
        if reader.string("pane") != nil {
            throw UIScriptError.paneAttributeOnForm(form: name, line: line)
        }
        let style = reader.string("style")
        guard let around = reader.string("around") else {
            guard reader.string("padding") == nil else {
                throw reader.missing("around")
            }
            return UIScript.Box(name: name, style: style, frame: try makeFrame(reader), around: nil, padding: 0)
        }
        for attribute in placementAttributes where reader.string(attribute) != nil {
            throw reader.conflicting("around", attribute)
        }
        let padding = try reader.number("padding") ?? 0
        guard padding >= 0 else {
            throw reader.invalid("padding", reader.string("padding") ?? "")
        }
        let frame = UIScript.Frame(x: 0, y: 0, width: nil, height: nil, edgeOffsets: nil)
        return UIScript.Box(name: name, style: style, frame: frame, around: around, padding: padding)
    }

    /// Reads a scene's place in the document. ``SceneReader`` reads the scene.
    private static func makeInstance(
        _ reader: AttributeReader,
        cellSize: UIScript.Size?,
        isStacked: Bool,
        assignments: [UIScript.PropertyAssignment],
        place: Int,
        line: Int
    ) throws -> UIScript.Instance {
        let name = try reader.requiredString("name")
        // Refused rather than ignored: it would show on every tab or pane.
        if reader.string("tab") != nil {
            throw UIScriptError.tabAttributeOnControl(owner: name, line: line)
        }
        if reader.string("pane") != nil {
            throw UIScriptError.paneAttributeOnForm(form: name, line: line)
        }
        let scene = try reader.requiredString("scene")
        guard SceneReader.isRelative(scene) else {
            throw reader.invalid("scene", scene)
        }
        let repeats = try reader.boolean("repeats") ?? false
        guard !repeats || isStacked || cellSize != nil else {
            throw UIScriptError.repeatsOutsideStackOrGrid(name, line: line)
        }
        let cell = cellSize.map { UIScript.Frame(x: 0, y: 0, width: $0.width, height: $0.height, edgeOffsets: nil) }
        return UIScript.Instance(
            name: name, scene: scene, frame: try cell ?? makeFrame(reader, isStacked: isStacked), place: place,
            assignments: assignments, repeats: repeats, line: line
        )
    }

    /// Reads a value for a property of an instance's scene, which says what it takes once it's read.
    private static func makeAssignment(_ element: Element, _ reader: AttributeReader) throws -> UIScript.PropertyAssignment {
        guard element.name == "Set" else {
            throw UIScriptError.invalidChild(element.name, parent: "Instance", line: element.line)
        }
        if let child = element.children.first {
            throw UIScriptError.unexpectedNesting(child.name, line: child.line)
        }
        let property = try reader.requiredString("property")
        guard let value = try reader.text(literal: "value", reference: "string") else {
            throw reader.missing("value")
        }
        return UIScript.PropertyAssignment(property: property, value: value, line: element.line)
    }

    private static let stackAxes: [String: UIScript.Stack.Axis] = ["VStack": .vertical, "HStack": .horizontal]

    /// Reads a stack's attributes, and returns what makes it once its contents are read. A `height`
    /// is left unread and listed, since a stack is as tall as its contents.
    private static func makeStack(
        name: String,
        axis: UIScript.Stack.Axis,
        _ reader: AttributeReader,
        isStacked: Bool
    ) throws -> (_ contents: [String]) -> UIScript.Stack {
        let spacing = try reader.number("spacing") ?? UIScript.Stack.defaultSpacing
        guard spacing >= 0 else {
            throw reader.invalid("spacing", reader.string("spacing") ?? "")
        }
        var alignment = UIScript.Stack.Alignment.top
        if axis == .horizontal, let value = reader.string("align") {
            guard let known = UIScript.Stack.Alignment(rawValue: value) else {
                throw reader.invalid("align", value)
            }
            alignment = known
        }
        let place = isStacked ? nil : try makeFrame(reader, readsHeight: false)
        let frame = try place ?? UIScript.Frame(x: 0, y: 0, width: reader.number("width"), height: nil, edgeOffsets: nil)
        return { contents in
            UIScript.Stack(name: name, axis: axis, spacing: spacing, alignment: alignment, frame: frame, contents: contents)
        }
    }

    private static func makeEdgeOffsets(_ reader: AttributeReader) throws -> UIScript.EdgeOffsets? {
        let left = try reader.number("edgeOffsetLeft")
        let right = try reader.number("edgeOffsetRight")
        let top = try reader.number("edgeOffsetTop")
        let bottom = try reader.number("edgeOffsetBottom")
        guard left != nil || right != nil || top != nil || bottom != nil else {
            return nil
        }
        return UIScript.EdgeOffsets(left: left, right: right, top: top, bottom: bottom)
    }

    // Something is either centered on an axis or held to its edges, so both refuse the document.
    private static func makeCenterOffset(
        _ reader: AttributeReader,
        _ attribute: String,
        insteadOf edges: [String]
    ) throws -> Float? {
        guard let offset = try reader.number(attribute) else {
            return nil
        }
        for edge in edges where reader.string(edge) != nil {
            throw reader.conflicting(attribute, edge)
        }
        return offset
    }

    /// Reads what a grid takes beyond the rules for controls: its cell size, which also sizes the
    /// controls in it, and its spacing.
    private static func makeGridLayout(_ reader: AttributeReader) throws -> (cellSize: UIScript.Size, spacing: Float) {
        func positive(_ attribute: String) throws -> Float {
            let value = try reader.requiredNumber(attribute)
            guard value > 0 else {
                throw reader.invalid(attribute, reader.string(attribute) ?? "")
            }
            return value
        }
        let cellSize = UIScript.Size(width: try positive("cellWidth"), height: try positive("cellHeight"))
        let spacing = try reader.number("spacing") ?? UIScript.Grid.defaultSpacing
        guard spacing >= 0 else {
            throw reader.invalid("spacing", reader.string("spacing") ?? "")
        }
        return (cellSize, spacing)
    }

    /// Reads a control. One in a grid has no frame of its own, so it takes `cellSize` with no
    /// position, and its view places it in its cell.
    private static func makeControl(
        type: UIScript.ControlType,
        _ reader: AttributeReader,
        cellSize: UIScript.Size? = nil,
        isStacked: Bool = false,
        grid: UIScript.Grid? = nil
    ) throws -> UIScript.Control {
        let name = try reader.requiredString("name")
        // Refused rather than ignored: a control left in place would do nothing.
        if reader.string("scrolls") != nil || reader.string("direction") != nil {
            throw UIScriptError.retiredScrolling(owner: name)
        }
        return UIScript.Control(
            name: name,
            type: type,
            legacyID: try reader.integer("legacyID"),
            frame: try cellSize.map { UIScript.Frame(x: 0, y: 0, width: $0.width, height: $0.height, edgeOffsets: nil) }
                ?? makeFrame(reader, isStacked: isStacked),
            style: reader.string("style"),
            text: try reader.text(literal: "text", reference: "string"),
            placeholder: try reader.text(literal: "placeholder", reference: "placeholderString"),
            image: reader.string("image"),
            checkedImage: reader.string("checkedImage"),
            tooltip: reader.string("tooltip"),
            maximumLength: try reader.integer("maximumLength"),
            isReadOnly: try reader.boolean("readOnly") ?? false,
            isSecure: try reader.boolean("secure") ?? false,
            isSelectable: try reader.boolean("selectable") ?? false,
            alignment: try reader.alignment("alignment") ?? (type == .button ? .center : .left),
            overflow: try reader.overflow("overflow"),
            valueRange: try makeValueRange(owner: name, reader),
            step: try reader.number("step"),
            follows: try reader.boolean("follows") ?? false,
            grid: grid,
            isInitiallyHidden: false
        )
    }

    private static func makeValueRange(
        owner: String,
        _ reader: AttributeReader
    ) throws -> ClosedRange<Float>? {
        let minimum = try reader.number("minValue")
        let maximum = try reader.number("maxValue")
        guard minimum != nil || maximum != nil else {
            return nil
        }
        let (lower, upper) = (minimum ?? 0, maximum ?? 1)
        guard lower < upper else {
            throw UIScriptError.invalidValueRange(owner: owner)
        }
        return lower...upper
    }

}

private struct Element {
    let name: String
    let attributes: [String: String]
    let line: Int
    /// The elements directly inside this one. Which elements may hold others, and what, is the
    /// document builder's to check, at every depth.
    var children: [Element] = []
}

/// The kinds of document the XML reader reads, which differ in their root and what they report.
private enum DocumentKind {
    case uiScript
    case appearance
}

/// Gathers the document's elements, which sit directly under the root, with the elements inside
/// them. An appearance's elements hold nothing.
private final class ElementCollector: NSObject, XMLParserDelegate {
    private(set) var root: Element?
    private(set) var elements: [Element] = []
    private(set) var failure: UIScriptError?
    private var depth = 0
    // The elements under the root that are open, outermost first. Each joins its parent, or
    // `elements`, once it ends, so it has all its children by then.
    private var open: [Element] = []
    private let kind: DocumentKind

    init(kind: DocumentKind) {
        self.kind = kind
    }

    private func fail(_ error: UIScriptError, _ parser: XMLParser) {
        failure = error
        parser.abortParsing()
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes: [String: String] = [:]
    ) {
        let element = Element(name: elementName, attributes: attributes, line: parser.lineNumber)
        switch depth {
        case 0:
            switch kind {
            case .uiScript where elementName != "UIScript":
                return fail(.invalidRoot(elementName), parser)
            case .appearance where elementName != "Appearance":
                return fail(.invalidAppearanceRoot(elementName), parser)
            default:
                break
            }
            root = element
            // A newer document may use elements this reader rejects, so report its
            // version or features first. Those errors say what to do about it.
            if let problem = compatibilityProblem(with: attributes) {
                return fail(problem, parser)
            }
        default:
            guard depth == 1 || kind == .uiScript else {
                return fail(.unexpectedAppearanceElement(elementName, line: parser.lineNumber), parser)
            }
            open.append(element)
        }
        depth += 1
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?
    ) {
        depth -= 1
        guard depth > 0, let element = open.popLast() else {
            return
        }
        if open.isEmpty {
            elements.append(element)
        } else {
            open[open.count - 1].children.append(element)
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if string.contains(where: { !$0.isWhitespace }) {
            fail(.unexpectedText(line: parser.lineNumber), parser)
        }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        fail(.unexpectedText(line: parser.lineNumber), parser)
    }

    private func compatibilityProblem(with attributes: [String: String]) -> UIScriptError? {
        if kind == .appearance {
            guard let value = attributes["version"] else {
                return nil
            }
            guard let version = Int(value), version >= 1 else {
                return .invalidAttribute(element: "Appearance", attribute: "version", value: value, line: 1)
            }
            return version > Appearance.supportedVersion ? .unsupportedAppearanceVersion(version) : nil
        }
        if let value = attributes["version"] {
            guard let version = Int(value), version >= 1 else {
                return .invalidAttribute(element: "UIScript", attribute: "version", value: value, line: 1)
            }
            if version > UIScript.supportedVersion {
                return .unsupportedVersion(version)
            }
        }
        let features = attributes["requires"]?.split(whereSeparator: \.isWhitespace) ?? []
        return features
            .first {
                !UIScript.supportedFeatures.contains(String($0)) && !UIScript.retiredFeatures.contains(String($0))
            }
            .map { .unsupportedFeature(String($0)) }
    }
}

/// Converts an element's attributes to typed values and tracks which ones were used.
private final class AttributeReader {
    private let element: Element
    private var usedAttributes: Set<String> = []

    init(_ element: Element) {
        self.element = element
    }

    func string(_ attribute: String) -> String? {
        usedAttributes.insert(attribute)
        return element.attributes[attribute]
    }

    func missing(_ attribute: String) -> UIScriptError {
        .missingAttribute(element: element.name, attribute: attribute, line: element.line)
    }

    func requiredString(_ attribute: String) throws -> String {
        guard let value = string(attribute) else {
            throw missing(attribute)
        }
        return value
    }

    func conflicting(_ first: String, _ second: String) -> UIScriptError {
        .conflictingAttributes(element: element.name, first: first, second: second, line: element.line)
    }

    func invalid(_ attribute: String, _ value: String) -> UIScriptError {
        .invalidAttribute(element: element.name, attribute: attribute, value: value, line: element.line)
    }

    func integer(_ attribute: String) throws -> Int? {
        guard let value = string(attribute) else {
            return nil
        }
        guard let integer = Int(value) else {
            throw invalid(attribute, value)
        }
        return integer
    }

    func requiredInteger(_ attribute: String) throws -> Int {
        guard let integer = try integer(attribute) else {
            throw missing(attribute)
        }
        return integer
    }

    func number(_ attribute: String) throws -> Float? {
        guard let value = string(attribute) else {
            return nil
        }
        guard let number = Float(value), number.isFinite else {
            throw invalid(attribute, value)
        }
        return number
    }

    func requiredNumber(_ attribute: String) throws -> Float {
        guard let number = try number(attribute) else {
            throw missing(attribute)
        }
        return number
    }

    func boolean(_ attribute: String) throws -> Bool? {
        switch string(attribute) {
        case nil:
            nil
        case "true":
            true
        case "false":
            false
        case let value?:
            throw invalid(attribute, value)
        }
    }

    func color(_ attribute: String) throws -> Color? {
        guard let value = string(attribute) else {
            return nil
        }
        guard let color = Self.color(fromHex: value) else {
            throw invalid(attribute, value)
        }
        return color
    }

    /// Reads a style's color: a role's name, or a hex color.
    func styleColor(_ attribute: String) throws -> UIScript.StyleColor? {
        guard let value = string(attribute) else {
            return nil
        }
        if let role = UIScript.ColorRole(rawValue: value) {
            return .role(role)
        }
        guard let color = Self.color(fromHex: value) else {
            throw invalid(attribute, value)
        }
        return .fixed(color)
    }

    /// Reads a style's font size: a role's name, or a whole number of pixels. Whether the number is
    /// positive is checked with the rest of the document.
    func styleSize(_ attribute: String) throws -> UIScript.StyleSize? {
        guard let value = string(attribute) else {
            return nil
        }
        if let role = UIScript.SizeRole(rawValue: value) {
            return .role(role)
        }
        guard let size = Int(value) else {
            throw invalid(attribute, value)
        }
        return .fixed(size)
    }

    func typeface(_ attribute: String) throws -> UIScript.Typeface? {
        guard let value = string(attribute) else {
            return nil
        }
        guard let typeface = UIScript.Typeface(rawValue: value) else {
            throw invalid(attribute, value)
        }
        return typeface
    }

    func alignment(_ attribute: String) throws -> UIScript.TextAlignment? {
        guard let value = string(attribute) else {
            return nil
        }
        guard let alignment = UIScript.TextAlignment(rawValue: value) else {
            throw invalid(attribute, value)
        }
        return alignment
    }

    func overflow(_ attribute: String) throws -> UIScript.TextOverflow? {
        guard let value = string(attribute) else {
            return nil
        }
        guard let overflow = UIScript.TextOverflow(rawValue: value) else {
            throw invalid(attribute, value)
        }
        return overflow
    }

    func text(literal: String, reference: String) throws -> UIScript.Text? {
        switch (string(literal), string(reference)) {
        case (nil, nil):
            return nil
        case let (value?, nil):
            return .literal(value)
        case let (nil, name?):
            return .string(name)
        case (_?, _?):
            throw UIScriptError.conflictingAttributes(
                element: element.name,
                first: literal,
                second: reference,
                line: element.line
            )
        }
    }

    func unusedAttributes() -> [UIScript.IgnoredAttribute] {
        element.attributes.keys
            .filter { !usedAttributes.contains($0) }
            .sorted()
            .map { UIScript.IgnoredAttribute(element: element.name, attribute: $0, line: element.line) }
    }

    private static func color(fromHex hex: String) -> Color? {
        guard hex.hasPrefix("#") else {
            return nil
        }
        let digits = hex.dropFirst()
        guard digits.count == 6 || digits.count == 8,
              digits.allSatisfy({ $0.isASCII && $0.isHexDigit }),
              let value = UInt32(digits, radix: 16) else {
            return nil
        }
        let rgba = digits.count == 6 ? (value << 8) | 0xFF : value
        return Color(
            r: UInt8(truncatingIfNeeded: rgba >> 24),
            g: UInt8(truncatingIfNeeded: rgba >> 16),
            b: UInt8(truncatingIfNeeded: rgba >> 8),
            a: UInt8(truncatingIfNeeded: rgba)
        )
    }
}
