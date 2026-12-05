import Raylib

/// The name ``UIView`` had before. It's the same class, so code using it keeps working.
@available(*, deprecated, renamed: "UIView")
public typealias UIScriptView = UIView

/// Builds, updates, and draws the controls and visuals a ``UIScript`` document describes.
///
/// The view owns the controls and their interaction state. The host owns game
/// data, actions, and images: it fills lists through ``UIView/list(named:)``, draws into
/// regions, shows and hides things by name, and handles the events ``UIView/update(at:)``
/// returns.
///
/// Create it once and keep it. The host draws any window frame or background
/// behind the view, and it can place one view inside another by drawing it at a
/// region's corner, or in a ``WindowFrame``, without the document changing.
@MainActor
public final class UIView {
    private static let defaultMaximumLength = 256
    private static let defaultTextAreaMaximumLength = 65_536
    private static let textInset = 6
    private static let textLineGap = 4
    private static let missingImageSize: Float = 24
    private static let sliderThumbLength: Float = 10
    private static let tooltipDelay: Float = 0.5
    private static let tooltipPadding: Float = 4
    private static let tooltipGap: Float = 4

    /// The document the view was made from.
    let script: UIScript
    /// The look the view draws with, including its lists and text fields. Setting it takes effect
    /// from the next draw, and keeps every control's text, value, focus, and selection. A document's
    /// styles still win over it.
    public var theme: InterfaceTheme {
        didSet {
            resolvedStyles = Self.resolve(script.styles, in: theme)
            for control in script.controls {
                let style = resolvedStyle(for: control)
                let styled: (any StyledTextControl)? = lists[control.name] ?? textFields[control.name] ?? textAreas[control.name]
                styled?.applyStyle(
                    fontSize: style?.fontSize,
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor
                )
                styled?.theme = theme(for: control.name)
                if let grid = grids[control.name] {
                    grid.applyStyle(fontSize: style?.fontSize, textColor: style?.textColor)
                    grid.theme = theme(for: control.name)
                }
            }
        }
    }

    // The document's styles with their roles and dark twins turned into the theme's colors and
    // sizes, worked out again whenever the theme changes.
    private var resolvedStyles: [String: UIScript.Style]

    private static func resolve(_ styles: [String: UIScript.Style], in theme: InterfaceTheme) -> [String: UIScript.Style] {
        styles.mapValues { $0.resolved(in: theme) }
    }

    /// Returns a control's style with every role and dark twin resolved against the view's theme,
    /// or `nil` when it has none.
    func resolvedStyle(for control: UIScript.Control) -> UIScript.Style? {
        control.style.flatMap { resolvedStyles[$0] }
    }
    private var labels: [String: String]
    private let lists: [String: TextList]
    private let grids: [String: ItemGrid]
    private let textFields: [String: TextField]
    private let textAreas: [String: TextArea]
    // Controls whose style asks for `font="monospace"`.
    private let monospaceNames: Set<String>
    // The appearance font each control's style names, for those whose font loaded.
    private let namedFonts: [String: Font]
    private let textures: [String: Texture2D]
    private let sizes: [String: Vector2]
    private let tooltips: [String: String]
    private var values: [String: Float]
    private var boundsOverrides: [String: Rectangle] = [:]
    private var draggedSlider: (name: String, grab: Float)?

    /// The slider the arrow keys, Home, and End move, if any: the last one pressed, until a press
    /// lands elsewhere or ``clearFocus()`` is called. A host that uses those keys itself, such as to
    /// move a camera, leaves them alone while this is set.
    public private(set) var focusedSlider: String?
    // What the pointer rests on that has a tooltip: a control, or one of a grid's items.
    private var hovered: (control: String, item: Int?)?
    private var hoveredSeconds: Float = 0
    /// The control whose tooltip shows this frame, if any.
    private(set) var pendingTooltip: String?
    /// The grid item whose tooltip shows this frame, when `pendingTooltip` is a grid's.
    private(set) var pendingTooltipItem: Int?
    // What the host hid, and separately what the selected tab and pane leave out, so switching
    // tabs never shows what the host hid.
    private var hiddenNames: Set<String> = []
    private var switchedOffNames: Set<String> = []

    /// The name of the selected pane, or `nil` when the document has no sidebar or no row is
    /// selected. The first pane starts selected. Select another with ``setSelected(_:named:)`` on
    /// its name.
    public private(set) var selectedPane: String?

    /// The name of the selected tab, or `nil` when the document has none. The first tab starts
    /// selected, and one always is. Select another with ``setSelected(_:named:)`` on its toolbar item.
    public private(set) var selectedTab: String?
    private var disabledNames: Set<String> = []
    private var selectedNames: Set<String> = []

    /// The names of image resources the host could not supply, in sorted order.
    ///
    /// Controls and visuals using these images draw a red outline instead. When
    /// they also leave out their size, they use a small fallback size.
    public let missingImages: [String]

    /// The names of appearance fonts the host could not supply, in sorted order.
    ///
    /// Text in a style naming one of these draws in the theme's font instead.
    public let missingFonts: [String]

    /// The names of string resources the host could not supply, in sorted order.
    ///
    /// Controls using these show their table and index instead, so the gap is easy to notice.
    /// A tooltip using one does not show.
    public let missingStrings: [String]

    /// The size edge offsets measure from. It starts as the document's window size, and is never
    /// smaller than the document's `minWidth` and `minHeight`.
    public private(set) var windowSize: Vector2

    /// Something a control reports for the host to act on.
    public enum Event: Equatable, Sendable {
        /// An enabled button was pressed.
        case pressed(control: String)
        /// A text field submitted its text.
        case submitted(control: String, text: String)
        /// A slider moved to a new value, by dragging, a click on its track, or a key. With a
        /// `step`, the value is always on a step.
        case changed(control: String, value: Float)
        /// A slider was let go after a drag, or a key moved it, with the value it ended on: the one
        /// place a host that only wants the final value listens. A drag reports it even when the
        /// value ended where it started.
        case committed(control: String, value: Float)
        /// A click changed the item chosen in a selectable list, a grid, or a sidebar of panes.
        /// `item` is a grid item's or a pane's name, or `nil` for a list's item or an unnamed grid
        /// item.
        case selected(control: String, index: Int, item: String?)
        /// A grid's item was double-clicked. The first click chose it. A list's double-click reports
        /// `submitted` with the item's text instead.
        case submittedItem(control: String, index: Int, item: String?)
    }

    /// Creates the controls for a document.
    ///
    /// - Parameters:
    ///   - script: The document.
    ///   - theme: The colors, fonts, and sizes the view draws with.
    ///   - resolveString: Supplies the text for each localized-string reference, once, during
    ///     creation. A host reading The Sims Online's `.cst` tables can look them up with SwiftCST's
    ///     `UIText.textIfPresent` here. A reference it returns `nil` for shows its table and index
    ///     and appears in ``missingStrings``, which is what happens to every reference by default.
    ///   - loadImage: Supplies each image resource, once, during creation, so a host passing it
    ///     creates the view after `InitWindow`. The host owns the textures and unloads them before
    ///     `CloseWindow`. A control or visual that leaves out its size takes it from one slice of its
    ///     image.
    ///   - loadFont: Supplies each font an appearance style the document uses names, once, during
    ///     creation, after `InitWindow`. The host owns the fonts, as it does textures, and caches
    ///     them, since many windows share them. Text in a style whose font it can't supply draws in
    ///     the theme's font, and the font is listed in ``missingFonts``. The theme's own fonts come
    ///     from ``InterfaceTheme/withFonts(from:loadFont:)``, not from here.
    public init(
        script: UIScript,
        theme: InterfaceTheme = .standard,
        resolveString: (UIScript.StringResource) -> String? = { _ in nil },
        loadImage: (UIScript.ImageResource) -> Texture2D? = { _ in nil },
        loadFont: (UIScript.FontResource) -> Font? = { _ in nil }
    ) {
        self.script = script
        self.theme = theme
        resolvedStyles = Self.resolve(script.styles, in: theme)
        windowSize = Vector2(x: script.window.size.width, y: script.window.size.height)

        var strings: [String: String] = [:]
        var missingStrings: [String] = []
        for (name, resource) in script.resources.strings {
            if let text = resolveString(resource) {
                strings[name] = text
            } else {
                missingStrings.append(name)
            }
        }

        func resolved(_ text: UIScript.Text?) -> String? {
            switch text {
            case nil:
                nil
            case let .literal(value):
                value
            case let .string(name):
                strings[name] ?? script.resources.strings[name].map { "\($0.table)#\($0.index)" }
            }
        }

        var labels: [String: String] = [:]
        var lists: [String: TextList] = [:]
        var textFields: [String: TextField] = [:]
        var textAreas: [String: TextArea] = [:]
        let monospaceNames = Set(script.controls.filter { script.style(for: $0)?.font == .monospace }.map(\.name))

        var fonts: [String: Font] = [:]
        var missingFonts: [String] = []
        for (name, resource) in script.resources.fonts {
            if let font = loadFont(resource), font.texture.id != 0 {
                fonts[name] = font
            } else {
                missingFonts.append(name)
            }
        }
        let namedFonts: [String: Font] = script.controls.reduce(into: [:]) { result, control in
            if let fontName = script.style(for: control)?.fontName, let font = fonts[fontName] {
                result[control.name] = font
            }
        }

        let resolvedStyles = self.resolvedStyles
        for control in script.controls {
            let style = control.style.flatMap { resolvedStyles[$0] }
            let text = resolved(control.text)
            let theme = Self.theme(theme, for: control.name, namedFonts: namedFonts, monospaceNames: monospaceNames)
            switch control.type {
            case .text, .formattedText, .button:
                labels[control.name] = text
            case .list:
                lists[control.name] = TextList(
                    items: text.map { [$0] } ?? [],
                    fontSize: style?.fontSize,
                    theme: theme,
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor,
                    isSelectable: control.isSelectable
                )
            case .textField:
                textFields[control.name] = TextField(
                    text: text ?? "",
                    maximumLength: control.maximumLength ?? Self.defaultMaximumLength,
                    fontSize: style?.fontSize,
                    themeSize: \.body,
                    theme: theme,
                    placeholder: resolved(control.placeholder),
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor,
                    isReadOnly: control.isReadOnly,
                    isSecure: control.isSecure
                )
            case .textArea:
                textAreas[control.name] = TextArea(
                    text: text ?? "",
                    maximumLength: control.maximumLength ?? Self.defaultTextAreaMaximumLength,
                    fontSize: style?.fontSize,
                    themeSize: \.body,
                    theme: theme,
                    placeholder: resolved(control.placeholder),
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor,
                    isReadOnly: control.isReadOnly,
                    follows: control.follows
                )
            case .slider, .progressBar, .region:
                break
            case .grid:
                // Made once the images are loaded, below.
                break
            }
        }

        var textures: [String: Texture2D] = [:]
        var missingImages: [String] = []
        for (name, resource) in script.resources.images {
            if let texture = loadImage(resource) {
                textures[name] = texture
            } else {
                missingImages.append(name)
            }
        }

        var grids: [String: ItemGrid] = [:]
        for control in script.controls {
            guard let layout = control.grid else {
                continue
            }
            let style = control.style.flatMap { resolvedStyles[$0] }
            grids[control.name] = ItemGrid(
                itemSize: Vector2(x: layout.itemSize.width, y: layout.itemSize.height),
                spacing: layout.spacing,
                titles: layout.titles,
                items: layout.items.map { item in
                    let content: ItemGrid.Item.Content = switch item.content {
                    case let .image(name): Self.picture(named: name, script: script, textures: textures)
                    case let .color(color): .color(color)
                    case .plain: .plain
                    }
                    return ItemGrid.Item(
                        name: item.name,
                        title: resolved(item.title) ?? "",
                        content: content,
                        tooltip: item.tooltip.flatMap { strings[$0] }
                    )
                },
                fontSize: style?.fontSize,
                theme: Self.theme(theme, for: control.name, namedFonts: namedFonts, monospaceNames: monospaceNames),
                textColor: style?.textColor
            )
        }

        func size(of frame: UIScript.Frame, image: String?) -> Vector2 {
            var imageWidth = Self.missingImageSize
            var imageHeight = Self.missingImageSize
            if let image, let texture = textures[image], let resource = script.resources.images[image] {
                imageWidth = Float(texture.width) / Float(resource.stateCount)
                imageHeight = Float(texture.height)
            }
            return Vector2(x: frame.width ?? imageWidth, y: frame.height ?? imageHeight)
        }

        var sizes: [String: Vector2] = [:]
        for visual in script.visuals {
            sizes[visual.name] = size(of: visual.frame, image: visual.image)
        }
        for control in script.controls {
            sizes[control.name] = size(of: control.frame, image: control.image)
        }

        for control in script.controls {
            textFields[control.name]?.alignment = control.alignment
            textAreas[control.name]?.alignment = control.alignment
        }

        if let titleField = script.titleField {
            labels[titleField.name] = ""
        }
        self.labels = labels
        menus = script.menus.map { menu in
            var menu = menu
            menu.title = menu.titleString.flatMap { resolved(.string($0)) } ?? menu.title
            menu.entries = menu.entries.map { entry in
                guard case var .item(item) = entry else {
                    return entry
                }
                item.title = item.titleString.flatMap { resolved(.string($0)) } ?? item.title
                return .item(item)
            }
            return menu
        }
        self.lists = lists
        self.grids = grids
        self.textFields = textFields
        self.textAreas = textAreas
        self.monospaceNames = monospaceNames
        self.namedFonts = namedFonts
        self.missingFonts = missingFonts.sorted()
        self.textures = textures
        self.sizes = sizes
        // The appearance's scroll bar art, from the same textures as any image. A part whose
        // image couldn't be loaded is drawn from the theme, and the image is in missingImages.
        if let bar = script.scrollBar {
            func image(_ name: String?) -> ScrollBar.Art.Image? {
                guard let name, let texture = textures[name], let resource = script.resources.images[name] else {
                    return nil
                }
                return ScrollBar.Art.Image(texture: texture, resource: resource)
            }
            let art = ScrollBar.Art(
                up: image(bar.up),
                down: image(bar.down),
                thumb: image(bar.thumb),
                track: image(bar.track),
                thumbCap: bar.thumbCap,
                isPacked: bar.slider != nil,
                slider: image(bar.slider)
            )
            // Packed art sets the bar's width itself, from the images that loaded.
            let width = art.isPacked ? art.packedWidth : bar.width
            for list in lists.values {
                list.useScrollBar(width: width, art: art)
            }
            for area in textAreas.values {
                area.useScrollBar(width: width, art: art)
            }
            for grid in grids.values {
                grid.useScrollBar(width: width, art: art)
            }
        }
        tooltips = script.controls.reduce(into: [:]) { result, control in
            if let name = control.tooltip, let text = strings[name] {
                result[control.name] = text
            }
        }
        values = script.controls.reduce(into: [:]) { result, control in
            if control.type == .slider || control.type == .progressBar {
                result[control.name] = control.valueRange?.lowerBound ?? 0
            }
        }
        hiddenNames = Set(
            script.visuals.filter(\.isInitiallyHidden).map(\.name)
                + script.controls.filter(\.isInitiallyHidden).map(\.name)
        )
        selectedPane = script.sidebar?.panes.first?.name
        self.missingImages = missingImages.sorted()
        self.missingStrings = missingStrings.sorted()
        updateSwitchedOffNames()
        if let first = script.tabs.first {
            selectTab(first.name)
        }
    }

    /// Returns where a control or visual is on the screen, including any size taken from an image.
    ///
    /// A host can use it to handle input in a region.
    ///
    /// - Parameters:
    ///   - name: The control's or visual's name.
    ///   - origin: The view's top-left corner.
    /// - Returns: Its screen bounds, or `nil` when nothing has this name.
    public func bounds(named name: String, at origin: Vector2) -> Rectangle? {
        guard let frame = script.control(named: name)?.frame ?? script.visual(named: name)?.frame else {
            return nil
        }
        return screenRectangle(for: frame, named: name, at: origin)
    }

    private func screenRectangle(
        for frame: UIScript.Frame,
        named name: String,
        at origin: Vector2
    ) -> Rectangle {
        if let override = boundsOverrides[name] {
            return Rectangle(
                x: origin.x + override.x,
                y: origin.y + override.y,
                width: override.width,
                height: override.height
            )
        }
        let size = sizes[name] ?? .zero
        let (x, width) = Self.placement(
            position: frame.x,
            size: size.x,
            leading: frame.edgeOffsets?.left,
            trailing: frame.edgeOffsets?.right,
            available: windowSize.x
        )
        let (y, height) = Self.placement(
            position: frame.y,
            size: size.y,
            leading: frame.edgeOffsets?.top,
            trailing: frame.edgeOffsets?.bottom,
            available: windowSize.y
        )
        return Rectangle(x: origin.x + x, y: origin.y + y, width: width, height: height)
    }

    private static func placement(
        position: Float,
        size: Float,
        leading: Float?,
        trailing: Float?,
        available: Float
    ) -> (position: Float, size: Float) {
        switch (leading, trailing) {
        case let (leading?, trailing?):
            (leading, max(0, available - leading - trailing))
        case let (nil, trailing?):
            (available - trailing - size, size)
        case let (leading?, nil):
            (leading, size)
        case (nil, nil):
            (position, size)
        }
    }

    /// Sets the size edge offsets measure from, such as a resized screen. It starts as the
    /// document's window size.
    ///
    /// On an axis where `size` is smaller than the document's `minWidth` or `minHeight`, the view
    /// uses the minimum, so anchored controls don't run into each other. Size the window around
    /// the view from `windowSize` afterward.
    public func setWindowSize(_ size: Vector2) {
        guard let minimum = script.window.minSize else {
            windowSize = size
            return
        }
        windowSize = Vector2(x: max(size.x, minimum.width), y: max(size.y, minimum.height))
    }

    /// Returns where to draw a panel against the edge its document names.
    ///
    /// The height is ``windowSize``'s, so call ``setWindowSize(_:)`` first when stretching the panel.
    ///
    /// - Parameters:
    ///   - screen: The screen's size.
    ///   - x: How far from the screen's left the panel sits. Where along its edge a panel goes is the
    ///     host's choice.
    /// - Returns: The panel's top-left corner, or `nil` for a document with a `<Window>`.
    public func panelOrigin(onScreen screen: Vector2, x: Float = 0) -> Vector2? {
        switch script.panelEdge {
        case .top?:
            Vector2(x: x, y: 0)
        case .bottom?:
            Vector2(x: x, y: screen.y - windowSize.y)
        case nil:
            nil
        }
    }

    /// Places a control or visual within the view, replacing its document position, size, and
    /// edge offsets.
    ///
    /// Some `.uis` controls leave these for game code to set, and ``UIScript/setting(named:)``
    /// may hold the values to use.
    ///
    /// - Parameters:
    ///   - bounds: The new bounds, relative to the view's corner.
    ///   - name: The control's or visual's name.
    public func setBounds(_ bounds: Rectangle, named name: String) {
        boundsOverrides[name] = bounds
    }

    /// The menus the view's document puts in a global menu bar, with titles from string tables
    /// resolved. A view doesn't draw them: a host shows them in a ``MenuBar`` while the view's
    /// window is in front.
    ///
    /// A title whose string the view couldn't resolve shows its table and index, and the string
    /// is listed in ``missingStrings``, as for a control's text.
    public let menus: [UIScript.Menu]

    /// Returns the list with this name, or `nil` when no list has it.
    ///
    /// Documents load at runtime, so look up the controls a host depends on at
    /// startup and report any that are missing.
    public func list(named name: String) -> TextList? {
        lists[name]
    }

    /// Returns the grid with this name, or `nil` when no grid has it.
    ///
    /// It starts with the items the document lists. Replace `items` to show the host's own, such
    /// as pictures it loaded itself, or the document's images through ``gridPicture(named:)``.
    public func grid(named name: String) -> ItemGrid? {
        grids[name]
    }

    /// What a grid item shows for the document's image with this name: the image's first slice,
    /// or a missing picture when the host couldn't supply the image or the document has none by
    /// this name.
    public func gridPicture(named name: String) -> ItemGrid.Item.Content {
        Self.picture(named: name, script: script, textures: textures)
    }

    private static func picture(named name: String, script: UIScript, textures: [String: Texture2D]) -> ItemGrid.Item.Content {
        guard let texture = textures[name], let resource = script.resources.images[name] else {
            return .image(nil)
        }
        let source = resource.sourceRectangle(
            for: .normal,
            textureWidth: Float(texture.width),
            textureHeight: Float(texture.height)
        )
        return .image(texture, source: source)
    }

    /// Returns the text field with this name, or `nil` when no text field has it.
    public func textField(named name: String) -> TextField? {
        textFields[name]
    }

    /// Returns the text area with this name, or `nil` when no text area has it.
    public func textArea(named name: String) -> TextArea? {
        textAreas[name]
    }

    /// Returns the text of a text, formatted text, button, text field, or text area control, or of
    /// the document's title field, or `nil` when it has none.
    ///
    /// Typing in a text area reports no event, so read its text here when the host needs it. While
    /// the title field is being edited, this is what has been typed so far.
    public func text(named name: String) -> String? {
        textFields[name]?.text ?? textAreas[name]?.text ?? labels[name]
    }

    /// Replaces the text of a text, formatted text, button, text field, or text area control, or of
    /// the document's title field.
    ///
    /// This is cheap enough to call every frame, for example for a clock or a
    /// balance. Other controls and unknown names are left alone.
    ///
    /// - Parameters:
    ///   - text: The new text.
    ///   - name: The control's name.
    public func setText(_ text: String, named name: String) {
        if let field = textFields[name] {
            field.text = text
            return
        }
        if let area = textAreas[name] {
            if area.text != text {
                area.text = text
            }
            return
        }
        if name == script.titleField?.name {
            labels[name] = text
            return
        }
        switch script.control(named: name)?.type {
        case .text, .formattedText, .button:
            labels[name] = text
        default:
            break
        }
    }

    /// Returns the value of a slider or progress bar, or `nil` when no such control has this name.
    public func value(named name: String) -> Float? {
        values[name]
    }

    /// Sets the value of a slider or progress bar, kept within its range and, for a slider with a
    /// `step`, on the nearest step. This is cheap enough to call every frame. It reports no
    /// event, and other controls are left alone.
    ///
    /// - Parameters:
    ///   - value: The new value.
    ///   - name: The slider's or progress bar's name.
    public func setValue(_ value: Float, named name: String) {
        guard values[name] != nil, value.isFinite, let control = script.control(named: name) else {
            return
        }
        values[name] = Self.snapped(value, for: control)
    }

    /// A value kept within a control's range and, for a slider with a step, on the nearest step,
    /// never past the last step that fits in the range.
    static func snapped(_ value: Float, for control: UIScript.Control) -> Float {
        let range = range(of: control)
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        guard control.type == .slider, let step = control.step else {
            return clamped
        }
        let steps = ((clamped - range.lowerBound) / step).rounded()
        let last = (((range.upperBound - range.lowerBound) / step) + 0.0001).rounded(.down)
        return range.lowerBound + (min(steps, last) * step)
    }

    private static func range(of control: UIScript.Control) -> ClosedRange<Float> {
        control.valueRange ?? 0...1
    }

    private func fraction(of control: UIScript.Control) -> Float {
        let range = Self.range(of: control)
        return ((values[control.name] ?? range.lowerBound) - range.lowerBound)
            / (range.upperBound - range.lowerBound)
    }

    /// Removes keyboard focus from the view's text fields, text areas, and sliders. Call this when a view
    /// stops being shown, so it does not hold focus while it is away.
    public func clearFocus() {
        focusedSlider = nil
        for field in textFields.values {
            field.setFocused(false)
        }
        for area in textAreas.values {
            area.setFocused(false)
        }
    }

    /// Returns whether `point` is over a visible control or visual in a view whose corner is at
    /// `origin`.
    ///
    /// Use this to keep a click on the interface from also reaching the game
    /// behind it. A background the host draws itself is not part of the view.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - origin: The view's top-left corner.
    public func containsPoint(_ point: Vector2, origin: Vector2) -> Bool {
        let names = script.controls.map(\.name) + script.visuals.map(\.name)
        return names.contains { name in
            guard isShown(name), let bounds = bounds(named: name, at: origin) else {
                return false
            }
            return CheckCollisionPointRec(point, bounds)
        }
    }

    /// Shows or hides a control or visual. A hidden one takes no input and draws nothing.
    ///
    /// - Parameters:
    ///   - isHidden: Whether to hide it.
    ///   - name: The control's or visual's name.
    public func setHidden(_ isHidden: Bool, named name: String) {
        if isHidden {
            hiddenNames.insert(name)
            textFields[name]?.setFocused(false)
            textAreas[name]?.setFocused(false)
        } else {
            hiddenNames.remove(name)
        }
    }

    /// Returns whether the host hid a control or visual. One outside the selected tab or pane
    /// isn't shown either, but isn't hidden by the host.
    public func isHidden(named name: String) -> Bool {
        hiddenNames.contains(name)
    }

    /// Whether a control or visual draws and takes input: the host hasn't hidden it, and it's in
    /// the selected tab and pane, or in none.
    func isShown(_ name: String) -> Bool {
        !hiddenNames.contains(name) && !switchedOffNames.contains(name)
    }

    private func selectTab(_ tab: String) {
        for item in script.toolbarItems where item.tab != nil {
            if item.tab == tab {
                selectedNames.insert(item.name)
            } else {
                selectedNames.remove(item.name)
            }
        }
        guard tab != selectedTab else {
            return
        }
        selectedTab = tab
        updateSwitchedOffNames()
    }

    private func selectPane(_ pane: String?) {
        guard pane != selectedPane else {
            return
        }
        selectedPane = pane
        updateSwitchedOffNames()
    }

    private func updateSwitchedOffNames() {
        let tabs = script.tabs.filter { $0.name != selectedTab }.flatMap(\.contents)
        let panes = (script.sidebar?.panes ?? []).filter { $0.name != selectedPane }.flatMap(\.contents)
        switchedOffNames = Set(tabs + panes)
        for name in switchedOffNames {
            textFields[name]?.setFocused(false)
            textAreas[name]?.setFocused(false)
        }
    }

    /// Enables or disables a button, slider, toolbar item, or title field. A disabled button shows
    /// its disabled image and absorbs presses without reporting them. A disabled slider cannot be
    /// dragged. A disabled toolbar item dims and ignores clicks, and a disabled title field can't be
    /// edited.
    ///
    /// - Parameters:
    ///   - isDisabled: Whether to disable it.
    ///   - name: The control's name.
    public func setDisabled(_ isDisabled: Bool, named name: String) {
        if isDisabled {
            disabledNames.insert(name)
        } else {
            disabledNames.remove(name)
        }
    }

    /// Returns whether a button, slider, toolbar item, or title field is disabled.
    public func isDisabled(named name: String) -> Bool {
        disabledNames.contains(name)
    }

    /// Selects or deselects a button or toolbar item, for a toggle or a choice among them. A selected
    /// button shows its pressed image and selected text color, a selected toolbar item shows held
    /// down, and both still report presses.
    ///
    /// Selecting a toolbar item that names a tab selects that tab, showing its controls and
    /// visuals in place of the other tabs', and reports no event. One tab is always selected, so
    /// deselecting a tab's item does nothing.
    ///
    /// Selecting a pane by its name selects its sidebar row, showing its controls and visuals in
    /// place of the other panes', and reports no event. Deselecting the selected pane leaves no
    /// row selected, which shows only what's in no pane.
    ///
    /// - Parameters:
    ///   - isSelected: Whether to select it.
    ///   - name: The button's, toolbar item's, or pane's name.
    public func setSelected(_ isSelected: Bool, named name: String) {
        if let tab = script.toolbarItems.first(where: { $0.name == name })?.tab {
            if isSelected {
                selectTab(tab)
            }
            return
        }
        if script.sidebar?.panes.contains(where: { $0.name == name }) == true {
            if isSelected {
                selectPane(name)
            } else if selectedPane == name {
                selectPane(nil)
            }
            return
        }
        if isSelected {
            selectedNames.insert(name)
        } else {
            selectedNames.remove(name)
        }
    }

    /// Returns whether a button, toolbar item, or pane is selected.
    public func isSelected(named name: String) -> Bool {
        selectedNames.contains(name) || (selectedPane != nil && selectedPane == name)
    }

    /// Handles this frame's input for a view whose corner is at `origin`.
    ///
    /// A press on a list's or text area's scroll bar is that control's alone: it presses no
    /// button, selects nothing, and leaves focus where it was.
    public func update(at origin: Vector2) -> [Event] {
        var events: [Event] = []
        let pointer = GetMousePosition()
        let isPressed = IsMouseButtonPressed(MouseButton.left)
        let pressedBar = isPressed ? scrollBarControl(at: pointer, origin: origin) : nil
        if isPressed, pressedBar == nil {
            if let event = pressButton(at: pointer, origin: origin) {
                events.append(event)
            }
            if let event = selectItem(at: pointer, origin: origin, time: GetTime()) {
                events.append(event)
            }
            if !beginSliderDrag(at: pointer, origin: origin) {
                focusedSlider = nil
            }
        }
        if IsMouseButtonDown(MouseButton.left) {
            if let event = dragSlider(to: pointer, origin: origin) {
                events.append(event)
            }
        } else if let event = releaseSlider() {
            events.append(event)
        }
        events += sliderKeyEvents()
        for control in script.controls where isShown(control.name) {
            let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
            // A press was handled above, so it reaches only the topmost control. A press on a
            // scroll bar goes only to its own control, so no other one takes or drops focus.
            if let pressedBar, pressedBar != control.name {
                continue
            }
            if !isPressed || pressedBar != nil {
                lists[control.name]?.update(in: bounds)
                grids[control.name]?.update(in: bounds)
            }
            if case let .submitted(text)? = textFields[control.name]?.update(in: bounds) {
                events.append(.submitted(control: control.name, text: text))
            }
            _ = textAreas[control.name]?.update(in: bounds)
        }
        updateTooltip(
            pointer: pointer,
            origin: origin,
            elapsed: IsMouseButtonDown(MouseButton.left) ? -.infinity : GetFrameTime()
        )
        return events
    }

    private func topmostControl(at point: Vector2, origin: Vector2) -> UIScript.Control? {
        script.controls.last { control in
            isShown(control.name)
                && CheckCollisionPointRec(point, screenRectangle(for: control.frame, named: control.name, at: origin))
        }
    }

    /// Applies a click at `time`, in seconds, to the item under `point` when a selectable list or
    /// a grid is the topmost control there. A changed choice reports `.selected`. A double-click
    /// reports `.submitted` with a list item's text, or `.submittedItem` for a grid's item.
    func selectItem(at point: Vector2, origin: Vector2, time: Double) -> Event? {
        guard let control = topmostControl(at: point, origin: origin) else {
            return nil
        }
        let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
        if let grid = grids[control.name] {
            switch grid.select(at: point, in: bounds, time: time) {
            case let .selected(index)?:
                return .selected(control: control.name, index: index, item: grid.items[index].name)
            case let .submitted(index)?:
                return .submittedItem(control: control.name, index: index, item: grid.items[index].name)
            case nil:
                return nil
            }
        }
        guard let list = lists[control.name] else {
            return nil
        }
        switch list.select(at: point, in: bounds, time: time) {
        case let .selected(index)?:
            return .selected(control: control.name, index: index, item: nil)
        case let .submitted(index)?:
            return .submitted(control: control.name, text: list.items[index])
        case nil:
            return nil
        }
    }

    /// The name of the list, text area, or grid whose scroll bar is under `point`, when it's the
    /// topmost control there.
    func scrollBarControl(at point: Vector2, origin: Vector2) -> String? {
        guard let control = topmostControl(at: point, origin: origin) else {
            return nil
        }
        let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
        let isOnBar = lists[control.name]?.scrollBarContains(point, in: bounds)
            ?? textAreas[control.name]?.scrollBarContains(point, in: bounds)
            ?? grids[control.name]?.scrollBarContains(point, in: bounds)
            ?? false
        return isOnBar ? control.name : nil
    }

    // The theme a control draws and measures with: the view's, in the appearance font its style
    // names, or in its monospace font when the style asks for one.
    func theme(for name: String) -> InterfaceTheme {
        Self.theme(theme, for: name, namedFonts: namedFonts, monospaceNames: monospaceNames)
    }

    private static func theme(
        _ theme: InterfaceTheme,
        for name: String,
        namedFonts: [String: Font],
        monospaceNames: Set<String>
    ) -> InterfaceTheme {
        if let font = namedFonts[name] {
            return theme.drawing(in: font)
        }
        return monospaceNames.contains(name) ? theme.monospaced : theme
    }

    /// Tracks how long the pointer has rested on the topmost control under it, or on one of a
    /// grid's items, which has a tooltip of its own. A negative `elapsed` starts the wait again,
    /// which is how a held button dismisses a tooltip.
    func updateTooltip(pointer: Vector2, origin: Vector2, elapsed: Float) {
        let now = tooltipTarget(at: pointer, origin: origin)
        if now?.control != hovered?.control || now?.item != hovered?.item {
            hovered = now
            hoveredSeconds = 0
        }
        hoveredSeconds = max(0, hoveredSeconds + elapsed)
        let shows = hoveredSeconds >= Self.tooltipDelay
        pendingTooltip = shows ? now?.control : nil
        pendingTooltipItem = shows ? now?.item : nil
    }

    // The control, or grid item, under `pointer` whose tooltip would show. Over a grid, an item's
    // own tooltip wins over the grid's.
    private func tooltipTarget(at pointer: Vector2, origin: Vector2) -> (control: String, item: Int?)? {
        guard let control = topmostControl(at: pointer, origin: origin) else {
            return nil
        }
        if let grid = grids[control.name],
           let index = grid.itemIndex(at: pointer, in: screenRectangle(for: control.frame, named: control.name, at: origin)),
           grid.tooltip(forItem: index)?.isEmpty == false {
            return (control.name, index)
        }
        return tooltips[control.name]?.isEmpty == false ? (control.name, nil) : nil
    }

    /// Starts dragging the topmost visible, enabled slider under `point`. Pressing the track
    /// away from the thumb moves the thumb's center to the pointer.
    func beginSliderDrag(at point: Vector2, origin: Vector2) -> Bool {
        for control in script.controls.reversed()
        where control.type == .slider && isShown(control.name) {
            let track = screenRectangle(for: control.frame, named: control.name, at: origin)
            guard CheckCollisionPointRec(point, track) else {
                continue
            }
            guard !disabledNames.contains(control.name) else {
                return false
            }
            let thumb = sliderThumb(of: control, in: track)
            let isVertical = Self.isVertical(track)
            let grab = CheckCollisionPointRec(point, thumb)
                ? (isVertical ? point.y - thumb.y : point.x - thumb.x)
                : (isVertical ? thumb.height : thumb.width) / 2
            draggedSlider = (control.name, grab)
            focusedSlider = control.name
            return true
        }
        return false
    }

    /// Moves the dragged slider toward `point`, reporting a change to a slider's value.
    func dragSlider(to point: Vector2, origin: Vector2) -> Event? {
        guard let dragged = draggedSlider, let control = script.control(named: dragged.name),
              isShown(dragged.name), !disabledNames.contains(dragged.name) else {
            draggedSlider = nil
            return nil
        }
        let track = screenRectangle(for: control.frame, named: control.name, at: origin)
        let thumb = sliderThumb(of: control, in: track)
        let isVertical = Self.isVertical(track)
        let along = Self.sliderFraction(
            pointer: isVertical ? point.y : point.x,
            trackStart: isVertical ? track.y : track.x,
            trackLength: isVertical ? track.height : track.width,
            thumbLength: isVertical ? thumb.height : thumb.width,
            grab: dragged.grab
        )
        // An upright slider runs bottom to top, so its lowest value is at the bottom.
        let fraction = isVertical ? 1 - along : along
        let range = Self.range(of: control)
        let value = Self.snapped(range.lowerBound + (fraction * (range.upperBound - range.lowerBound)), for: control)
        guard value != values[control.name] else {
            return nil
        }
        values[control.name] = value
        return .changed(control: control.name, value: value)
    }

    /// Ends a slider drag, reporting `.committed` with the value it ended on, even an unchanged
    /// one. Returns `nil` when no slider was being dragged.
    func releaseSlider() -> Event? {
        defer {
            draggedSlider = nil
        }
        guard let name = draggedSlider?.name, let value = values[name] else {
            return nil
        }
        return .committed(control: name, value: value)
    }

    /// What a key does to the focused slider.
    enum SliderKey {
        /// Up or Right: a step, or a tenth of the range without one, toward the top.
        case increase
        /// Down or Left: the same toward the bottom.
        case decrease
        /// Home: the bottom of the range.
        case toStart
        /// End: the top of the range.
        case toEnd
    }

    /// Moves the focused slider by a key, reporting `.changed` then `.committed` when its value
    /// moves, and nothing when it can't, such as at an end, or while it's hidden or disabled.
    func pressSliderKey(_ key: SliderKey) -> [Event] {
        guard let name = focusedSlider, isShown(name), !disabledNames.contains(name),
              let control = script.control(named: name), let current = values[name] else {
            return []
        }
        let range = Self.range(of: control)
        let step = control.step ?? ((range.upperBound - range.lowerBound) / 10)
        let target = switch key {
        case .increase: current + step
        case .decrease: current - step
        case .toStart: range.lowerBound
        case .toEnd: range.upperBound
        }
        let value = Self.snapped(target, for: control)
        guard value != current else {
            return []
        }
        values[name] = value
        return [.changed(control: name, value: value), .committed(control: name, value: value)]
    }

    // This frame's keys for the focused slider. Arrows repeat while held; Home and End don't.
    private func sliderKeyEvents() -> [Event] {
        guard focusedSlider != nil else {
            return []
        }
        func pressed(_ key: KeyboardKey) -> Bool {
            IsKeyPressed(key) || IsKeyPressedRepeat(key)
        }
        var events: [Event] = []
        if pressed(.right) || pressed(.up) {
            events += pressSliderKey(.increase)
        }
        if pressed(.left) || pressed(.down) {
            events += pressSliderKey(.decrease)
        }
        if IsKeyPressed(.home) {
            events += pressSliderKey(.toStart)
        }
        if IsKeyPressed(.end) {
            events += pressSliderKey(.toEnd)
        }
        return events
    }

    /// Converts a pointer position to a slider position from 0 to 1. The thumb travels inside
    /// the track's one-pixel border.
    static func sliderFraction(
        pointer: Float,
        trackStart: Float,
        trackLength: Float,
        thumbLength: Float,
        grab: Float
    ) -> Float {
        let room = trackLength - 2 - thumbLength
        guard room > 0 else {
            return 0
        }
        return min(max((pointer - grab - trackStart - 1) / room, 0), 1)
    }

    // A slider runs along its longer side; a square one runs across.
    private static func isVertical(_ track: Rectangle) -> Bool {
        track.height > track.width
    }

    private func sliderThumb(of control: UIScript.Control, in track: Rectangle) -> Rectangle {
        let fraction = fraction(of: control)
        let length = Self.sliderThumbLength
        let width = max(0, track.width - 2)
        let height = max(0, track.height - 2)
        if Self.isVertical(track) {
            let thumb = min(length, height)
            return Rectangle(x: track.x + 1, y: track.y + 1 + ((height - thumb) * (1 - fraction)), width: width, height: thumb)
        }
        let thumb = min(length, width)
        return Rectangle(x: track.x + 1 + ((width - thumb) * fraction), y: track.y + 1, width: thumb, height: height)
    }

    /// Applies a press to the topmost visible button under a point.
    ///
    /// - Parameters:
    ///   - point: Where the press landed, in screen coordinates.
    ///   - origin: The view's top-left corner.
    /// - Returns: ``Event/pressed(control:)`` when the button is enabled, or `nil`.
    public func pressButton(at point: Vector2, origin: Vector2) -> Event? {
        for control in script.controls.reversed()
        where control.type == .button && isShown(control.name) {
            guard CheckCollisionPointRec(point, screenRectangle(for: control.frame, named: control.name, at: origin)) else {
                continue
            }
            guard !disabledNames.contains(control.name) else {
                return nil
            }
            return .pressed(control: control.name)
        }
        return nil
    }

    /// Draws the visible visuals, then the visible controls in document order, later ones on top.
    ///
    /// - Parameters:
    ///   - origin: The view's top-left corner.
    ///   - drawRegion: Draws into each visible region, given its name and screen bounds, in its place
    ///     in that order.
    public func draw(
        at origin: Vector2,
        drawRegion: (_ name: String, _ bounds: Rectangle) -> Void = { _, _ in }
    ) {
        for visual in script.visuals where isShown(visual.name) {
            drawImage(
                named: visual.image,
                state: .normal,
                in: screenRectangle(for: visual.frame, named: visual.name, at: origin)
            )
        }
        for control in script.controls where isShown(control.name) {
            let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
            switch control.type {
            case .text:
                drawText(of: control, in: bounds, inset: 0)
            case .formattedText:
                theme.fillRectangle(bounds, resolvedStyle(for: control)?.backgroundColor ?? theme.panel)
                drawText(of: control, in: bounds, inset: Self.textInset)
            case .button:
                drawButton(control, in: bounds)
            case .textField:
                textFields[control.name]?.draw(in: bounds)
            case .textArea:
                textAreas[control.name]?.draw(in: bounds)
            case .list:
                lists[control.name]?.draw(in: bounds)
            case .slider:
                drawSlider(control, in: bounds)
            case .progressBar:
                drawProgressBar(control, in: bounds)
            case .region:
                drawRegion(control.name, bounds)
            case .grid:
                grids[control.name]?.draw(in: bounds)
            }
        }
    }

    /// Draws the tooltip of the control the pointer has rested on, if any.
    ///
    /// Call this after drawing every view, so nothing covers the tooltip. It shows after a
    /// ``update(at:)`` in the same frame, so a view the host stops updating shows none.
    public func drawTooltip(at origin: Vector2) {
        defer {
            pendingTooltip = nil
            pendingTooltipItem = nil
        }
        guard let name = pendingTooltip, let control = script.control(named: name) else {
            return
        }
        let controlBounds = screenRectangle(for: control.frame, named: name, at: origin)
        var text = tooltips[name]
        var anchor = controlBounds
        // A grid item's tooltip sits under the item.
        if let index = pendingTooltipItem, let grid = grids[name] {
            text = grid.tooltip(forItem: index)
            anchor = grid.cell(of: index, in: controlBounds) ?? controlBounds
        }
        guard let text else {
            return
        }
        let bounds = Self.tooltipBounds(
            textWidth: Float(theme.textWidth(of: text, size: theme.textSizes.tooltip)),
            textHeight: Float(theme.textSizes.tooltip),
            below: anchor,
            screen: Vector2(x: Float(GetScreenWidth()), y: Float(GetScreenHeight()))
        )
        theme.fillRectangle(bounds, theme.panel)
        theme.outlineRectangle(bounds, theme.border)
        theme.drawText(
            text,
            x: Int(clamping: bounds.x + Self.tooltipPadding),
            y: Int(clamping: bounds.y + Self.tooltipPadding),
            size: theme.textSizes.tooltip,
            color: theme.text
        )
    }

    /// Places a tooltip under its control, above it when there is no room below, and on screen.
    static func tooltipBounds(textWidth: Float, textHeight: Float, below control: Rectangle, screen: Vector2) -> Rectangle {
        let width = textWidth + (tooltipPadding * 2)
        let height = textHeight + (tooltipPadding * 2)
        let below = control.y + control.height + tooltipGap
        let y = below + height <= screen.y ? below : control.y - tooltipGap - height
        return Rectangle(
            x: max(0, min(control.x, screen.x - width)),
            y: max(0, y),
            width: width,
            height: height
        )
    }

    private func drawImage(named name: String, state: UIScript.ButtonState, in bounds: Rectangle) {
        guard let texture = textures[name], let resource = script.resources.images[name] else {
            DrawRectangleLinesEx(bounds, 1, theme.error)
            return
        }
        DrawTexturePro(
            texture,
            resource.sourceRectangle(for: state, textureWidth: Float(texture.width), textureHeight: Float(texture.height)),
            bounds,
            .zero,
            0,
            .white
        )
    }

    private func drawText(of control: UIScript.Control, in bounds: Rectangle, inset: Int) {
        guard let label = labels[control.name] else {
            return
        }
        let theme = self.theme(for: control.name)
        let style = resolvedStyle(for: control)
        let fontSize = style?.fontSize ?? theme.textSizes.body
        let left = Int(clamping: bounds.x) + inset
        let room = Int(clamping: bounds.width) - (inset * 2)
        var y = Int(clamping: bounds.y) + inset
        for line in label.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            let x = left + control.alignment.offset(ofWidth: theme.textWidth(of: line, size: fontSize), in: room)
            theme.drawText(line, x: x, y: y, size: fontSize, color: style?.textColor ?? theme.text)
            y += fontSize + Self.textLineGap
        }
    }

    private func buttonState(of control: UIScript.Control, in bounds: Rectangle) -> UIScript.ButtonState {
        if disabledNames.contains(control.name) {
            return .disabled
        }
        if selectedNames.contains(control.name) {
            return .pressed
        }
        guard CheckCollisionPointRec(GetMousePosition(), bounds) else {
            return .normal
        }
        return IsMouseButtonDown(MouseButton.left) ? .pressed : .hovered
    }

    private func drawButton(_ control: UIScript.Control, in bounds: Rectangle) {
        let style = resolvedStyle(for: control)
        let state = buttonState(of: control, in: bounds)
        if let image = control.image {
            drawImage(named: image, state: state, in: bounds)
        } else {
            theme.fillRectangle(bounds, style?.backgroundColor ?? theme.panel)
            theme.outlineRectangle(bounds, style?.borderColor ?? theme.border)
        }
        guard let label = labels[control.name] else {
            return
        }
        let theme = self.theme(for: control.name)
        let fontSize = style?.fontSize ?? theme.textSizes.body
        theme.drawText(
            label,
            x: Int(clamping: bounds.x + ((bounds.width - Float(theme.textWidth(of: label, size: fontSize))) / 2)),
            y: Int(clamping: bounds.y + ((bounds.height - Float(fontSize)) / 2)),
            size: fontSize,
            color: style?.textColor(for: state) ?? (state == .disabled ? theme.secondaryText : theme.text)
        )
    }

    private func drawSlider(_ control: UIScript.Control, in bounds: Rectangle) {
        let style = resolvedStyle(for: control)
        theme.fillRectangle(bounds, style?.backgroundColor ?? theme.panel)
        // Outlined in the accent while it has the keyboard, as a focused text field is.
        theme.outlineRectangle(bounds, focusedSlider == control.name ? theme.accent : (style?.borderColor ?? theme.border))
        let color = disabledNames.contains(control.name) ? theme.secondaryText : (style?.fillColor ?? theme.accent)
        theme.fillRectangle(sliderThumb(of: control, in: bounds), color)
    }

    private func drawProgressBar(_ control: UIScript.Control, in bounds: Rectangle) {
        let style = resolvedStyle(for: control)
        theme.fillRectangle(bounds, style?.backgroundColor ?? theme.panel)
        var filled = bounds
        filled.width *= fraction(of: control)
        theme.fillRectangle(filled, style?.fillColor ?? theme.accent)
        theme.outlineRectangle(bounds, style?.borderColor ?? theme.border)
    }
}

/// A control a document styles, which its view restyles when the theme changes.
@MainActor
protocol StyledTextControl: AnyObject {
    var theme: InterfaceTheme { get set }
    func applyStyle(fontSize: Int?, textColor: Color?, backgroundColor: Color?, borderColor: Color?)
}

extension TextList: StyledTextControl {}
extension TextField: StyledTextControl {}
extension TextArea: StyledTextControl {}
