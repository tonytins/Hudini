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
    private static let buttonLabelInset = 4
    private static let alignedLabelInset = 10
    private static let selectedPictureBorder = 3
    private static let missingImageSize: Float = 24
    private static let sliderThumbLength: Float = 10
    private static let checkboxGap: Float = 8
    private static let tooltipDelay: Float = 0.5
    private static let tooltipPadding: Float = 4
    private static let tooltipGap: Float = 4

    /// The document the view was made from, with the rows a game has given its repeating instances.
    private(set) var script: UIScript
    /// The look the view draws with, including its lists and text fields. Setting it takes effect
    /// from the next draw, and keeps every control's text, value, focus, and selection. A document's
    /// styles still win over it.
    public var theme: InterfaceTheme {
        didSet {
            shownTexts = [:]
            layouts = nil
            openPopupWidth = nil
            resolvedStyles = Self.resolve(script.styles, in: theme)
            for control in script.controls {
                applyStyle(to: control)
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
        styleName(of: control.name).flatMap { resolvedStyles[$0] }
    }

    // The styles ``setStyle(_:named:)`` gave controls and boxes, in place of the document's.
    private var givenStyles: [String: String] = [:]

    func styleName(of name: String) -> String? {
        givenStyles[name] ?? documentStyle(of: name)
    }

    private func documentStyle(of name: String) -> String? {
        script.control(named: name)?.style ?? script.box(named: name)?.style
    }

    /// Gives a control or box another style while the game runs, such as a figure that turns from `good` to
    /// `warning`.
    ///
    /// A control keeps its text, value, focus, and selection. The style is one the document or its
    /// appearance defines, whether or not anything used it before.
    ///
    /// - Parameters:
    ///   - style: The style's name, or `nil` to go back to the document's.
    ///   - name: The control's or box's name.
    /// - Returns: Whether the view has both it and the style. When it doesn't, nothing changes.
    @discardableResult
    public func setStyle(_ style: String?, named name: String) -> Bool {
        !isOutOfReach(name) && changeStyle(style, of: name)
    }

    // The calls a game makes by name leave what's inside an instance alone, and its properties reach it
    // through these.
    func changeStyle(_ style: String?, of name: String) -> Bool {
        let control = script.control(named: name)
        guard control != nil || script.box(named: name) != nil, style.map({ script.styles[$0] != nil }) ?? true else {
            return false
        }
        // A game may set this every frame, and measuring text again isn't free.
        guard style ?? documentStyle(of: name) != styleName(of: name) else {
            return true
        }
        givenStyles[name] = style
        // A box's style is only its colors, which drawing looks up.
        guard let control else {
            return true
        }
        applyStyle(to: control)
        shownTexts[name] = nil
        layouts = nil
        openPopupWidth = nil
        return true
    }

    private func applyStyle(to control: UIScript.Control) {
        let style = resolvedStyle(for: control)
        let styled: (any StyledTextControl)? = lists[control.name] ?? textFields[control.name] ?? textAreas[control.name]
        styled?.applyStyle(
            fontSize: style?.fontSize,
            textColor: style?.textColor,
            backgroundColor: style?.backgroundColor,
            borderColor: style?.borderColor
        )
        styled?.theme = theme(for: control.name)
    }
    private var labels: [String: String] = [:]

    /// Loads the fonts the document's styles name again, such as larger ones for a new
    /// ``InterfaceScale``.
    ///
    /// The theme's own fonts stay, so set ``theme`` as well. The host still owns the old fonts, and
    /// unloads them once nothing draws with them.
    ///
    /// - Parameter loadFont: Supplies each font, as for
    ///   ``init(script:theme:resolveString:loadImage:loadFont:)``. ``missingFonts`` lists those it can't.
    public func reloadFonts(_ loadFont: (UIScript.FontResource) -> Font?) {
        (namedFonts, missingFonts) = Self.loadFonts(of: script, with: loadFont)
        // Setting the theme hands each control its font, and measures its text again.
        let theme = theme
        self.theme = theme
    }

    // The fonts the document's styles name, by name, and the names of those that couldn't be loaded.
    private static func loadFonts(
        of script: UIScript,
        with loadFont: (UIScript.FontResource) -> Font?
    ) -> (byName: [String: Font], missing: [String]) {
        var fonts: [String: Font] = [:]
        var missing: [String] = []
        for (name, resource) in script.resources.fonts {
            if let font = loadFont(resource), font.texture.id != 0 {
                fonts[name] = font
            } else {
                missing.append(name)
            }
        }
        return (fonts, missing.sorted())
    }

    // What a control with an `overflow` shows, kept until its text, room, or size changes. The
    // theme's fonts aren't compared, so setting the theme empties it.
    private struct ShownText {
        let label: String
        let room: Int
        let fontSize: Int
        let lines: [String]
    }
    private var shownTexts: [String: ShownText] = [:]
    private(set) var lists: [String: TextList] = [:]
    // The document's containers by name, and each control or visual they hold, with its
    // container and its place in it.
    private var containers: [String: any Container] = [:]
    private var containedIn: [String: (container: String, index: Int)] = [:]
    // The instances that repeat, by name, and the one each row belongs to, by the row's.
    private var repeaters: [String: UIScript.Repeater] = [:]
    private var repeatersOfRows: [String: String] = [:]
    // The grids and stacks that hold an instance that repeats.
    private var holdersOfRows: Set<String> = []
    /// The names of each repeating instance's rows, by its own, in order.
    private(set) var rowNames: [String: [String]] = [:]
    // Where every grid and stack puts what it holds, by name, worked out when it's next needed
    // after something that could move them changes.
    private var layouts: [String: ContainerLayout]?
    // What draws together, and the instance or scrolling page everything is in.
    private var layers: Layers
    // What places others, and the scrolling pages, by how many instances they're in, since where one is can
    // depend on those around it.
    private struct Placing {
        var scrolls: [String] = []
        var stacks: [UIScript.Stack] = []
        var grids: [(control: UIScript.Control, grid: UIScript.Grid)] = []
    }
    private var placingByDepth: [Placing] = []
    // The scrolling page each control or visual on one is on, and everything on each page.
    private var scrollsAround: [String: String] = [:]
    private var scrollContents: [String: [String]] = [:]
    // Each page's size, worked out with the layouts. It gives up the scroll bar's width once it's
    // longer than its room.
    private struct Page {
        var width: Float
        var height: Float = 0
        var isTooLong = false
    }
    private var pages: [String: Page] = [:]
    // How far down each page the player is. A page that got shorter shows its end, and this is kept in
    // case it grows back.
    private var scrollOffsets: [String: Float] = [:]
    // The page whose scroll bar the pointer holds, if any, and that bar.
    private var heldPage: String?
    private var pageScrollBar = ScrollBar()
    // What the wheel is scrolling, until it rests, so a list at its end doesn't pass it on to the page, nor
    // a list that slides under the pointer take it from one.
    private var wheelHold: (name: String, time: Double)?
    // The form each control in one belongs to, by the control's name.
    private var formsByControl: [String: UIScript.Form] = [:]
    private(set) var textFields: [String: TextField] = [:]
    private var textAreas: [String: TextArea] = [:]
    // The appearance fonts styles name, by name, for those that loaded.
    private var namedFonts: [String: Font]
    // The document's images and the text of its strings, by name, for those the host could supply.
    private let textures: [String: Texture2D]
    private let strings: [String: String]
    // The pictures the host supplies, which draw in place of the document's images.
    private var pictures: [String: Texture2D] = [:]
    // Each popup's rows and pick, by name, and what it shows while nothing's picked.
    private(set) var popups: [String: PopupList] = [:]
    private var popupPlaceholders: [String: String] = [:]
    // The open list's width with its words whole, kept until its rows or the theme change.
    private var openPopupWidth: Float?
    // The open list's scroll bar, and where the pointer was last frame, so only one that moves takes
    // the highlight from the keys.
    private var popupScrollBar = ScrollBar()
    private var lastPopupPointer: Vector2?
    private var sizes: [String: Vector2] = [:]
    private var tooltips: [String: String] = [:]
    private(set) var values: [String: Float] = [:]
    private var boundsOverrides: [String: Rectangle] = [:]
    private var draggedSlider: (name: String, grab: Float)?

    /// The slider the arrow keys, Home, and End move, if any: the last one pressed, until a press
    /// lands elsewhere or ``clearFocus()`` is called. A host that uses those keys itself, such as to
    /// move a camera, leaves them alone while this is set.
    public private(set) var focusedSlider: String?

    /// The checkbox Space toggles, if any: the last one pressed, until a press lands elsewhere or
    /// ``clearFocus()`` is called. A host that uses Space itself, such as to pause, leaves it alone
    /// while this is set.
    public private(set) var focusedCheckbox: String?

    /// The popup the arrow keys and Space open, if any: the last one pressed, until a press lands
    /// elsewhere or ``clearFocus()`` is called. A host that uses those keys itself leaves them alone
    /// while this is set.
    public private(set) var focusedPopup: String?

    // The button Space and Enter press, if any. Only Tab gives one the keyboard: a click doesn't, or the
    // next Space, meant for the game, would press it again.
    private var focusedButton: String?

    // The selectable list the arrow keys, Home, and End move through, if any: the last one pressed or
    // reached with Tab.
    private var focusedList: String?

    // The scrolling page, list, or read-only text area the arrow keys, Home, and End scroll, if any. Only
    // Tab gives one the keyboard: a click leaves the keys to the game.
    private var focusedScroller: String?

    /// The row of tabs or sidebar rows whose pages the arrow keys, Home, and End switch, if any. Only Tab gives
    /// one the keyboard: a click on a tab leaves the keys to the game.
    private(set) var focusedRow: PageRow.Kind?

    /// Whether the view's tabs and sidebar are drawn, so Tab can stop at them. A ``WindowFrame`` sets it, since a
    /// view alone draws neither.
    var showsPageRows = false

    // The document's tabs, panes, and controls in order, each scrolling page ahead of its first control, which
    // is where Tab goes. Of a row's names, only the page that shows is a stop.
    private var tabOrder: [String] = []

    // The last control Tab reached, until a press or ``clearFocus()``, so Tab carries on from there
    // when that control was hidden, such as by the button it pressed.
    private var tabPlace: String?

    // Where Tab was when another window came in front, for ``takeBackFocus()``.
    private var asidePlace: String?

    /// Whether the player's last input to any view was a key rather than a press, which is when buttons show
    /// the keys that press them. It's about the player, so a window that just opened has it right.
    static var isKeyboardInUse = false

    /// Whether this frame's keys come here: not in a window behind another. A ``WindowManager`` sets it.
    var hasKeys = true

    /// The control with the keyboard, if any, whichever kind it is, or the scrolling page the arrow keys
    /// scroll.
    ///
    /// While the arrow keys switch tabs, it's the selected tab's toolbar item, and while they switch a
    /// sidebar's pages, the selected pane.
    ///
    /// A host that uses keys itself leaves them alone while this is set, as it was before the update.
    /// Only the front window's view gets keys, so with a ``WindowManager``, ask that one.
    public var focusedControl: String? {
        focusedTextControl ?? focusedSlider ?? focusedCheckbox ?? focusedPopup ?? focusedButton ?? focusedList ?? focusedScroller
            ?? focusedRow.flatMap(pagePlace)
    }
    // The control with a tooltip the pointer rests on.
    private var hovered: String?
    private var hoveredSeconds: Float = 0
    /// The control whose tooltip shows this frame, if any.
    private(set) var pendingTooltip: String?
    // What the host hid, and separately what the selected tab and pane leave out, so switching
    // tabs never shows what the host hid.
    private(set) var hiddenNames: Set<String> = []
    private var switchedOffNames: Set<String> = []

    /// The name of the selected pane, or `nil` when the document has no sidebar or no row is
    /// selected. The first pane starts selected. Select another with ``setSelected(_:named:)`` on
    /// its name.
    public private(set) var selectedPane: String?

    /// The name of the selected tab, or `nil` when the document has none. The first tab starts
    /// selected, and one always is. Select another with ``setSelected(_:named:)`` on its toolbar item.
    public private(set) var selectedTab: String?
    private(set) var disabledNames: Set<String> = []
    private(set) var selectedNames: Set<String> = []

    /// The names of image resources the host could not supply, in sorted order.
    ///
    /// Controls and visuals using these images draw a red outline instead. When
    /// they also leave out their size, they use a small fallback size.
    public let missingImages: [String]

    /// The names of appearance fonts the host could not supply, in sorted order.
    ///
    /// Text in a style naming one of these draws in the theme's font instead.
    public private(set) var missingFonts: [String]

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
        /// The player checked or unchecked a checkbox, which already shows it. A host that refuses
        /// the change puts it back with ``UIView/setSelected(_:named:)``.
        case toggled(control: String, isOn: Bool)
        /// A text field in no form submitted its text, or an item in a selectable list in none was
        /// double-clicked, with the item's text.
        case submitted(control: String, text: String)
        /// The player submitted a form, by Enter in one of its text fields, its `submit` button, or a
        /// double-click in one of its lists. `texts` holds the text of each of its text fields and
        /// text areas by name, empty ones included. A secure field's is the real text, so take care
        /// where it's written.
        case submittedForm(form: String, texts: [String: String])
        /// A slider moved to a new value, by dragging, a click on its track, or a key. With a
        /// `step`, the value is always on a step.
        case changed(control: String, value: Float)
        /// A slider was let go after a drag, or a key moved it, with the value it ended on: the one
        /// place a host that only wants the final value listens. A drag reports it even when the
        /// value ended where it started.
        case committed(control: String, value: Float)
        /// The player chose a different item in a selectable list, row in a sidebar of panes, or row in a
        /// popup's list. `item` is the pane's or popup row's name, or `nil` for a list's item.
        case selected(control: String, index: Int, item: String?)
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
        layers = Layers(of: script)
        (namedFonts, missingFonts) = Self.loadFonts(of: script, with: loadFont)

        var strings: [String: String] = [:]
        var missingStrings: [String] = []
        for (name, resource) in script.resources.strings {
            if let text = resolveString(resource) {
                strings[name] = text
            } else {
                missingStrings.append(name)
            }
        }
        self.strings = strings
        self.missingStrings = missingStrings.sorted()

        var textures: [String: Texture2D] = [:]
        var missingImages: [String] = []
        for (name, resource) in script.resources.images {
            if let texture = loadImage(resource) {
                textures[name] = texture
            } else {
                missingImages.append(name)
            }
        }
        self.textures = textures
        self.missingImages = missingImages.sorted()

        menus = script.menus.map { menu in
            var menu = menu
            menu.title = menu.titleString.flatMap { Self.resolved(.string($0), in: script, strings) } ?? menu.title
            menu.entries = menu.entries.map { entry in
                guard case var .item(item) = entry else {
                    return entry
                }
                item.title = item.titleString.flatMap { Self.resolved(.string($0), in: script, strings) } ?? item.title
                return .item(item)
            }
            return menu
        }
        if let titleField = script.titleField {
            labels[titleField.name] = ""
        }

        if let (width, art) = scrollBarLook() {
            popupScrollBar.width = width
            popupScrollBar.art = art
            pageScrollBar.width = width
            pageScrollBar.art = art
        }
        arrange()
        let names = Set(script.placedNames)
        addControls(named: names)
        selectedPane = script.sidebar?.panes.first?.name
        updateSwitchedOffNames()
        if let first = script.tabs.first {
            selectTab(first.name)
        }
        start(named: names.union(script.initialStates.keys))
    }

    private static func resolved(_ text: UIScript.Text?, in script: UIScript, _ strings: [String: String]) -> String? {
        switch text {
        case nil:
            nil
        case let .literal(value):
            value
        case let .string(name):
            strings[name] ?? script.resources.strings[name].map { "\($0.table)#\($0.index)" }
        }
    }

    // The appearance's scroll bar art, from the same textures as any image. A part whose image couldn't be
    // loaded is drawn from the theme, and the image is in ``missingImages``.
    private func scrollBarLook() -> (width: Float, art: ScrollBar.Art)? {
        guard let bar = script.scrollBar else {
            return nil
        }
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
        return (art.isPacked ? art.packedWidth : bar.width, art)
    }

    // Works out what holds what, and the sizes of everything, from the document.
    private func arrange() {
        containers = script.containers
        containedIn = containers.reduce(into: [:]) { result, entry in
            for (index, name) in entry.value.contents.enumerated() {
                result[name] = (entry.key, index)
            }
        }
        repeaters = Dictionary(script.repeaters.map { ($0.name, $0) }) { first, _ in first }
        holdersOfRows = Set(script.repeaters.map(\.container))
        repeatersOfRows = rowNames.reduce(into: [:]) { result, entry in
            for row in entry.value {
                result["\(entry.key)/\(row)"] = entry.key
            }
        }
        layers = Layers(of: script)
        placingByDepth = Self.placing(in: script, layers)
        scrollsAround = script.scrollsAround
        scrollContents = Dictionary(grouping: scrollsAround.keys) { scrollsAround[$0] ?? "" }
        let controlOrder = script.scrolls.reduce(into: script.controls.map(\.name)) { order, scroll in
            let first = order.firstIndex { scrollsAround[$0] == scroll.name }
            order.insert(scroll.name, at: first ?? order.count)
        }
        let tabItems = script.toolbarItems.filter { $0.tab != nil }.map(\.name)
        tabOrder = tabItems + (script.sidebar?.panes.map(\.name) ?? []) + controlOrder
        formsByControl = script.forms.reduce(into: [:]) { result, form in
            for name in form.controlNames(in: script) {
                result[name] = form
            }
        }

        sizes = [:]
        for visual in script.visuals {
            sizes[visual.name] = size(of: visual.frame, image: visual.image)
        }
        for box in script.boxes {
            sizes[box.name] = size(of: box.frame, image: nil)
        }
        for scroll in script.scrolls {
            sizes[scroll.name] = size(of: scroll.frame, image: nil)
        }
        for instance in script.instances {
            sizes[instance.name] = Vector2(
                x: instance.frame.width ?? instance.size.width, y: instance.frame.height ?? instance.size.height
            )
        }
        for control in script.controls {
            sizes[control.name] = size(of: control.frame, image: control.image)
        }
        layouts = nil
    }

    private func size(of frame: UIScript.Frame, image: String?) -> Vector2 {
        var imageWidth = Self.missingImageSize
        var imageHeight = Self.missingImageSize
        if let image, let texture = textures[image], let resource = script.resources.images[image] {
            imageWidth = Float(texture.width) / Float(resource.stateCount)
            imageHeight = Float(texture.height)
        }
        // Only something in a stack has neither, and the stack gives it a size.
        return Vector2(x: frame.width ?? (image == nil ? 0 : imageWidth), y: frame.height ?? (image == nil ? 0 : imageHeight))
    }

    // Makes what the document's controls with these names keep: their text, lists, fields, and values.
    private func addControls(named names: Set<String>) {
        let bar = scrollBarLook()
        for control in script.controls where names.contains(control.name) {
            let style = control.style.flatMap { resolvedStyles[$0] }
            let text = Self.resolved(control.text, in: script, strings)
            let placeholder = Self.resolved(control.placeholder, in: script, strings)
            let theme = Self.theme(theme, for: script.style(for: control), namedFonts: namedFonts)
            tooltips[control.name] = control.tooltip.flatMap { strings[$0] }
            switch control.type {
            case .text, .formattedText, .button, .checkbox:
                labels[control.name] = text
            case .list:
                let list = TextList(
                    items: text.map { [$0] } ?? [],
                    fontSize: style?.fontSize,
                    theme: theme,
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor,
                    isSelectable: control.isSelectable
                )
                if let bar {
                    list.useScrollBar(width: bar.width, art: bar.art)
                }
                lists[control.name] = list
            case .textField:
                let field = TextField(
                    text: text ?? "",
                    maximumLength: control.maximumLength ?? Self.defaultMaximumLength,
                    fontSize: style?.fontSize,
                    themeSize: \.body,
                    theme: theme,
                    placeholder: placeholder,
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor,
                    isReadOnly: control.isReadOnly,
                    isSecure: control.isSecure
                )
                field.alignment = control.alignment
                textFields[control.name] = field
            case .textArea:
                let area = TextArea(
                    text: text ?? "",
                    maximumLength: control.maximumLength ?? Self.defaultTextAreaMaximumLength,
                    fontSize: style?.fontSize,
                    themeSize: \.body,
                    theme: theme,
                    placeholder: placeholder,
                    textColor: style?.textColor,
                    backgroundColor: style?.backgroundColor,
                    borderColor: style?.borderColor,
                    isReadOnly: control.isReadOnly,
                    follows: control.follows
                )
                area.alignment = control.alignment
                if let bar {
                    area.useScrollBar(width: bar.width, art: bar.art)
                }
                textAreas[control.name] = area
            case .popup:
                popups[control.name] = PopupList()
                popupPlaceholders[control.name] = placeholder
            case .slider, .progressBar:
                values[control.name] = control.valueRange?.lowerBound ?? 0
            case .region, .grid:
                break
            }
        }
    }

    // Puts what has these names in the state the document starts it in.
    private func start(named names: Set<String>) {
        hiddenNames.formUnion(script.visuals.filter { $0.isInitiallyHidden && names.contains($0.name) }.map(\.name))
        hiddenNames.formUnion(script.controls.filter { $0.isInitiallyHidden && names.contains($0.name) }.map(\.name))
        for (name, state) in script.initialStates where names.contains(name) {
            if let isShown = state.isShown {
                changeHidden(!isShown, of: name)
            }
            if let isEnabled = state.isEnabled {
                changeDisabled(!isEnabled, of: name)
            }
            if let isSelected = state.isSelected {
                changeSelected(isSelected, of: name)
            }
            if let value = state.value {
                changeValue(value, of: name)
            }
        }
    }

    /// Shows these rows of the document's repeating instances in place of those it has.
    ///
    /// A row that stays keeps everything about it, wherever it moves to: its text, focus, selection, and how
    /// far it's scrolled.
    ///
    /// - Parameter names: The rows' names, by each repeating instance's.
    /// - Returns: Whether the document can hold them all. When it can't, nothing changes.
    func showRows(_ names: [String: [String]]) -> Bool {
        let names = names.filter { !$0.value.isEmpty }
        guard names != rowNames else {
            return true
        }
        guard let changed = try? script.source?.assembled(rows: names) else {
            return false
        }
        let before = Set(script.placedNames)
        let after = Set(changed.placedNames)
        let oldOrder = tabOrder
        // Asked now, since it's looked for among the document's controls.
        let reached = tabPlace == nil ? nil : focusedControl ?? tabPlace
        rowNames = names
        script = changed
        arrange()
        let removed = before.subtracting(after)
        if !removed.isEmpty {
            forget(removed, reached: reached, tabOrder: oldOrder)
        }
        let added = after.subtracting(before)
        addControls(named: added)
        start(named: added)
        // A row can be pushed out of its grid by others.
        unfocusUnshownFields()
        return true
    }

    // Lets go of everything kept about what's gone, so a later row with the same name starts afresh.
    private func forget(_ names: Set<String>, reached: String?, tabOrder order: [String]) {
        // Tab carries on from what was before it.
        func place(before name: String?) -> String? {
            guard let name, names.contains(name) else {
                return name
            }
            return order.firstIndex(of: name).flatMap { order[..<$0].last { !names.contains($0) } }
        }
        tabPlace = place(before: reached)
        asidePlace = place(before: asidePlace)

        func isGone(_ name: String?) -> Bool {
            name.map(names.contains) ?? false
        }
        if isGone(openPopup) { closePopup() }
        if isGone(focusedSlider) { focusedSlider = nil }
        if isGone(focusedCheckbox) { focusedCheckbox = nil }
        if isGone(focusedPopup) { focusedPopup = nil }
        if isGone(focusedButton) { focusedButton = nil }
        if isGone(focusedList) { focusedList = nil }
        if isGone(focusedScroller) { focusedScroller = nil }
        if isGone(draggedSlider?.name) { draggedSlider = nil }
        if isGone(heldPage) { heldPage = nil }
        if isGone(wheelHold?.name) { wheelHold = nil }
        if isGone(hovered) { hovered = nil }
        if isGone(pendingTooltip) { pendingTooltip = nil }

        for name in names {
            textFields[name]?.setFocused(false)
            textAreas[name]?.setFocused(false)
            textFields[name] = nil
            textAreas[name] = nil
            lists[name] = nil
            labels[name] = nil
            shownTexts[name] = nil
            tooltips[name] = nil
            popups[name] = nil
            popupPlaceholders[name] = nil
            values[name] = nil
            pictures[name] = nil
            givenStyles[name] = nil
            scrollOffsets[name] = nil
            boundsOverrides[name] = nil
        }
        hiddenNames.subtract(names)
        disabledNames.subtract(names)
        selectedNames.subtract(names)
    }

    private static func placing(in script: UIScript, _ layers: Layers) -> [Placing] {
        var result: [Placing] = []
        func change(_ name: String, _ change: (inout Placing) -> Void) {
            let depth = layers.depth(of: name)
            while result.count <= depth {
                result.append(Placing())
            }
            change(&result[depth])
        }
        for scroll in script.scrolls {
            change(scroll.name) { $0.scrolls.append(scroll.name) }
        }
        for stack in script.stacks {
            change(stack.name) { $0.stacks.append(stack) }
        }
        for control in script.controls {
            if let grid = control.grid {
                change(control.name) { $0.grids.append((control, grid)) }
            }
        }
        return result
    }

    /// Returns where a control, visual, box, stack, instance, or scrolling page's room is on the screen, including
    /// any size taken from an image.
    ///
    /// A host can use it to handle input in a region. Something on a scrolling page is where the page
    /// has it now, which may be outside the page's room.
    ///
    /// - Parameters:
    ///   - name: The control's, visual's, box's, stack's, instance's, or scrolling page's name.
    ///   - origin: The view's top-left corner.
    /// - Returns: Its screen bounds, or `nil` when nothing has this name or it's private to a scene.
    public func bounds(named name: String, at origin: Vector2) -> Rectangle? {
        isOutOfReach(name) ? nil : rectangle(of: name, at: origin)
    }

    // Whether something is private to a scene, where the game reaches nothing by name. What the scene has is its
    // own business, so it can change without the games that place it.
    func isOutOfReach(_ name: String) -> Bool {
        // A repeating instance has no place of its own, so it's as private as the grid or stack it's in.
        layers.outOfReach.contains(repeaters[name]?.container ?? name)
    }

    /// Where anything in the view is, inside an instance too.
    func rectangle(of name: String, at origin: Vector2) -> Rectangle? {
        guard let frame = script.frame(named: name) else {
            return nil
        }
        if boundsOverrides[name] == nil, let box = script.box(named: name), let around = box.around,
           let stack = rectangle(of: around, at: origin) {
            return Rectangle(
                x: stack.x - box.padding,
                y: stack.y - box.padding,
                width: stack.width + (box.padding * 2),
                height: stack.height + (box.padding * 2)
            )
        }
        return screenRectangle(for: frame, named: name, at: origin)
    }

    private func screenRectangle(
        for frame: UIScript.Frame,
        named name: String,
        at origin: Vector2
    ) -> Rectangle {
        let area = area(around: name, at: origin)
        // A stack in no other, or placed by the host, is as tall as its contents need.
        let isStack = containers[name] is UIScript.Stack
        if let override = boundsOverrides[name] {
            return Rectangle(
                x: area.corner.x + override.x,
                y: area.corner.y + override.y,
                width: override.width,
                height: isStack ? layout(of: name)?.size.height ?? 0 : override.height
            )
        }
        if let (containerName, placement) = placement(of: name), case let .at(place) = placement,
           let container = rectangle(of: containerName, at: origin) {
            return Rectangle(x: container.x + place.x, y: container.y + place.y, width: place.width, height: place.height)
        }
        if isStack {
            let (x, width) = Self.across(frame, available: area.size.x)
            let height = layout(of: name)?.size.height ?? 0
            let offsets = frame.edgeOffsets
            // It can't stretch between the top and bottom, so with both it keeps to the top.
            let (y, _) = Self.placement(
                position: frame.y,
                size: height,
                leading: offsets?.top,
                trailing: offsets?.top == nil ? offsets?.bottom : nil,
                center: frame.centerOffsetY,
                available: area.size.y
            )
            return Rectangle(x: area.corner.x + x, y: area.corner.y + y, width: width, height: height)
        }
        let size = sizes[name] ?? .zero
        let (x, width) = Self.placement(
            position: frame.x,
            size: size.x,
            leading: frame.edgeOffsets?.left,
            trailing: frame.edgeOffsets?.right,
            center: frame.centerOffsetX,
            available: area.size.x
        )
        let (y, height) = Self.placement(
            position: frame.y,
            size: size.y,
            leading: frame.edgeOffsets?.top,
            trailing: frame.edgeOffsets?.bottom,
            center: frame.centerOffsetY,
            available: area.size.y
        )
        return Rectangle(x: area.corner.x + x, y: area.corner.y + y, width: width, height: height)
    }

    // What a position and edge offsets are measured from: the scrolling page something is on, wherever that's
    // scrolled to, or the instance it's in, or else the window.
    private func area(around name: String, at origin: Vector2) -> (corner: Vector2, size: Vector2) {
        guard let layer = layers.around[name], let room = rectangle(of: layer, at: origin) else {
            return (origin, windowSize)
        }
        if let instance = script.instance(named: layer) {
            let minimum = instance.minSize
            return (
                Vector2(x: room.x, y: room.y),
                Vector2(x: max(room.width, minimum?.width ?? 0), y: max(room.height, minimum?.height ?? 0))
            )
        }
        let scroll = layer
        let offset = scrollOffset(of: scroll)
        return (
            Vector2(x: room.x, y: room.y - offset),
            Vector2(x: pages[scroll]?.width ?? room.width, y: room.height)
        )
    }

    // Where a stack in no other starts across its page or window, and how wide it is.
    private static func across(_ frame: UIScript.Frame, available: Float) -> (x: Float, width: Float) {
        let (x, width) = Self.placement(
            position: frame.x,
            size: frame.width ?? 0,
            leading: frame.edgeOffsets?.left,
            trailing: frame.edgeOffsets?.right,
            center: frame.centerOffsetX,
            available: available
        )
        return (x, width)
    }

    private static func placement(
        position: Float,
        size: Float,
        leading: Float?,
        trailing: Float?,
        center: Float?,
        available: Float
    ) -> (position: Float, size: Float) {
        if let center {
            // On a whole pixel, so words and thin lines stay sharp.
            return ((((available - size) / 2) + center).rounded(.down), size)
        }
        return switch (leading, trailing) {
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
        let minimum = script.window.minSize
        let newSize = Vector2(x: max(size.x, minimum?.width ?? size.x), y: max(size.y, minimum?.height ?? size.y))
        if newSize != windowSize {
            windowSize = newSize
            layouts = nil
            closeUnusablePopup()
        }
    }

    /// Returns how tall the window has to be to show everything in it that's shown now, for a
    /// document whose stacks or words the game fills.
    ///
    /// It's the lowest edge of what's shown, and `margin` under it. A scrolling page counts as its room,
    /// not its length. What's anchored to the window's
    /// bottom, or centered down it, doesn't count, since it moves with the window. Pass it to ``setWindowSize(_:)`` after
    /// changing the text or what's hidden, with a limit of the game's own, such as the screen's
    /// height.
    ///
    /// - Parameter margin: The room to leave at the bottom, in pixels.
    public func fittingHeight(margin: Float = 0) -> Float {
        let names = script.controls.map(\.name) + script.visuals.map(\.name) + script.boxes.map(\.name)
            + script.scrolls.map(\.name) + script.instances.map(\.name)
        let bottoms = names.filter { scrollsAround[$0] == nil && isShown($0) && !movesWithHeight($0) }
            .compactMap { rectangle(of: $0, at: .zero) }
            .map { $0.y + $0.height }
        return max(0, bottoms.max() ?? 0) + margin
    }

    // Whether the window's height decides where something is, by its bottom edge or its center, itself or
    // through a grid or stack around it.
    private func movesWithHeight(_ name: String) -> Bool {
        guard boundsOverrides[name] == nil else {
            return false
        }
        // What's in an instance is measured from it, so only the instance can move with the window.
        if let layer = layers.around[name], script.instance(named: layer) != nil {
            return movesWithHeight(layer)
        }
        if let frame = script.frame(named: name), frame.edgeOffsets?.bottom != nil || frame.centerOffsetY != nil {
            return true
        }
        if let around = script.box(named: name)?.around {
            return movesWithHeight(around)
        }
        return containedIn[name].map { movesWithHeight($0.container) } ?? false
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

    /// Places a control, visual, or box within the view, replacing its document position, size, and
    /// edge offsets.
    ///
    /// Some `.uis` controls leave these for game code to set, and ``UIScript/setting(named:)``
    /// may hold the values to use.
    ///
    /// Something in a stack leaves it, and what's after it moves up. A stack takes the position and
    /// width, and stays as tall as its contents need. A box around a stack stops following it.
    /// Something on a scrolling page stays on it.
    ///
    /// - Parameters:
    ///   - bounds: The new bounds, relative to the view's corner, or to the page's for something on a
    ///     scrolling page.
    ///   - name: The control's, visual's, box's, stack's, instance's, or scrolling page's name.
    public func setBounds(_ bounds: Rectangle, named name: String) {
        if !isOutOfReach(name), boundsOverrides[name] != bounds {
            boundsOverrides[name] = bounds
            layouts = nil
            closeUnusablePopup()
        }
    }

    /// Shows a picture the game supplies in a button or visual, in place of the image its document
    /// names, or with `nil`, goes back to the document's.
    ///
    /// Use it for a picture that comes from the game's data, such as a portrait. It's scaled to fit
    /// and centered, keeping its shape. A button draws it over its style's background and border, or
    /// alone when its document gives it an image, as that image is. Either way, a selected button has a
    /// border in the theme's accent, and a disabled one is faded.
    /// It takes the place of the button's text, which ``text(named:)`` and a snapshot still give, so
    /// a tool reading the screen knows whose picture it is.
    ///
    /// The view keeps the texture, but the host owns it: pass `nil` or another before unloading it.
    /// A texture that didn't load draws a red outline, as a missing image does. Other controls and
    /// unknown names are left alone.
    ///
    /// - Parameters:
    ///   - texture: The picture, or `nil` for what the document says.
    ///   - name: The button's or visual's name.
    public func setImage(_ texture: Texture2D?, named name: String) {
        if !isOutOfReach(name) {
            changePicture(texture, of: name)
        }
    }

    func changePicture(_ texture: Texture2D?, of name: String) {
        guard script.control(named: name)?.type == .button || script.visual(named: name) != nil else {
            return
        }
        pictures[name] = texture
    }

    /// The picture the host gave a button or visual, or `nil` for none.
    func picture(named name: String) -> Texture2D? {
        pictures[name]
    }

    /// Draws a button in its bounds in place of the view's own drawing, or `nil` to let the view
    /// draw every button. Return `true` when it drew the button, which then draws nothing of its
    /// own, not even its text, or `false` to let the view draw it.
    ///
    /// Use it for a button whose face comes from game data rather than the document, such as a
    /// swatch of a color the game picks. The state is the one the button's image would show: a
    /// selected button shows `.pressed`, and a disabled one `.disabled`. Presses, tooltips, and
    /// selection work as for any button. Set it before drawing; a ``WindowFrame`` showing the
    /// view uses it too. On a scrolling page, it's called and cut off as
    /// ``draw(at:drawRegion:)`` says for a region.
    public var drawButton: ((_ name: String, _ bounds: Rectangle, _ state: UIScript.ButtonState) -> Bool)?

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
        isOutOfReach(name) ? nil : lists[name]
    }

    /// Returns the text field with this name, or `nil` when no text field has it.
    public func textField(named name: String) -> TextField? {
        isOutOfReach(name) ? nil : textFields[name]
    }

    /// Returns the text area with this name, or `nil` when no text area has it.
    public func textArea(named name: String) -> TextArea? {
        isOutOfReach(name) ? nil : textAreas[name]
    }

    /// Returns the text of a text, formatted text, button, checkbox, text field, or text area control, or of
    /// the document's title field, or `nil` when it has none. A popup's is its picked row's title, or its
    /// placeholder while nothing's picked.
    ///
    /// Typing in a text area reports no event, so read its text here when the host needs it. While
    /// the title field is being edited, this is what has been typed so far.
    public func text(named name: String) -> String? {
        isOutOfReach(name) ? nil : shownText(of: name)
    }

    /// The text of anything in the view, inside an instance too.
    func shownText(of name: String) -> String? {
        if let popup = popups[name] {
            return popup.pickedIndex.map { popup.rows[$0].title } ?? popupPlaceholders[name]
        }
        return textFields[name]?.text ?? textAreas[name]?.text ?? labels[name]
    }

    /// Replaces the text of a text, formatted text, button, checkbox, text field, or text area control, or of
    /// the document's title field.
    ///
    /// This is cheap enough to call every frame, for example for a clock or a
    /// balance. Other controls and unknown names are left alone.
    ///
    /// - Parameters:
    ///   - text: The new text.
    ///   - name: The control's name.
    public func setText(_ text: String, named name: String) {
        if !isOutOfReach(name) {
            changeText(text, of: name)
        }
    }

    func changeText(_ text: String, of name: String) {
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
        case .text, .formattedText:
            if labels[name] != text {
                labels[name] = text
                // In a stack, its height may follow its words.
                layouts = nil
            }
        case .button, .checkbox:
            labels[name] = text
        default:
            break
        }
    }

    // MARK: Popups

    /// The popup whose list is open, or `nil` for none. One is open at a time.
    public private(set) var openPopup: String?

    /// The part of the screen an open list stays in, such as what a menu bar leaves, or `nil` for the
    /// whole screen.
    public var popupArea: Rectangle?

    /// Returns a popup's rows, or `nil` when no popup has this name.
    public func rows(named name: String) -> [PopupRow]? {
        isOutOfReach(name) ? nil : popups[name]?.rows
    }

    /// Fills a popup's list. This is cheap enough to call every frame, and reports no event.
    ///
    /// What's picked stays picked by its name, even while no row has it. An open list stays open, unless
    /// `rows` is empty: a popup with nothing to pick can't open. Other controls and unknown names are
    /// left alone.
    ///
    /// - Parameters:
    ///   - rows: The rows, top to bottom. When two have the same name, a pick shows the first.
    ///   - name: The popup's name.
    public func setRows(_ rows: [PopupRow], named name: String) {
        guard !isOutOfReach(name), let popup = popups[name], popup.rows != rows else {
            return
        }
        popups[name]?.rows = rows
        if openPopup == name {
            openPopupWidth = nil
            closeUnusablePopup()
        }
    }

    /// Returns the name of a popup's picked row, or `nil` when nothing's picked or no popup has this
    /// name.
    public func picked(named name: String) -> String? {
        isOutOfReach(name) ? nil : popups[name]?.pickedName
    }

    /// Picks a popup's row, which its button then shows, and reports no event.
    ///
    /// It can be set before the rows. While no row has the name, the button shows its placeholder.
    ///
    /// - Parameters:
    ///   - row: The row's name, or `nil` to pick nothing.
    ///   - name: The popup's name.
    public func setPicked(_ row: String?, named name: String) {
        if !isOutOfReach(name) {
            popups[name]?.pickedName = row
        }
    }

    /// Whether the last ``update(at:)``'s input was the view's alone: a popup's list had it, the frame it
    /// opened or closed included, or a key moved between controls, worked the one with the keyboard, or
    /// pressed a form's `default` or `cancel` button. A host checks it before acting on a key or click
    /// itself. Typing isn't covered: see ``focusedControl``.
    public private(set) var tookInput = false

    /// Clears ``tookInput``, for a frame whose input never reaches the view.
    func forgetInput() {
        tookInput = false
    }

    // The view whose list was opened last, so nothing under an open list lights up, whichever view or
    // window it's in. It's weak, so a view that goes away takes its list along.
    private static weak var popupHolder: UIView?

    /// Where the pointer is for drawing what it lights up: far away while any view's list is open, or
    /// while it's outside the scrolling page being drawn.
    static var drawingPointer: Vector2 {
        guard !isPointerElsewhere else {
            return nowhere
        }
        let pointer = InterfaceScale.current.pointer
        let isOutside = Clip.room.map { !CheckCollisionPointRec(pointer, $0) } ?? false
        return popupHolder?.openPopup != nil || isOutside ? nowhere : pointer
    }

    /// Whether what's being drawn is behind whatever has the pointer, so none of it lights up. A
    /// ``WindowManager`` sets it while it draws a shell under its windows.
    static var isPointerElsewhere = false

    // Off every screen, so it's over nothing.
    private static let nowhere = Vector2(x: -1_000_000, y: -1_000_000)

    /// Opens a popup's list, closing any other, in another view too. Does nothing when it's hidden,
    /// disabled, or has no rows, or no popup has this name.
    ///
    /// - Parameters:
    ///   - name: The popup's name.
    ///   - fromKeyboard: Whether a key opened it, which highlights the first row when none is picked.
    func open(popupNamed name: String, fromKeyboard: Bool = false) {
        guard openPopup != name, canOpen(name) else {
            return
        }
        Self.popupHolder?.closePopup()
        closePopup()
        popups[name]?.prepareToOpen(highlightsFirst: fromKeyboard)
        openPopup = name
        lastPopupPointer = nil
        // Lets go of anything the bar still held when the list last closed.
        _ = popupScrollBar.update(
            pointer: .zero, isPressed: false, isDown: false, time: 0,
            in: Rectangle(x: 0, y: 0, width: 0, height: 0), position: ScrollBar.Position(first: 0, last: 0, shown: 0)
        )
        Self.popupHolder = self
    }

    /// Applies a frame of input to the open list. A press on a row, or Enter or Space on the
    /// highlighted one, picks it; a press beside the list, Escape, and Tab close it.
    func updatePopup(_ input: PopupInput, at origin: Vector2) -> [Event] {
        guard let name = openPopup, let layout = openPopupLayout(at: origin), let button = rectangle(of: name, at: origin) else {
            closePopup()
            return []
        }
        let bar = popupScrollBar.update(
            pointer: input.pointer, isPressed: input.isPressed, isDown: input.isDown, time: input.time,
            in: layout.bounds, position: layout.position
        )
        if let first = bar.first {
            popups[name]?.scroll(toRow: first)
        }
        defer {
            lastPopupPointer = input.pointer
        }
        guard !bar.tookPointer else {
            return []
        }
        if input.isPressed {
            if let row = layout.row(at: input.pointer) {
                return pick(row, in: name)
            }
            if !CheckCollisionPointRec(input.pointer, layout.bounds) {
                if !CheckCollisionPointRec(input.pointer, button) {
                    focusedPopup = nil
                }
                closePopup()
            }
            return []
        }
        followPointer(input, over: layout, in: name)
        for key in input.keys {
            switch key {
            case .close:
                closePopup()
                return []
            case .pick:
                if let row = popups[name]?.highlighted {
                    return pick(row, in: name)
                }
            default:
                if let layout = openPopupLayout(at: origin) {
                    popups[name]?.move(key, in: layout)
                }
            }
        }
        return []
    }

    // The wheel scrolls what's under it, and the highlight follows a pointer that moved, so one at rest
    // doesn't fight the keys.
    private func followPointer(_ input: PopupInput, over layout: PopupList.Layout, in name: String) {
        if input.wheel != 0, CheckCollisionPointRec(input.pointer, layout.bounds) {
            popups[name]?.scroll(byWheel: input.wheel, in: layout)
        } else if let lastPopupPointer, lastPopupPointer.x != input.pointer.x || lastPopupPointer.y != input.pointer.y,
                  let row = layout.row(at: input.pointer) {
            popups[name]?.highlight(row, in: layout)
        }
    }

    // Picks a row and closes the list, or does nothing for a disabled one. Only a change is reported.
    private func pick(_ index: Int, in name: String) -> [Event] {
        guard let popup = popups[name], popup.rows.indices.contains(index), !popup.rows[index].isDisabled else {
            return []
        }
        let row = popup.rows[index].name
        closePopup()
        guard row != popup.pickedName else {
            return []
        }
        popups[name]?.pickedName = row
        return [.selected(control: name, index: index, item: row)]
    }

    /// Opens the popup with the keyboard, unless the host has given the keyboard to a text field or
    /// area since.
    func openFocusedPopup() {
        guard let focusedPopup, focusedTextControl == nil else {
            return
        }
        open(popupNamed: focusedPopup, fromKeyboard: true)
    }

    /// Closes the open list, if any, and picks nothing.
    public func closePopup() {
        if let openPopup {
            popups[openPopup]?.close()
        }
        openPopup = nil
        openPopupWidth = nil
    }

    private func canOpen(_ name: String) -> Bool {
        popups[name]?.rows.isEmpty == false && isShown(name) && !isOff(name)
    }

    // Closes the open list once its button can't be used.
    private func closeUnusablePopup() {
        if let openPopup, !canOpen(openPopup) {
            closePopup()
        }
    }

    /// Where the open list is for a view whose corner is at `origin`, or `nil` when none is open.
    func openPopupLayout(at origin: Vector2) -> PopupList.Layout? {
        guard let name = openPopup, let popup = popups[name], let button = rectangle(of: name, at: origin) else {
            return nil
        }
        let theme = self.theme(for: name)
        let metrics = PopupList.Metrics(
            titleSize: script.control(named: name).flatMap { resolvedStyle(for: $0) }?.fontSize ?? theme.textSizes.body,
            detailSize: theme.textSizes.tooltip,
            barWidth: popupScrollBar.width,
            width: { theme.textWidth(of: $0, size: $1) }
        )
        let width = openPopupWidth ?? popup.naturalWidth(metrics)
        openPopupWidth = width
        let screen = IsWindowReady()
            ? InterfaceScale.current.screenBounds : nil
        return popup.layout(by: button, in: popupArea ?? screen, naturalWidth: width, metrics: metrics)
    }

    /// The rows in view in a popup's list and where they are, or `nil` when it isn't open.
    func openRowBounds(named name: String, at origin: Vector2) -> [(index: Int, bounds: Rectangle)]? {
        guard openPopup == name, let layout = openPopupLayout(at: origin) else {
            return nil
        }
        return layout.visibleRows.compactMap { index in
            layout.rowBounds(index).map { (index, $0) }
        }
    }

    /// Returns the value of a slider or progress bar, or `nil` when no such control has this name.
    public func value(named name: String) -> Float? {
        isOutOfReach(name) ? nil : values[name]
    }

    /// Sets the value of a slider or progress bar, kept within its range and, for a slider with a
    /// `step`, on the nearest step. This is cheap enough to call every frame. It reports no
    /// event, and other controls are left alone.
    ///
    /// - Parameters:
    ///   - value: The new value.
    ///   - name: The slider's or progress bar's name.
    public func setValue(_ value: Float, named name: String) {
        if !isOutOfReach(name) {
            changeValue(value, of: name)
        }
    }

    func changeValue(_ value: Float, of name: String) {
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

    /// Removes keyboard focus from every control in the view, and closes an open list. Call this when a view stops being shown, so it does not hold focus while it is away.
    public func clearFocus() {
        focusedSlider = nil
        focusedCheckbox = nil
        focusedPopup = nil
        focusedButton = nil
        focusedList = nil
        focusedScroller = nil
        focusedRow = nil
        tabPlace = nil
        asidePlace = nil
        closePopup()
        for field in textFields.values {
            field.setFocused(false)
        }
        for area in textAreas.values {
            area.setFocused(false)
        }
    }

    /// Clears focus while another window is in front, keeping the place of a player who was using Tab.
    func setFocusAside() {
        let place = tabPlace == nil ? nil : focusedControl ?? tabPlace
        clearFocus()
        asidePlace = place
    }

    /// Puts focus back where ``setFocusAside()`` left it, or leaves Tab to carry on from there when that
    /// control can't take it now. A control the host gave the keyboard to since keeps it.
    func takeBackFocus() {
        guard let aside = asidePlace else {
            return
        }
        asidePlace = nil
        // The game may have switched pages meanwhile, and the keyboard goes to the one that shows.
        let place = rowKind(of: aside).flatMap(pagePlace) ?? aside
        guard focusedControl == nil else {
            return
        }
        if takesKeyboard(place) {
            focus(place)
        } else {
            tabPlace = place
        }
    }

    /// Returns whether `point` is over a visible control or visual in a view whose corner is at
    /// `origin`.
    ///
    /// Use this to keep a click on the interface from also reaching the game
    /// behind it. Boxes count, and so does the whole of a drawer or a modal shell, or of a panel or shell whose
    /// document gives it a style. What's on a scrolling page counts where the page shows it, and all of a page that has a scroll bar does. A
    /// background the host draws itself is not part of the view.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - origin: The view's top-left corner.
    public func containsPoint(_ point: Vector2, origin: Vector2) -> Bool {
        let isAllOne = script.drawer != nil || script.panelStyle != nil || script.shell?.style != nil || script.shell?.isModal == true
        if isAllOne, CheckCollisionPointRec(point, wholeBounds(at: origin)) {
            return true
        }
        let names = script.controls.map(\.name) + script.visuals.map(\.name) + script.boxes.map(\.name)
        return names.contains { name in
            guard isShown(name), let bounds = visibleBounds(named: name, at: origin) else {
                return false
            }
            return CheckCollisionPointRec(point, bounds)
        } || page(at: point, origin: origin).map(isTooLong) == true
    }

    /// Where something is on the screen, or the part of it its scrolling page has in view, which has no
    /// size when it's scrolled away.
    func visibleBounds(named name: String, at origin: Vector2) -> Rectangle? {
        guard let bounds = rectangle(of: name, at: origin) else {
            return nil
        }
        guard let scroll = scrollsAround[name], let room = self.rectangle(of: scroll, at: origin) else {
            return bounds
        }
        return Clip.shared(by: bounds, room)
    }

    // The scrolling page shown under a point, if any, the topmost first.
    private func page(at point: Vector2, origin: Vector2) -> String? {
        page(in: nil, at: point, origin: origin)
    }

    private func page(in layer: String?, at point: Vector2, origin: Vector2) -> String? {
        let layer = layers[layer]
        if let scroll = layer.scrolls.last(where: { isHit($0.name, at: point, origin: origin) }) {
            return scroll.name
        }
        for case let .instance(instance) in layer.items.reversed() where isShown(instance.name) {
            if let page = page(in: instance.name, at: point, origin: origin) {
                return page
            }
        }
        return nil
    }

    private func isHit(_ name: String, at point: Vector2, origin: Vector2) -> Bool {
        isShown(name) && rectangle(of: name, at: origin).map { CheckCollisionPointRec(point, $0) } == true
    }

    // The scrolling page whose bar is under a point, if any, and not under something drawn over it.
    private func pageBar(at point: Vector2, origin: Vector2) -> String? {
        guard case let .bar(page)? = topmost(in: nil, at: point, origin: origin) else {
            return nil
        }
        return page
    }

    /// Shows or hides a control, visual, or box. A hidden one takes no input and draws nothing.
    ///
    /// Hiding something in a stack closes up the room it had. Hiding a container, a grid, stack,
    /// instance, scrolling page, tab, pane, or form, hides everything it holds, though
    /// ``isHidden(named:)`` reports only what the host hid itself.
    ///
    /// - Parameters:
    ///   - isHidden: Whether to hide it.
    ///   - name: The name of a control, visual, box, stack, instance, scrolling page, tab, pane, or form.
    public func setHidden(_ isHidden: Bool, named name: String) {
        if !isOutOfReach(name) {
            changeHidden(isHidden, of: name)
        }
    }

    func changeHidden(_ isHidden: Bool, of name: String) {
        guard isHidden != hiddenNames.contains(name) else {
            return
        }
        // In a stack, what's after it moves.
        layouts = nil
        if isHidden {
            hiddenNames.insert(name)
            unfocusUnshownFields()
        } else {
            hiddenNames.remove(name)
        }
    }

    /// Returns whether the host hid a control or visual. One outside the selected tab or pane
    /// isn't shown either, but isn't hidden by the host.
    public func isHidden(named name: String) -> Bool {
        !isOutOfReach(name) && hiddenNames.contains(name)
    }

    /// Whether a control or visual draws and takes input: the host hasn't hidden it, and it's in
    /// the selected tab and pane, or in none.
    ///
    /// Something in a container also needs the container shown, and a place in it: a grid's
    /// control is hidden once its cell falls outside a grid that a resize or
    /// ``setBounds(_:named:)`` shrank. A box around a stack needs the stack shown, with something in
    /// it, so it never shows as an empty frame.
    func isShown(_ name: String) -> Bool {
        isShown(name, on: nil)
    }

    // Whether something shows, or whether it does on its scrolling `page`, even while the page itself
    // isn't shown.
    private func isShown(_ name: String, on page: String?) -> Bool {
        guard !isHiddenItself(name), !switchedOffNames.contains(name) else {
            return false
        }
        if boundsOverrides[name] == nil, let around = script.box(named: name)?.around {
            return isShown(around, on: page) && (rectangle(of: around, at: .zero)?.height ?? 0) > 0
        }
        guard let (containerName, placement) = placement(of: name) else {
            return true
        }
        return placement != .hidden && (containerName == page || isShown(containerName, on: page))
    }

    // Whether something was hidden, or all the rows it's one of were.
    private func isHiddenItself(_ name: String) -> Bool {
        hiddenNames.contains(name) || repeatersOfRows[name].map(hiddenNames.contains) ?? false
    }

    // Where something's container puts it, or `nil` for something in no container.
    private func placement(of name: String) -> (container: String, placement: ContentPlacement)? {
        guard let (containerName, index) = containedIn[name] else {
            return nil
        }
        return (containerName, layout(of: containerName)?.placements[index] ?? .own)
    }

    // How a grid or stack is laid out, or `nil` for a tab, pane, or form, whose contents keep their
    // own places.
    private func layout(of name: String) -> ContainerLayout? {
        guard isPlacing(name) else {
            return nil
        }
        layOutIfNeeded()
        return layouts?[name]
    }

    // Lays out every grid, stack, and scrolling page after something that could move them changed.
    private func layOutIfNeeded() {
        guard layouts == nil else {
            return
        }
        workOutLayouts(tooLong: [])
        // A page that's too long makes room for its bar, which can make its words wrap and it longer.
        let tooLong = Set(script.scrolls.map(\.name).filter { pageOverflow(of: $0) > 0 })
        if !tooLong.isEmpty {
            workOutLayouts(tooLong: tooLong)
        }
    }

    // Lays out every grid and stack that isn't inside a stack, and each of those lays out what's in it as it
    // asks for heights, so everything is laid out once. What's in an instance comes after everything that says
    // where the instance is. The pages in `tooLong` leave room for a bar.
    private func workOutLayouts(tooLong: Set<String>) {
        // Measuring asks where things are, which finds what's worked out so far rather than starting again.
        layouts = [:]
        pages = [:]
        for placing in placingByDepth {
            for scroll in placing.scrolls {
                let room = rectangle(of: scroll, at: .zero)?.width ?? 0
                let isTooLong = tooLong.contains(scroll)
                pages[scroll] = Page(width: max(0, room - (isTooLong ? popupScrollBar.width : 0)), isTooLong: isTooLong)
            }
            var result: [String: ContainerLayout] = [:]
            for stack in placing.stacks where !isInStack(stack.name) {
                let width = boundsOverrides[stack.name]?.width
                    ?? Self.across(stack.frame, available: area(around: stack.name, at: .zero).size.x).width
                lay(out: stack, named: stack.name, width: width, height: nil, into: &result)
            }
            for (control, grid) in placing.grids where !isInStack(control.name) {
                let size = screenRectangle(for: control.frame, named: control.name, at: .zero)
                lay(out: grid, named: control.name, width: size.width, height: size.height, into: &result)
            }
            layouts?.merge(result) { $1 }
        }
        measurePages()
    }

    // How long each page is: to its lowest content that shows, and as far again as its highest is from
    // the top. Hidden content still counts for the top, so hiding the first row doesn't add to the end.
    private func measurePages() {
        for scroll in script.scrolls {
            let corner = scroll.contents.first.map { area(around: $0, at: .zero).corner.y } ?? 0
            let contents = scrollContents[scroll.name] ?? []
            let top = contents.compactMap { name -> Float? in
                guard layers.around[name] == scroll.name else {
                    return nil
                }
                let isPlaced = placement(of: name).map { $0.placement == .own } ?? true
                return isPlaced ? rectangle(of: name, at: .zero).map { $0.y - corner } : nil
            }.min() ?? 0
            let bottom = contents.filter { !(containers[$0] is UIScript.Stack) && isShown($0, on: scroll.name) }
                .compactMap { rectangle(of: $0, at: .zero).map { $0.y + $0.height - corner } }
                .max()
            pages[scroll.name]?.height = bottom.map { max(0, $0 + max(0, top)) } ?? 0
        }
    }

    // How much of a page doesn't fit in its room, in whole pixels.
    private func pageOverflow(of scroll: String) -> Float {
        guard let page = pages[scroll], let room = rectangle(of: scroll, at: .zero) else {
            return 0
        }
        return max(0, (page.height - room.height).rounded(.up))
    }

    /// How far down a scrolling page is, in pixels, or `nil` when no page has this name.
    ///
    /// It's never past the page's end, so it's 0 for a page that fits its room.
    ///
    /// - Parameter name: The scrolling page's name.
    public func scrollOffset(named name: String) -> Float? {
        isOutOfReach(name) || script.scroll(named: name) == nil ? nil : scrollOffset(of: name)
    }

    /// Scrolls a page to `offset` pixels down it, or as near as it goes.
    ///
    /// Use it to put a page back where the player left it, or to scroll one from input of the game's own.
    /// ``scrollIntoView(_:)`` is simpler for showing one thing. Other names, and an offset that isn't a
    /// number, are left alone.
    ///
    /// - Parameters:
    ///   - offset: How far down the page to go, where 0 is its top.
    ///   - name: The scrolling page's name.
    public func setScrollOffset(_ offset: Float, named name: String) {
        if !isOutOfReach(name) {
            scroll(name, to: offset)
        }
    }

    /// How far down a scrolling page is, in pixels, never past its end.
    func scrollOffset(of scroll: String) -> Float {
        layOutIfNeeded()
        return min(scrollOffsets[scroll] ?? 0, pageOverflow(of: scroll)).rounded()
    }

    /// Whether a page is longer than its room, so it has a scroll bar and can scroll.
    func isTooLong(_ scroll: String) -> Bool {
        layOutIfNeeded()
        return pages[scroll]?.isTooLong == true
    }

    /// Scrolls a page to `offset` pixels down it, or as near as it goes.
    func scroll(_ name: String, to offset: Float) {
        guard script.scroll(named: name) != nil, offset.isFinite else {
            return
        }
        layOutIfNeeded()
        // Kept whole, so a trackpad's part-pixel steps add up.
        scrollOffsets[name] = min(max(0, offset), pageOverflow(of: name))
        closeUnusablePopup()
    }

    private func scroll(_ page: String, by distance: Float) {
        layOutIfNeeded()
        scroll(page, to: min(scrollOffsets[page] ?? 0, pageOverflow(of: page)) + distance)
    }

    // How far a page goes for an arrow, or a third of a wheel notch: a line of text.
    private var pageLine: Int {
        theme.textSizes.body + Self.textLineGap
    }

    private static let wheelLines: Float = 3
    // How long the wheel rests before it can go to something else.
    private static let wheelRest = 0.3

    /// What a wheel movement at `time`, in seconds, scrolls on the page under the pointer: the list or text
    /// area there when it has more to show that way, and the page otherwise. Until the wheel rests, it stays
    /// with what it was scrolling, while the pointer's still on that. It's `nil` off every page.
    func wheelTarget(at point: Vector2, origin: Vector2, movement: Float, time: Double) -> String? {
        guard movement != 0, let page = page(at: point, origin: origin) else {
            return nil
        }
        let control = topmostControl(at: point, origin: origin) { lists[$0.name] != nil || textAreas[$0.name] != nil }?.name
        let target: String
        if let wheelHold, time - wheelHold.time < Self.wheelRest, wheelHold.name == page || wheelHold.name == control {
            target = wheelHold.name
        } else if let control, canScroll(control, byWheelMovement: movement) {
            target = control
        } else {
            target = page
        }
        wheelHold = (target, time)
        return target
    }

    // Whether a page, list, or text area can scroll the way a wheel movement goes, or at all without one.
    private func canScroll(_ name: String, byWheelMovement movement: Float? = nil) -> Bool {
        guard script.scroll(named: name) == nil else {
            return isTooLong(name)
        }
        guard let bounds = rectangle(of: name, at: .zero) else {
            return false
        }
        return lists[name]?.canScroll(byWheelMovement: movement, in: bounds)
            ?? textAreas[name]?.canScroll(byWheelMovement: movement, in: bounds) ?? false
    }

    /// Scrolls a page by a wheel movement. Positive values go toward its top.
    func scroll(page: String, byWheelMovement movement: Float) {
        guard movement.isFinite else {
            return
        }
        scroll(page, by: -movement * Self.wheelLines * Float(pageLine))
    }

    /// Applies one frame of the pointer to the page scroll bar it's on or holds, and reports whether the
    /// pointer is the bar's.
    func updatePageBar(pointer: Vector2, isPressed: Bool, isDown: Bool, time: Double, origin: Vector2) -> Bool {
        if isPressed {
            heldPage = pageBar(at: pointer, origin: origin)
        }
        guard isDown, let name = heldPage, isShown(name), let bar = pageBar(of: name, at: origin) else {
            heldPage = nil
            return false
        }
        let result = pageScrollBar.update(
            pointer: pointer, isPressed: isPressed, isDown: isDown, time: time, in: bar.outline, position: bar.position
        )
        if let first = result.first {
            scroll(name, to: Float(first))
        }
        return true
    }

    /// A key that scrolls.
    enum ScrollKey {
        case up, down, pageUp, pageDown, toStart, toEnd
    }

    /// Scrolls a page, list, or text area by a key.
    func pressScrollKey(_ key: ScrollKey, on name: String) {
        if script.scroll(named: name) != nil {
            let line = Float(pageLine)
            let screenful = max(line, (rectangle(of: name, at: .zero)?.height ?? 0) - line)
            switch key {
            case .up: scroll(name, by: -line)
            case .down: scroll(name, by: line)
            case .pageUp: scroll(name, by: -screenful)
            case .pageDown: scroll(name, by: screenful)
            case .toStart: scroll(name, to: 0)
            case .toEnd: scroll(name, to: .greatestFiniteMagnitude)
            }
            return
        }
        let screenful = lists[name]?.linesPerPage ?? textAreas[name]?.linesPerPage ?? 1
        // Positive lines go toward the start.
        let lines = switch key {
        case .up: 1
        case .down: -1
        case .pageUp: screenful
        case .pageDown: -screenful
        case .toStart, .toEnd: 0
        }
        if lines != 0 {
            lists[name]?.scroll(byLines: lines)
            textAreas[name]?.scroll(byLines: lines)
        } else {
            lists[name]?.scroll(toFraction: key == .toStart ? 0 : 1)
            textAreas[name]?.scroll(toFraction: key == .toStart ? 0 : 1)
        }
    }

    // This frame's keys for what the keyboard scrolls. Arrows repeat while held; Home and End don't.
    private func pressedScrollKeys() -> [ScrollKey] {
        let repeating: [(KeyboardKey, ScrollKey)] = [(.up, .up), (.down, .down)]
        let single: [(KeyboardKey, ScrollKey)] = [(.home, .toStart), (.end, .toEnd)]
        return repeating.filter { IsKeyPressed($0.0) || IsKeyPressedRepeat($0.0) }.map(\.1)
            + single.filter { IsKeyPressed($0.0) }.map(\.1)
    }

    /// What Page Up and Page Down scroll: what the control with the keyboard shows more of, or its page.
    /// When neither has more to show, it's the list or page under the pointer.
    func pageKeyTarget(at point: Vector2, origin: Vector2) -> String? {
        let focused = focusedControl
        let list = topmostControl(at: point, origin: origin) { lists[$0.name] != nil }?.name
        return [focused, focused.flatMap { scrollsAround[$0] }, list, page(at: point, origin: origin)]
            .compactMap { $0 }.first { canScroll($0) }
    }

    /// Brings the control with the keyboard into view on its page, for a key that works it after the page
    /// was scrolled away from it. One that already fills the page's room stays put.
    func showFocusedControl() {
        guard let name = focusedControl, let scroll = scrollsAround[name], let bounds = rectangle(of: name, at: .zero),
              let room = self.rectangle(of: scroll, at: .zero) else {
            return
        }
        if bounds.y > room.y || bounds.y + bounds.height < room.y + room.height {
            bringIntoView(name)
        }
    }

    /// Scrolls a page back to its top, such as when its window opens again.
    ///
    /// A page otherwise keeps its place, through changes to what's on it and while its tab, pane, or
    /// window is away. Other names are left alone.
    ///
    /// - Parameter name: The scrolling page's name.
    public func scrollToTop(named name: String) {
        setScrollOffset(0, named: name)
    }

    /// Scrolls the page something is on by as little as brings all of it into view, or its top when it's
    /// taller than the page's room. Something on no page is left alone.
    ///
    /// - Parameter name: The name of a control, visual, box, stack, or instance.
    public func scrollIntoView(_ name: String) {
        if !isOutOfReach(name) {
            bringIntoView(name)
        }
    }

    private func bringIntoView(_ name: String) {
        guard let scroll = scrollsAround[name], let room = rectangle(of: scroll, at: .zero),
              let bounds = rectangle(of: name, at: .zero) else {
            return
        }
        let top = bounds.y - room.y - Self.scrollMargin
        let bottom = bounds.y + bounds.height + Self.scrollMargin - (room.y + room.height)
        guard top < 0 || bottom > 0 else {
            return
        }
        self.scroll(scroll, to: scrollOffset(of: scroll) + (top < 0 ? top : min(top, bottom)))
    }

    // The room left past something scrolled into view, so it isn't against the edge.
    private static let scrollMargin: Float = 8

    private func isPlacing(_ name: String) -> Bool {
        containers[name] is UIScript.Stack || containers[name] is UIScript.Grid
    }

    // Whether a stack places something. The host may have placed it since.
    private func isInStack(_ name: String) -> Bool {
        guard boundsOverrides[name] == nil, let container = containedIn[name]?.container else {
            return false
        }
        return containers[container] is UIScript.Stack
    }

    @discardableResult
    private func lay(
        out container: any Container,
        named name: String,
        width: Float,
        height: Float?,
        into result: inout [String: ContainerLayout]
    ) -> Float {
        // What's inside is laid out as its height is asked for, and kept here until this is done.
        var inner: [String: ContainerLayout] = [:]
        let items = container.contents.map { content in
            ContainerItem(width: ownWidth(of: content), isShown: takesRoom(content, in: container)) {
                self.height(of: content, width: $0, into: &inner)
            }
        }
        let layout = container.layout(items, width: width, height: height)
        result.merge(inner) { $1 }
        // The host placed these itself, so they're shown, where it said.
        let placements = zip(container.contents, layout.placements).map { content, placement in
            container is UIScript.Stack && boundsOverrides[content] != nil ? .own : placement
        }
        result[name] = ContainerLayout(size: layout.size, placements: placements)
        return layout.size.height
    }

    // The width the document gives something in a stack, or that its image does.
    private func ownWidth(of name: String) -> Float? {
        if let stack = script.stack(named: name) {
            return stack.frame.width
        }
        if let instance = script.instance(named: name) {
            return instance.frame.width
        }
        let control = script.control(named: name)
        let visual = script.visual(named: name)
        let hasImage = control?.image != nil && control?.type == .button || visual?.image != nil
        return control?.frame.width ?? visual?.frame.width ?? (hasImage ? sizes[name]?.x : nil)
    }

    // Whether something needs room in its container. A grid or stack with everything in it hidden
    // doesn't, nor does one still waiting for rows, but one that holds nothing does: an empty stack is a spacer.
    private func takesRoom(_ name: String, in container: any Container) -> Bool {
        guard !isHiddenItself(name) else {
            return false
        }
        guard container is UIScript.Stack else {
            return true
        }
        guard boundsOverrides[name] == nil else {
            return false
        }
        guard isPlacing(name), let inner = containers[name],
              !inner.contents.isEmpty || holdersOfRows.contains(name) else {
            return true
        }
        return inner.contents.contains { takesRoom($0, in: inner) }
    }

    // How tall something in a stack is at `width`, laying it out if it holds others.
    private func height(of name: String, width: Float, into result: inout [String: ContainerLayout]) -> Float {
        if let stack = script.stack(named: name) {
            return lay(out: stack, named: name, width: width, height: nil, into: &result)
        }
        guard let control = script.control(named: name) else {
            return sizes[name]?.y ?? 0
        }
        if let grid = control.grid {
            return lay(out: grid, named: name, width: width, height: control.frame.height, into: &result)
        }
        guard control.frame.height == nil, control.type == .text || control.type == .formattedText else {
            return sizes[name]?.y ?? 0
        }
        return textHeight(of: control, width: width)
    }

    // How tall a text is with every line it draws at `width`.
    private func textHeight(of control: UIScript.Control, width: Float) -> Float {
        let theme = self.theme(for: control.name)
        let fontSize = resolvedStyle(for: control)?.fontSize ?? theme.textSizes.body
        let inset = control.type == .formattedText ? Self.textInset : 0
        let room = Int(clamping: width) - (inset * 2)
        let lines = shownLines(of: control, label: labels[control.name] ?? "", in: room, fontSize: fontSize) {
            theme.textWidth(of: $0, size: fontSize)
        }
        return Float((lines.count * (fontSize + Self.textLineGap)) - Self.textLineGap + (inset * 2))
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
        unfocusUnshownFields()
    }

    // Takes the keyboard from controls that stopped showing, including those in a container that did, and closes a popup that did.
    private func unfocusUnshownFields() {
        closeUnusablePopup()
        if let name = focusedPopup, !isShown(name) {
            focusedPopup = nil
        }
        if let name = focusedCheckbox, !isShown(name) {
            focusedCheckbox = nil
        }
        if let name = focusedSlider, !isShown(name) {
            focusedSlider = nil
        }
        if let name = focusedButton, !isShown(name) {
            focusedButton = nil
        }
        if let name = focusedList, !isShown(name) {
            focusedList = nil
        }
        if let name = focusedScroller, !isShown(name) {
            focusedScroller = nil
        }
        for name in textFields.keys where !isShown(name) {
            textFields[name]?.setFocused(false)
        }
        for name in textAreas.keys where !isShown(name) {
            textAreas[name]?.setFocused(false)
        }
    }

    /// Enables or disables a button, checkbox, popup, slider, toolbar item, or title field. A disabled button
    /// or checkbox shows its disabled look and absorbs presses without reporting them. A disabled slider cannot be
    /// dragged. A disabled popup doesn't open. A disabled toolbar item dims and ignores clicks, and a disabled title field can't be
    /// edited. Disabling an instance disables all of that in it.
    ///
    /// - Parameters:
    ///   - isDisabled: Whether to disable it.
    ///   - name: The control's name.
    public func setDisabled(_ isDisabled: Bool, named name: String) {
        if !isOutOfReach(name) {
            changeDisabled(isDisabled, of: name)
        }
    }

    func changeDisabled(_ isDisabled: Bool, of name: String) {
        if isDisabled {
            disabledNames.insert(name)
            closeUnusablePopup()
        } else {
            disabledNames.remove(name)
        }
    }

    /// Returns whether the host disabled a button, checkbox, popup, slider, instance, toolbar item, or title
    /// field.
    public func isDisabled(named name: String) -> Bool {
        !isOutOfReach(name) && disabledNames.contains(name)
    }

    /// Whether something is disabled, itself or by an instance around it.
    func isOff(_ name: String) -> Bool {
        var next: String? = name
        while let current = next {
            if disabledNames.contains(current) || repeatersOfRows[current].map(disabledNames.contains) ?? false {
                return true
            }
            next = layers.around[current]
        }
        return false
    }

    /// Selects or deselects a button, checkbox, or toolbar item, for a toggle or a choice. A selected
    /// button shows its pressed image and selected text color, a selected toolbar item shows held
    /// down, and both still report presses. A selected checkbox is checked, and setting it reports no
    /// event.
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
    ///   - name: The button's, checkbox's, toolbar item's, or pane's name.
    public func setSelected(_ isSelected: Bool, named name: String) {
        guard !isOutOfReach(name) else {
            return
        }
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
        changeSelected(isSelected, of: name)
    }

    func changeSelected(_ isSelected: Bool, of name: String) {
        if isSelected {
            selectedNames.insert(name)
        } else {
            selectedNames.remove(name)
        }
    }

    /// Returns whether a button, toolbar item, or pane is selected, or a checkbox is checked.
    public func isSelected(named name: String) -> Bool {
        !isOutOfReach(name) && selectedNames.contains(name) || (selectedPane != nil && selectedPane == name)
    }

    /// Handles this frame's input for a view whose corner is at `origin`.
    ///
    /// A press on a list's or text area's scroll bar is that control's alone: it presses no
    /// button, selects nothing, and leaves focus where it was.
    ///
    /// While a popup's list is open, it takes all of the input, wherever the pointer is. A host with
    /// other views updates only this one while ``openPopup`` is set, or uses a ``WindowManager``.
    ///
    /// Enter and Escape press the `default` and `cancel` buttons of the document's forms, so with
    /// several views and no ``WindowManager``, update only the one that has the player's attention.
    ///
    /// Once a control has the keyboard, Tab and Shift+Tab move it through the document's controls in
    /// order, and Space and Enter press a button that has it. After a Tab, an Escape that no `cancel`
    /// button takes gives the keyboard back to the host. In a modal shell, Tab works from the start.
    ///
    /// In a ``WindowFrame``, Tab stops first at the row of tabs, where Left and Right switch them, and at the
    /// sidebar, where Up and Down do. Home and End go to the first and last.
    public func update(at origin: Vector2) -> [Event] {
        update(at: origin, keys: ownKeys)
    }

    /// The keys a view takes with no ``WindowManager`` to say.
    var ownKeys: KeyUse {
        script.shell?.isModal == true ? .modal : .normal
    }

    /// Which keys a view may take, besides those for the control with the keyboard.
    enum KeyUse {
        /// None this frame: they're someone else's, such as a title being edited.
        case none
        /// Tab once a control has the keyboard, and the forms' keys.
        case normal
        /// Tab always, since the game waits for the window.
        case modal
    }

    /// Updates as ``update(at:)`` does, with only the keys that are the view's this frame.
    ///
    /// Without `hasPointer`, the pointer and wheel are over something in front of the view. Leave the view
    /// out of a frame with a press that isn't its own.
    func update(at origin: Vector2, keys: KeyUse, hasPointer: Bool = true) -> [Event] {
        tookInput = openPopup != nil
        if tookInput {
            hovered = nil
            pendingTooltip = nil
            return updatePopup(.current(), at: origin)
        }
        var usedKey = false
        var hasTyped = false
        defer {
            tookInput = usedKey || openPopup != nil
            Self.isKeyboardInUse = usedKey || hasTyped || (Self.isKeyboardInUse && !IsMouseButtonPressed(MouseButton.left))
        }
        var events: [Event] = []
        let pointer = hasPointer ? InterfaceScale.current.pointer : Self.nowhere
        let isPressed = hasPointer && IsMouseButtonPressed(MouseButton.left)
        let isOnPageBar = updatePageBar(
            pointer: pointer, isPressed: isPressed, isDown: IsMouseButtonDown(MouseButton.left), time: GetTime(), origin: origin
        )
        let pressedBar = isPressed ? (isOnPageBar ? heldPage : scrollBarControl(at: pointer, origin: origin)) : nil
        let typingIn = focusedTextControl
        let typedText = typingIn.flatMap(shownText)
        // Set when a key works the control with the keyboard, which comes back into view.
        var workedFocus = false
        if isPressed, pressedBar == nil {
            focusedCheckbox = nil
            focusedPopup = nil
            focusedButton = nil
            focusedList = nil
            focusedScroller = nil
            focusedRow = nil
            tabPlace = nil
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
        for key in focusedSlider == nil || typingIn != nil ? [] : pressedSliderKeys() {
            events += pressSliderKey(key)
            usedKey = true
            workedFocus = true
        }
        for key in focusedList == nil || typingIn != nil ? [] : pressedListKeys() {
            events += [pressListKey(key, origin: origin)].compactMap { $0 }
            usedKey = true
            workedFocus = true
        }
        if let focusedScroller, focusedControl == focusedScroller {
            for key in pressedScrollKeys() {
                pressScrollKey(key, on: focusedScroller)
                usedKey = true
                workedFocus = true
            }
        }
        if keys != .none, let focusedRow, typingIn == nil {
            for step in Self.pressedPageKeys(on: focusedRow) {
                events += [pressPageKey(step)].compactMap { $0 }
                usedKey = true
            }
        }
        if keys != .none, let key = Self.pressedPageKey(), let target = pageKeyTarget(at: pointer, origin: origin) {
            pressScrollKey(key, on: target)
            usedKey = true
        }
        if focusedCheckbox != nil, IsKeyPressed(.space), let event = toggleFocusedCheckbox() {
            events.append(event)
            usedKey = true
            workedFocus = true
        }
        if keys != .none, IsKeyPressed(.space), let focusedButton, focusedControl == focusedButton {
            events += [pressFocusedButton()].compactMap { $0 }
            usedKey = true
            workedFocus = true
        }
        if focusedPopup != nil, openPopup == nil, IsKeyPressed(.down) || IsKeyPressed(.up) || IsKeyPressed(.space) {
            showFocusedControl()
            openFocusedPopup()
        }
        // On a page, the wheel goes to one thing. Off one, a list or text area under it takes it.
        let wheel = hasPointer ? GetMouseWheelMove() : 0
        let pageUnderPointer = page(at: pointer, origin: origin)
        let wheelTarget = wheelTarget(at: pointer, origin: origin, movement: wheel, time: GetTime())
        if let wheelTarget, wheelTarget == pageUnderPointer {
            scroll(page: wheelTarget, byWheelMovement: wheel)
        }
        // The rest were handled above, and finding where each is isn't free in a long list.
        for control in script.controls where [.list, .textField, .textArea].contains(control.type) && isShown(control.name) {
            let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
            // A press was handled above, so it reaches only the topmost control. A press on a
            // scroll bar goes only to its own control, so no other one takes or drops focus.
            if let pressedBar, pressedBar != control.name {
                continue
            }
            let isOnPageInReach = scrollsAround[control.name] == nil || scrollsAround[control.name] == pageUnderPointer
            let isInReach = hasPointer && isOnPageInReach
            let ownWheel = pageUnderPointer == nil || wheelTarget == control.name ? wheel : 0
            if !isPressed || pressedBar != nil {
                _ = lists[control.name]?.update(in: bounds, wheel: ownWheel, isInReach: isInReach)
            }
            if let field = textFields[control.name], field.takeInput(in: bounds, isInReach: isInReach),
               let event = submitField(control.name) {
                events.append(event)
            }
            _ = textAreas[control.name]?.update(in: bounds, wheel: ownWheel, isInReach: isInReach)
        }
        if let typingIn, focusedControl == typingIn, shownText(of: typingIn) != typedText {
            hasTyped = true
            workedFocus = true
        }
        if workedFocus {
            showFocusedControl()
        }
        if keys != .none, openPopup == nil {
            for (key, isDown) in [
                (FormKey.enter, IsKeyPressed(.enter) || IsKeyPressed(.kpEnter)), (.escape, IsKeyPressed(.escape)),
            ] where isDown {
                let (wasUsed, event) = pressFormKey(key, typingIn: typingIn)
                usedKey = usedKey || wasUsed || (key == .escape && keys == .normal && leaveByKeyboard())
                events += [event].compactMap { $0 }
            }
        }
        if let typingIn {
            keepFocus(in: typingIn, after: events)
        }
        if openPopup == nil, takesTab(keys), Self.isTabPressed() {
            let isBackward = IsKeyDown(.leftShift) || IsKeyDown(.rightShift)
            usedKey = moveFocus(isBackward ? .backward : .forward) || usedKey
        }
        updateTooltip(
            pointer: pointer,
            origin: origin,
            elapsed: IsMouseButtonDown(MouseButton.left) ? -.infinity : GetFrameTime()
        )
        return events
    }

    private static func pressedPageKey() -> ScrollKey? {
        if IsKeyPressed(.pageUp) || IsKeyPressedRepeat(.pageUp) {
            return .pageUp
        }
        return IsKeyPressed(.pageDown) || IsKeyPressedRepeat(.pageDown) ? .pageDown : nil
    }

    // Tab with Alt, Control, or Command is the system's, or the game's.
    private static func isTabPressed() -> Bool {
        let others: [KeyboardKey] = [.leftAlt, .rightAlt, .leftControl, .rightControl, .leftSuper, .rightSuper]
        return (IsKeyPressed(.tab) || IsKeyPressedRepeat(.tab)) && !others.contains { IsKeyDown($0) }
    }

    /// Whether Tab is the view's: always in a modal window, and in others only while a control has the
    /// keyboard or Tab has been used, so it's the game's until then.
    func takesTab(_ keys: KeyUse) -> Bool {
        switch keys {
        case .none: false
        case .normal: focusedControl != nil || tabPlace != nil
        case .modal: true
        }
    }

    /// Which way Tab goes.
    enum FocusDirection {
        case forward, backward
    }

    /// Gives the keyboard to the next control that takes it, in document order and around the ends, and
    /// reports whether there is one. Without a control to go on from, it starts at the first or last. A
    /// scrolling page scrolls to show it.
    func moveFocus(_ direction: FocusDirection) -> Bool {
        let order = tabOrder
        let place = (focusedControl ?? tabPlace).flatMap { order.firstIndex(of: $0) }
        let next = switch direction {
        case .forward:
            order[(place.map { $0 + 1 } ?? 0)...].first(where: takesKeyboard) ?? order.first(where: takesKeyboard)
        case .backward:
            order[..<(place ?? order.count)].last(where: takesKeyboard) ?? order.last(where: takesKeyboard)
        }
        guard let next else {
            return false
        }
        focus(next)
        bringIntoView(next)
        return true
    }

    /// Gives a control the keyboard as Tab would, with the ring around it, so Tab goes on from there.
    ///
    /// The name of a tab's toolbar item or a pane works too, for the one that shows, in a ``WindowFrame``. With
    /// an instance's name, or a row's, such as `saves/tuesday`, the first control in it that takes the keyboard
    /// has it.
    ///
    /// Use it when a view without a ``WindowManager`` is first shown and has no field to type in, such as a
    /// game's menu: Tab is the game's until something in the view has the keyboard.
    ///
    /// - Returns: `false`, with nothing changed, for a control that's hidden, disabled, or never takes the
    ///   keyboard, a tab or pane that doesn't show, or a name the document doesn't have.
    @discardableResult
    public func focus(named name: String) -> Bool {
        // What's inside an instance is its scene's business, so the instance's own name is enough.
        let stop = takesKeyboard(name) ? name : tabOrder.first { $0.hasPrefix(name + "/") && takesKeyboard($0) }
        guard !isOutOfReach(name), let stop else {
            return false
        }
        focus(stop)
        bringIntoView(stop)
        return true
    }

    private func focus(_ name: String) {
        clearFocus()
        tabPlace = name
        if let row = rowKind(of: name) {
            focusedRow = row
            return
        }
        guard let control = script.control(named: name), !isReadOnlyScroller(control) else {
            focusedScroller = name
            return
        }
        switch control.type {
        case .button: focusedButton = control.name
        case .checkbox: focusedCheckbox = control.name
        case .popup: focusedPopup = control.name
        case .slider: focusedSlider = control.name
        case .list: focusedList = control.name
        case .textField: textFields[control.name]?.setFocused(true)
        case .textArea: textAreas[control.name]?.setFocused(true)
        case .text, .formattedText, .progressBar, .region, .grid: break
        }
    }

    // Whether a control is only read, so the keyboard can do no more than scroll it.
    private func isReadOnlyScroller(_ control: UIScript.Control) -> Bool {
        lists[control.name]?.isSelectable == false || textAreas[control.name]?.isReadOnly == true
    }

    // Whether Tab stops at a control, at a scrolling page: one that's too long, with nothing on it to
    // stop at, or at the page that shows on a row of tabs or panes, when there's another to go to.
    private func takesKeyboard(_ name: String) -> Bool {
        if let kind = rowKind(of: name) {
            return showsPageRows && name == pagePlace(on: kind) && pageRow(kind).hasOthers
        }
        guard isShown(name), !isOff(name) else {
            return false
        }
        guard let control = script.control(named: name) else {
            return isTooLong(name) && !script.controls.contains { scrollsAround[$0.name] == name && takesKeyboard($0.name) }
        }
        if isReadOnlyScroller(control) {
            return canScroll(name)
        }
        return switch control.type {
        case .button, .checkbox, .slider: true
        case .popup: canOpen(control.name)
        case .list: lists[control.name]?.items.isEmpty == false
        case .textField: textFields[control.name]?.isReadOnly == false
        case .textArea: true
        case .text, .formattedText, .progressBar, .region, .grid: false
        }
    }

    /// Gives the keyboard back to the game when Tab brought it here, and reports whether it did. A
    /// control that was clicked keeps it, and the Escape is the game's.
    func leaveByKeyboard() -> Bool {
        guard tabPlace != nil else {
            return false
        }
        clearFocus()
        return true
    }

    // What a press can land on.
    private enum Hit {
        case control(UIScript.Control)
        // The bar of this scrolling page, which is over everything on it.
        case bar(String)
    }

    // The control drawn last under a point, of those `isWanted` picks.
    private func topmostControl(
        at point: Vector2,
        origin: Vector2,
        where isWanted: (UIScript.Control) -> Bool = { _ in true }
    ) -> UIScript.Control? {
        guard case let .control(control)? = topmost(in: nil, at: point, origin: origin, where: isWanted) else {
            return nil
        }
        return control
    }

    // What's drawn last under a point in a layer. A scrolling page is over the rest of its layer, and what it
    // cuts off isn't there.
    private func topmost(
        in layer: String?,
        at point: Vector2,
        origin: Vector2,
        where isWanted: (UIScript.Control) -> Bool = { _ in true }
    ) -> Hit? {
        let layer = layers[layer]
        if let page = layer.scrolls.last(where: { isHit($0.name, at: point, origin: origin) })?.name {
            if let bar = pageBar(of: page, at: origin)?.geometry.bar, CheckCollisionPointRec(point, bar) {
                return .bar(page)
            }
            if let hit = topmost(in: page, at: point, origin: origin, where: isWanted) {
                return hit
            }
        }
        for item in layer.items.reversed() {
            switch item {
            case let .control(control):
                if isWanted(control), isHit(control.name, at: point, origin: origin) {
                    return .control(control)
                }
            case let .instance(instance):
                if isShown(instance.name), let hit = topmost(in: instance.name, at: point, origin: origin, where: isWanted) {
                    return hit
                }
            }
        }
        return nil
    }

    // This frame's keys for the list with the keyboard. Arrows repeat while held; Home and End don't.
    private func pressedListKeys() -> [TextList.Key] {
        var keys: [TextList.Key] = []
        if IsKeyPressed(.up) || IsKeyPressedRepeat(.up) {
            keys.append(.up)
        }
        if IsKeyPressed(.down) || IsKeyPressedRepeat(.down) {
            keys.append(.down)
        }
        if IsKeyPressed(.home) {
            keys.append(.toStart)
        }
        if IsKeyPressed(.end) {
            keys.append(.toEnd)
        }
        return keys
    }

    /// Moves the choice in the list with the keyboard, reporting `.selected` when it changes.
    func pressListKey(_ key: TextList.Key, origin: Vector2) -> Event? {
        guard let name = focusedList, isShown(name), !isOff(name),
              let bounds = rectangle(of: name, at: origin),
              case let .selected(index)? = lists[name]?.select(by: key, in: bounds) else {
            return nil
        }
        return .selected(control: name, index: index, item: nil)
    }

    // The list Enter submits, as a double-click does: the one with the keyboard, once it has a choice.
    private var submittingList: String? {
        guard let focusedList, focusedControl == focusedList, lists[focusedList]?.selectedIndex != nil else {
            return nil
        }
        return focusedList
    }

    // Submits the form a list is in, or the item by itself when it's in none.
    private func submit(_ index: Int, of name: String) -> Event? {
        if let form = formsByControl[name] {
            return submitForm(form)
        }
        guard let items = lists[name]?.items, items.indices.contains(index) else {
            return nil
        }
        return .submitted(control: name, text: items[index])
    }

    /// Applies a click at `time`, in seconds, to the item under `point` when a selectable list is
    /// the topmost control there, and gives that list the keyboard. A changed choice reports `.selected`, and a double-click reports
    /// `.submitted` with the item's text, or submits the form the list is in.
    func selectItem(at point: Vector2, origin: Vector2, time: Double) -> Event? {
        guard let control = topmostControl(at: point, origin: origin) else {
            return nil
        }
        let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
        guard let list = lists[control.name] else {
            return nil
        }
        if list.isSelectable, takesKeyboard(control.name) {
            focusedList = control.name
        }
        switch list.select(at: point, in: bounds, time: time) {
        case let .selected(index)?:
            return .selected(control: control.name, index: index, item: nil)
        case let .submitted(index)?:
            return submit(index, of: control.name)
        case nil:
            return nil
        }
    }

    /// The name of the list or text area whose scroll bar is under `point`, when it's the
    /// topmost control there.
    func scrollBarControl(at point: Vector2, origin: Vector2) -> String? {
        guard let control = topmostControl(at: point, origin: origin) else {
            return nil
        }
        let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
        let isOnBar = lists[control.name]?.scrollBarContains(point, in: bounds)
            ?? textAreas[control.name]?.scrollBarContains(point, in: bounds)
            ?? false
        return isOnBar ? control.name : nil
    }

    // The theme a control draws and measures with: the view's, in the appearance font its style
    // names, or in its monospace font when the style asks for one.
    func theme(for name: String) -> InterfaceTheme {
        Self.theme(theme, for: script.control(named: name).flatMap(resolvedStyle), namedFonts: namedFonts)
    }

    private static func theme(
        _ theme: InterfaceTheme,
        for style: UIScript.Style?,
        namedFonts: [String: Font]
    ) -> InterfaceTheme {
        if let font = style?.fontName.flatMap({ namedFonts[$0] }) {
            return theme.drawing(in: font)
        }
        return switch style?.font {
        case .monospace?: theme.monospaced
        case .title?: theme.titled
        case .interface?, nil: theme
        }
    }

    /// Tracks how long the pointer has rested on the topmost control under it that has a tooltip.
    /// A negative `elapsed` starts the wait again, which is how a held button dismisses a tooltip.
    func updateTooltip(pointer: Vector2, origin: Vector2, elapsed: Float) {
        let now = topmostControl(at: pointer, origin: origin)
            .flatMap { tooltips[$0.name]?.isEmpty == false ? $0.name : nil }
        if now != hovered {
            hovered = now
            hoveredSeconds = 0
        }
        hoveredSeconds = max(0, hoveredSeconds + elapsed)
        pendingTooltip = hoveredSeconds >= Self.tooltipDelay ? now : nil
    }

    /// Starts dragging the topmost visible, enabled slider under `point`. Pressing the track
    /// away from the thumb moves the thumb's center to the pointer.
    func beginSliderDrag(at point: Vector2, origin: Vector2) -> Bool {
        guard let control = topmostControl(at: point, origin: origin, where: { $0.type == .slider }),
              !isOff(control.name) else {
            return false
        }
        let track = screenRectangle(for: control.frame, named: control.name, at: origin)
        let thumb = sliderThumb(of: control, in: track)
        let isVertical = Self.isVertical(track)
        let grab = CheckCollisionPointRec(point, thumb)
            ? (isVertical ? point.y - thumb.y : point.x - thumb.x)
            : (isVertical ? thumb.height : thumb.width) / 2
        draggedSlider = (control.name, grab)
        focusedSlider = control.name
        return true
    }

    /// Moves the dragged slider toward `point`, reporting a change to a slider's value.
    func dragSlider(to point: Vector2, origin: Vector2) -> Event? {
        guard let dragged = draggedSlider, let control = script.control(named: dragged.name),
              isShown(dragged.name), !isOff(dragged.name) else {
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
        guard let name = focusedSlider, isShown(name), !isOff(name),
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
    private func pressedSliderKeys() -> [SliderKey] {
        func pressed(_ key: KeyboardKey) -> Bool {
            IsKeyPressed(key) || IsKeyPressedRepeat(key)
        }
        var keys: [SliderKey] = []
        if pressed(.right) || pressed(.up) {
            keys.append(.increase)
        }
        if pressed(.left) || pressed(.down) {
            keys.append(.decrease)
        }
        if IsKeyPressed(.home) {
            keys.append(.toStart)
        }
        if IsKeyPressed(.end) {
            keys.append(.toEnd)
        }
        return keys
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

    /// Applies a press to the topmost visible button, checkbox, or popup under a point. A press anywhere
    /// in a checkbox, its label included, toggles it and gives it the keyboard. A press on a popup opens
    /// its list, gives it the keyboard, and reports nothing. A press on a form's `submit`
    /// button submits the form.
    ///
    /// - Parameters:
    ///   - point: Where the press landed, in screen coordinates.
    ///   - origin: The view's top-left corner.
    /// - Returns: ``Event/pressed(control:)`` for an enabled button,
    ///   ``Event/submittedForm(form:texts:)`` for one that submits its form,
    ///   ``Event/toggled(control:isOn:)`` for an enabled checkbox, or `nil`.
    public func pressButton(at point: Vector2, origin: Vector2) -> Event? {
        let isPressable: (UIScript.Control) -> Bool = { [.button, .checkbox, .popup].contains($0.type) }
        guard let control = topmostControl(at: point, origin: origin, where: isPressable),
              !isOff(control.name) else {
            return nil
        }
        if control.type == .popup {
            focusedPopup = control.name
            open(popupNamed: control.name)
            return nil
        }
        guard control.type == .checkbox else {
            return press(control.name)
        }
        focusedCheckbox = control.name
        return toggleCheckbox(control.name)
    }

    // Presses a button that isn't disabled, which submits its form if it's the form's `submit`.
    private func press(_ button: String) -> Event? {
        if let form = formsByControl[button], form.submit == button {
            return submitForm(form)
        }
        return .pressed(control: button)
    }

    /// Presses the button with the keyboard, as Space does, unless it's disabled.
    func pressFocusedButton() -> Event? {
        guard let focusedButton, !isOff(focusedButton) else {
            return nil
        }
        return press(focusedButton)
    }

    /// A key that presses a form's button.
    enum FormKey {
        case enter, escape
    }

    /// The button a key presses now, or `nil` for none: for Enter, the button with the keyboard. Then the
    /// one named by the form of the control with the keyboard, or else the only one shown. With more than one shown and none of them in use, the key
    /// does nothing rather than guess.
    func button(for key: FormKey) -> String? {
        func button(of form: UIScript.Form) -> String? {
            let name = key == .enter ? form.defaultButton : form.cancelButton
            return name.flatMap { isShown($0) ? $0 : nil }
        }
        let focused = focusedControl
        if key == .enter, let focusedButton, focused == focusedButton {
            return focusedButton
        }
        if key == .enter, submittingList != nil {
            return nil
        }
        if let form = focused.flatMap({ formsByControl[$0] }), let own = button(of: form) {
            return own
        }
        let shown = script.forms.compactMap(button)
        return shown.count == 1 ? shown[0] : nil
    }

    /// Presses the button for a key, or submits the chosen item of a list Enter belongs to. Enter is left to a text field or area that has the keyboard.
    ///
    /// - Parameters:
    ///   - key: The key.
    ///   - typingIn: The field or area that had the keyboard when the frame began.
    /// - Returns: Whether the key was used, which a disabled button does without an event, and the event.
    func pressFormKey(_ key: FormKey, typingIn: String? = nil) -> (wasUsed: Bool, event: Event?) {
        if key == .enter, typingIn != nil {
            return (false, nil)
        }
        if key == .enter, let name = submittingList, let index = lists[name]?.selectedIndex {
            return (true, isOff(name) ? nil : submit(index, of: name))
        }
        guard let button = button(for: key) else {
            return (false, nil)
        }
        return (true, isOff(button) ? nil : press(button))
    }

    /// Submits a text field's form, or the field by itself when it's in none, as Enter does.
    func submitField(_ name: String) -> Event? {
        if let form = formsByControl[name] {
            return submitForm(form)
        }
        guard case let .submitted(text)? = textFields[name]?.submit() else {
            return nil
        }
        return .submitted(control: name, text: text)
    }

    /// Reports a form with the text of its fields and areas, and then empties them when the form
    /// `clears`. A disabled `submit` button holds the form back, however the player tries.
    private func submitForm(_ form: UIScript.Form) -> Event? {
        if let submit = form.submit, isOff(submit) {
            return nil
        }
        let names = form.controlNames(in: script)
        var texts: [String: String] = [:]
        for name in names {
            texts[name] = textFields[name]?.text ?? textAreas[name]?.text
        }
        if form.clears {
            for name in names {
                if let field = textFields[name], !field.isReadOnly {
                    field.text = ""
                }
                if let area = textAreas[name], !area.isReadOnly {
                    area.text = ""
                }
            }
        }
        return .submittedForm(form: form.name, texts: texts)
    }

    // The text field or area with the keyboard, if any.
    private var focusedTextControl: String? {
        textFields.first { $0.value.isFocused }?.key ?? textAreas.first { $0.value.isFocused }?.key
    }

    /// Gives the keyboard back to the field or area that had it, when the press that took it submitted
    /// its form and the form `clears`, so the player can go on to the next message or entry.
    func keepFocus(in name: String, after events: [Event]) {
        guard let form = formsByControl[name], form.clears else {
            return
        }
        let isSubmitted = events.contains { event in
            if case .submittedForm(form.name, texts: _) = event { true } else { false }
        }
        if isSubmitted {
            textFields[name]?.setFocused(true)
            textAreas[name]?.setFocused(true)
        }
    }

    /// Toggles the checkbox with the keyboard, as Space does, unless it's hidden or disabled, or the
    /// host has given the keyboard to a text field or area since.
    func toggleFocusedCheckbox() -> Event? {
        guard let name = focusedCheckbox, isShown(name), !isOff(name),
              !textFields.values.contains(where: \.isFocused), !textAreas.values.contains(where: \.isFocused) else {
            return nil
        }
        return toggleCheckbox(name)
    }

    private func toggleCheckbox(_ name: String) -> Event {
        let isOn = selectedNames.insert(name).inserted
        if !isOn {
            selectedNames.remove(name)
        }
        return .toggled(control: name, isOn: isOn)
    }

    /// Draws a panel's or a shell's background when its document styles one, then the visible boxes, then the
    /// visuals, then the controls, each in document order, later ones on top. An instance draws all of its
    /// scene in its place among the controls. Each scrolling page follows
    /// in the same way, cut off at its room, with its bar when it's too long.
    ///
    /// - Parameters:
    ///   - origin: The view's top-left corner.
    ///   - drawRegion: Draws into each visible region, given its name and screen bounds, in its place
    ///     in that order. On a scrolling page, a region wholly out of view is skipped. One partly in
    ///     view is cut off for you, unless the closure calls raylib's `BeginScissorMode`, which
    ///     replaces that and can draw past the page.
    public func draw(
        at origin: Vector2,
        drawRegion: (_ name: String, _ bounds: Rectangle) -> Void = { _, _ in }
    ) {
        drawPanel(at: origin)
        drawShell(at: origin)
        // A button with the keyboard has the ring, and Enter presses it in place of the default.
        let isButtonFocused = focusedButton != nil && focusedButton == focusedControl
        let marks = Marks(default: isButtonFocused ? nil : button(for: .enter), keys: shownKeys(), ringed: ringedControl)
        drawLayer(nil, at: origin, marks: marks, drawRegion: drawRegion)
    }

    // What shows besides the controls' own look: on buttons, the one Enter presses and the keys that press them,
    // and what has the ring around it. They're the same for a whole frame, so they're found once.
    private struct Marks {
        let `default`: String?
        let keys: [String: String]
        let ringed: String?
    }

    private func drawPage(
        _ page: String,
        at origin: Vector2,
        marks: Marks,
        drawRegion: (_ name: String, _ bounds: Rectangle) -> Void
    ) {
        guard isShown(page), let room = rectangle(of: page, at: origin) else {
            return
        }
        Clip.begin(room)
        drawLayer(page, at: origin, marks: marks, drawRegion: drawRegion)
        Clip.end()
        if let (geometry, position, _) = pageBar(of: page, at: origin) {
            let bar = page == heldPage ? pageScrollBar : popupScrollBar
            bar.draw(geometry, position: position, theme: theme)
        }
        // Just inside its room, which may reach the window's edges.
        if marks.ringed == page {
            theme.outlineRectangle(room, theme.accent, thickness: Self.focusRingThickness)
        }
    }

    // Draws what's in an instance, on a scrolling page, or in the document for `nil`, then the pages in it.
    private func drawLayer(
        _ name: String?,
        at origin: Vector2,
        marks: Marks,
        drawRegion: (_ name: String, _ bounds: Rectangle) -> Void
    ) {
        let layer = layers[name]
        for box in layer.boxes where isShown(box.name) {
            guard let bounds = rectangle(of: box.name, at: origin), !Self.isCutOff(bounds) else {
                continue
            }
            let style = styleName(of: box.name).flatMap { resolvedStyles[$0] }
            theme.fillRectangle(bounds, style?.backgroundColor ?? theme.page)
            theme.outlineRectangle(bounds, style?.borderColor ?? theme.border)
        }
        for visual in layer.visuals where isShown(visual.name) {
            let bounds = screenRectangle(for: visual.frame, named: visual.name, at: origin)
            guard !Self.isCutOff(bounds) else {
                continue
            }
            if let picture = pictures[visual.name] {
                drawPicture(picture, in: bounds)
            } else if let image = visual.image {
                drawImage(named: image, state: .normal, in: bounds)
            }
        }
        for item in layer.items {
            switch item {
            case let .control(control) where isShown(control.name):
                draw(control, at: origin, marks: marks, drawRegion: drawRegion)
            case let .instance(instance) where isShown(instance.name):
                drawLayer(instance.name, at: origin, marks: marks, drawRegion: drawRegion)
            case .control, .instance:
                break
            }
        }
        // Outside the control and over its neighbors, so it shows whatever the control looks like. One in an
        // instance has neighbors outside it too.
        if let ringed = marks.ringed, script.scroll(named: ringed) == nil, scrollsAround[ringed] == name,
           let bounds = rectangle(of: ringed, at: origin) {
            theme.outlineRectangle(Self.focusRing(around: bounds), theme.accent, thickness: Self.focusRingThickness)
        }
        for scroll in layer.scrolls {
            drawPage(scroll.name, at: origin, marks: marks, drawRegion: drawRegion)
        }
    }

    private func draw(
        _ control: UIScript.Control,
        at origin: Vector2,
        marks: Marks,
        drawRegion: (_ name: String, _ bounds: Rectangle) -> Void
    ) {
        let bounds = screenRectangle(for: control.frame, named: control.name, at: origin)
        // Text can run past its frame, so clipping alone cuts it off.
        guard control.type == .text || control.type == .formattedText || !Self.isCutOff(bounds) else {
            return
        }
        switch control.type {
        case .text:
            drawText(of: control, in: bounds, inset: 0)
        case .formattedText:
            // On a window that fades, a flat fill would show as a patch.
            if let fill = resolvedStyle(for: control)?.backgroundColor ?? (theme.panelBottom == nil ? theme.panel : nil) {
                theme.fillRectangle(bounds, fill)
            }
            drawText(of: control, in: bounds, inset: Self.textInset)
        case .button:
            drawButton(control, in: bounds, isDefault: control.name == marks.default, key: marks.keys[control.name])
        case .checkbox:
            drawCheckbox(control, in: bounds)
        case .popup:
            drawPopupButton(control, in: bounds)
        case .textField:
            textFields[control.name]?.draw(in: bounds)
        case .textArea:
            textAreas[control.name]?.draw(in: bounds)
        case .list:
            lists[control.name]?.draw(in: bounds)
            if focusedControl == control.name {
                theme.outlineRectangle(bounds, theme.accent)
            }
        case .slider:
            drawSlider(control, in: bounds)
        case .progressBar:
            drawProgressBar(control, in: bounds)
        case .region:
            drawRegion(control.name, bounds)
            InterfaceScale.restore()
            Clip.restore()
        case .grid:
            // A grid draws nothing of its own: its controls draw in their cells.
            break
        }
    }

    // Whether none of something is in the room drawing is kept to.
    private static func isCutOff(_ bounds: Rectangle) -> Bool {
        Clip.room.map { !CheckCollisionRecs($0, bounds) } ?? false
    }

    /// Where a scrolling page's bar goes and what it shows, in pixels, or `nil` when the page fits. The bar
    /// fills the width the page gave up for it, and `outline` is what it's placed inside.
    func pageBar(
        of scroll: String,
        at origin: Vector2
    ) -> (geometry: ScrollBar.Geometry, position: ScrollBar.Position, outline: Rectangle)? {
        guard isTooLong(scroll), let room = rectangle(of: scroll, at: origin) else {
            return nil
        }
        let position = ScrollBar.Position(
            first: Int(clamping: scrollOffset(of: scroll)),
            last: Int(clamping: pageOverflow(of: scroll)),
            shown: Int(clamping: room.height),
            line: pageLine
        )
        // A bar goes inside a control's outline, and a page has none.
        let outline = Rectangle(x: room.x, y: room.y - 1, width: room.width + 1, height: room.height + 2)
        return popupScrollBar.geometry(in: outline, position: position).map { ($0, position, outline) }
    }

    static let focusRingThickness: Float = 2

    /// The control with a ring around it: the one Tab gave the keyboard. One that was clicked has only
    /// its own highlight, since the player knows where they clicked.
    var ringedControl: String? {
        focusedControl.flatMap { focusedRow != nil || $0 == tabPlace ? $0 : nil }
    }

    /// Where the ring around a control goes: a pixel away from it on every side.
    static func focusRing(around bounds: Rectangle) -> Rectangle {
        let margin = focusRingThickness + 1
        return Rectangle(
            x: bounds.x - margin,
            y: bounds.y - margin,
            width: bounds.width + (margin * 2),
            height: bounds.height + (margin * 2)
        )
    }

    /// The style a document gives its drawer, with its colors worked out for the theme.
    var drawerStyle: UIScript.Style? {
        script.drawer?.style.flatMap { resolvedStyles[$0] }
    }

    private func wholeBounds(at origin: Vector2) -> Rectangle {
        Rectangle(x: origin.x, y: origin.y, width: windowSize.x, height: windowSize.y)
    }

    /// Where a panel's line goes: along the side that faces the game, since the others are against
    /// the screen.
    static func panelLine(of bounds: Rectangle, edge: UIScript.PanelEdge) -> Rectangle {
        let y = edge == .bottom ? bounds.y : bounds.y + bounds.height - 1
        return Rectangle(x: bounds.x, y: y, width: bounds.width, height: 1)
    }

    // The background of a panel whose document gives it a style, with square corners to meet the
    // screen's.
    private func drawPanel(at origin: Vector2) {
        guard let edge = script.panelEdge, let name = script.panelStyle else {
            return
        }
        let bounds = wholeBounds(at: origin)
        let style = resolvedStyles[name]
        Shape.fill(bounds, style?.backgroundColor ?? theme.panel)
        Shape.strip(Self.panelLine(of: bounds, edge: edge), style?.borderColor ?? theme.border, keepsFarSide: edge != .bottom)
    }

    // The fill of a shell whose document gives it a style. It reaches the screen's edges, so it has no line.
    private func drawShell(at origin: Vector2) {
        guard let name = script.shell?.style else {
            return
        }
        Shape.fill(wholeBounds(at: origin), resolvedStyles[name]?.backgroundColor ?? theme.panel)
    }

    /// Draws the tooltip of the control the pointer has rested on, if any.
    ///
    /// Call this after drawing every view, so nothing covers the tooltip. It shows after a
    /// ``update(at:)`` in the same frame, so a view the host stops updating shows none.
    public func drawTooltip(at origin: Vector2) {
        defer {
            pendingTooltip = nil
        }
        guard let name = pendingTooltip, let control = script.control(named: name), let text = tooltips[name] else {
            return
        }
        let anchor = visibleBounds(named: name, at: origin) ?? screenRectangle(for: control.frame, named: name, at: origin)
        let bounds = Self.tooltipBounds(
            textWidth: Float(theme.textWidth(of: text, size: theme.textSizes.tooltip)),
            textHeight: Float(theme.textSizes.tooltip),
            below: anchor,
            screen: InterfaceScale.current.screenSize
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
            Shape.outline(bounds, theme.error)
            return
        }
        Shape.picture(
            texture,
            resource.sourceRectangle(for: state, textureWidth: Float(texture.width), textureHeight: Float(texture.height)),
            in: bounds
        )
    }

    /// Where a picture of `size` goes in `bounds`: as large as fits with its shape kept, and
    /// centered. It's empty when either has no size.
    static func pictureBounds(size: Vector2, in bounds: Rectangle) -> Rectangle {
        guard size.x > 0, size.y > 0, bounds.width > 0, bounds.height > 0 else {
            return Rectangle(x: bounds.x, y: bounds.y, width: 0, height: 0)
        }
        let scale = min(bounds.width / size.x, bounds.height / size.y)
        let (width, height) = (size.x * scale, size.y * scale)
        return Rectangle(
            x: bounds.x + ((bounds.width - width) / 2),
            y: bounds.y + ((bounds.height - height) / 2),
            width: width,
            height: height
        )
    }

    private func drawPicture(_ picture: Texture2D, in bounds: Rectangle, tint: Color = .white) {
        guard picture.id != 0, picture.width > 0, picture.height > 0 else {
            Shape.outline(bounds, theme.error)
            return
        }
        let size = Vector2(x: Float(picture.width), y: Float(picture.height))
        Shape.picture(
            picture,
            Rectangle(x: 0, y: 0, width: size.x, height: size.y),
            in: Self.pictureBounds(size: size, in: bounds),
            tint: tint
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
        let lines = shownLines(of: control, label: label, in: room, fontSize: fontSize) { theme.textWidth(of: $0, size: fontSize) }
        for line in lines {
            defer { y += fontSize + Self.textLineGap }
            // A line can run past its frame sideways, but not far above or below it.
            if let shown = Clip.room, Float(y + (fontSize * 2)) < shown.y || Float(y - fontSize) > shown.y + shown.height {
                continue
            }
            let x = left + control.alignment.offset(ofWidth: theme.textWidth(of: line, size: fontSize), in: room)
            theme.drawText(line, x: x, y: y, size: fontSize, color: style?.textColor ?? theme.text)
        }
    }

    /// The lines a control draws of its text: wrapped or shortened to `room` as its `overflow`
    /// says, or as they are without one. It only measures again when something changed.
    func shownLines(
        of control: UIScript.Control,
        label: String,
        in room: Int,
        fontSize: Int,
        measuredBy width: (String) -> Int
    ) -> [String] {
        func split() -> [String] {
            label.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        }
        guard let overflow = control.overflow else {
            return split()
        }
        if let shown = shownTexts[control.name], shown.label == label, shown.room == room, shown.fontSize == fontSize {
            return shown.lines
        }
        let lines = switch overflow {
        case .wrap: TextWrapper.linesKeepingBreaks(for: label, maximumWidth: room, measuredBy: width)
        case .shorten: split().map { TextWrapper.shortened($0, maximumWidth: room, measuredBy: width) }
        }
        shownTexts[control.name] = ShownText(label: label, room: room, fontSize: fontSize, lines: lines)
        return lines
    }

    private func buttonState(of control: UIScript.Control, in bounds: Rectangle) -> UIScript.ButtonState {
        if isOff(control.name) {
            return .disabled
        }
        if selectedNames.contains(control.name) {
            return .pressed
        }
        return Self.pointerState(in: bounds)
    }

    private static func pointerState(in bounds: Rectangle) -> UIScript.ButtonState {
        guard CheckCollisionPointRec(drawingPointer, bounds) else {
            return .normal
        }
        return IsMouseButtonDown(MouseButton.left) ? .pressed : .hovered
    }

    /// Where a checkbox's box goes: at the left of `bounds` and centered down it, at `size`, shrunk to
    /// fit without changing its shape.
    static func checkboxBox(size: Vector2, in bounds: Rectangle) -> Rectangle {
        guard size.x > 0, size.y > 0 else {
            return Rectangle(x: bounds.x, y: bounds.y, width: 0, height: 0)
        }
        let scale = min(1, bounds.width / size.x, bounds.height / size.y)
        let height = size.y * scale
        return Rectangle(
            x: bounds.x,
            y: bounds.y + ((bounds.height - height) / 2).rounded(.down),
            width: size.x * scale,
            height: height
        )
    }

    // The box's size before it's fitted: one slice of its image, or a little over the text's height.
    private func boxSize(image: String?, fontSize: Int) -> Vector2 {
        guard let image else {
            return Vector2(x: Float(fontSize) + 4, y: Float(fontSize) + 4)
        }
        guard let texture = textures[image], let resource = script.resources.images[image] else {
            return Vector2(x: Self.missingImageSize, y: Self.missingImageSize)
        }
        return Vector2(x: Float(texture.width) / Float(resource.stateCount), y: Float(texture.height))
    }

    private func drawCheckbox(_ control: UIScript.Control, in bounds: Rectangle) {
        let theme = self.theme(for: control.name)
        let style = resolvedStyle(for: control)
        let fontSize = style?.fontSize ?? theme.textSizes.body
        let isOn = selectedNames.contains(control.name)
        let isFocused = focusedCheckbox == control.name
        let state = isOff(control.name) ? .disabled : Self.pointerState(in: bounds)
        let image = isOn ? control.checkedImage : control.image
        let box = Self.checkboxBox(size: boxSize(image: image, fontSize: fontSize), in: bounds)
        if let image {
            drawImage(named: image, state: state, in: box)
            if isFocused {
                theme.outlineRectangle(box, theme.accent)
            }
        } else {
            // A small box with a window's corners would look like a radio button.
            let theme = theme.corners(atMost: 4)
            // On, the box fills with the accent, unless a style colors the box or its tick.
            let isFilled = isOn && state != .disabled && style?.fillColor == nil && style?.backgroundColor == nil
            theme.fillRectangle(box, isFilled ? theme.accent : style?.backgroundColor ?? theme.inputBackground)
            let isLit = isFocused || state == .hovered || state == .pressed
            let outline = isLit ? (isFilled ? theme.text : theme.accent) : isFilled ? theme.accent : (style?.borderColor ?? theme.border)
            theme.outlineRectangle(box, outline)
            if isOn {
                let size = max(0, box.width - 4)
                theme.drawCheck(
                    at: Vector2(x: box.x + 2, y: box.y + (box.height / 2)),
                    size: size,
                    color: state == .disabled ? theme.secondaryText : isFilled ? theme.accentText : (style?.fillColor ?? theme.accent)
                )
            }
        }
        let left = box.x + box.width + Self.checkboxGap
        let room = bounds.x + bounds.width - left
        guard let label = labels[control.name], room > 0 else {
            return
        }
        // A pressed color meant for a fill, which a checkbox doesn't have, may not read without it.
        let hasChosenFill = state == .pressed && style?.selectedBackgroundColor != nil
        theme.drawText(
            theme.fitted(label, size: fontSize, in: room),
            x: Int(clamping: left),
            y: Int(clamping: bounds.y + ((bounds.height - Float(fontSize)) / 2)),
            size: fontSize,
            color: (hasChosenFill ? style?.textColor : style?.textColor(for: state)) ?? (state == .disabled ? theme.secondaryText : theme.text)
        )
    }

    // A popup's closed button: the picked row's title at its left, cut short to fit, and an arrow at its
    // right, outlined in the accent while it's lit, open, or has the keyboard.
    private func drawPopupButton(_ control: UIScript.Control, in bounds: Rectangle) {
        let theme = self.theme(for: control.name)
        let style = resolvedStyle(for: control)
        let fontSize = style?.fontSize ?? theme.textSizes.body
        let popup = popups[control.name]
        let isUsable = popup?.rows.isEmpty == false && !isOff(control.name)
        let isOpen = openPopup == control.name
        let state = !isUsable ? .disabled : isOpen ? .pressed : Self.pointerState(in: bounds)
        let isLit = isUsable && (state != .normal || focusedPopup == control.name)
        let chosen = chosenColors(of: control, style: style, state: state)
        theme.fillRectangle(bounds, chosen?.fill ?? style?.backgroundColor ?? theme.inputBackground)
        theme.outlineRectangle(bounds, isLit ? theme.accent : (style?.borderColor ?? theme.border))

        let color = chosen?.text ?? style?.textColor(for: state) ?? (state == .disabled ? theme.secondaryText : theme.text)
        let arrow = Float(fontSize) / 2
        let arrowLeft = bounds.x + bounds.width - PopupList.rowPadding - arrow
        let tip = Vector2(x: arrowLeft + (arrow / 2), y: bounds.y + ((bounds.height + (arrow / 2)) / 2))
        for x in [arrowLeft, arrowLeft + arrow] {
            DrawLineEx(Vector2(x: x, y: tip.y - (arrow / 2)), tip, 2, color)
        }
        let left = bounds.x + PopupList.rowPadding
        let room = arrowLeft - PopupList.rowPadding - left
        guard let label = shownText(of: control.name), room > 0 else {
            return
        }
        theme.drawText(
            theme.fitted(label, size: fontSize, in: room),
            x: Int(clamping: left),
            y: Int(clamping: bounds.y + ((bounds.height - Float(fontSize)) / 2)),
            size: fontSize,
            color: popup?.pickedIndex == nil && chosen == nil ? theme.secondaryText : color
        )
    }

    /// Draws the open list of a popup, if any.
    ///
    /// Call this after drawing every view, so nothing covers it, as for ``drawTooltip(at:)``.
    /// ``WindowManager/draw()`` does it for its windows.
    ///
    /// - Parameter origin: The view's top-left corner.
    public func drawPopup(at origin: Vector2) {
        guard let name = openPopup, let popup = popups[name], let layout = openPopupLayout(at: origin),
              let control = script.control(named: name) else {
            return
        }
        let theme = self.theme(for: name)
        let list = layout.bounds
        theme.drawMenuShadow(under: list)
        // Opaque, so what's under the list never shows between its rows. A see-through style is for the
        // button, so the list takes the theme's color instead.
        let own = resolvedStyle(for: control)?.backgroundColor
        var background = own?.a == 255 ? own ?? theme.inputBackground : theme.inputBackground
        background.a = 255
        theme.fillRectangle(list, background)
        theme.outlineRectangle(list, theme.border)
        for index in layout.visibleRows {
            if let bounds = layout.rowBounds(index) {
                drawPopupRow(popup.rows[index], of: control, in: bounds, isPicked: popup.pickedIndex == index, isHighlighted: popup.highlighted == index)
            }
        }
        if let geometry = popupScrollBar.geometry(in: list, position: layout.position) {
            popupScrollBar.draw(geometry, position: layout.position, theme: theme, pointer: InterfaceScale.current.pointer)
        }
    }

    // A disabled row's highlight is only an outline, so its dimmed words stay readable.
    private func drawPopupRow(_ row: PopupRow, of control: UIScript.Control, in bounds: Rectangle, isPicked: Bool, isHighlighted: Bool) {
        let theme = self.theme(for: control.name)
        let style = resolvedStyle(for: control)
        let fontSize = style?.fontSize ?? theme.textSizes.body
        let isFilled = isHighlighted && !row.isDisabled
        if isFilled {
            theme.fillRectangle(bounds, theme.menuHighlight)
        } else if isHighlighted {
            theme.outlineRectangle(bounds, theme.accent)
        }
        let color = isFilled ? theme.menuHighlightedText : row.isDisabled ? theme.secondaryText : (style?.textColor ?? theme.text)
        let top = Int(clamping: bounds.y + PopupList.rowMargin)
        let tickRoom = Float(fontSize) + PopupList.tickGap
        var left = bounds.x + PopupList.rowPadding
        var right = bounds.x + bounds.width - PopupList.rowPadding
        if isPicked {
            theme.drawCheck(at: Vector2(x: left, y: Float(top) + (Float(fontSize) / 2)), size: Float(fontSize), color: color)
        }
        left += tickRoom
        if let figure = row.figure {
            let figureColor = isFilled || row.isDisabled ? color : row.figureStyle.flatMap { resolvedStyles[$0]?.textColor } ?? color
            let x = right - Float(theme.textWidth(of: figure, size: fontSize))
            theme.drawText(figure, x: Int(clamping: x), y: top, size: fontSize, color: figureColor)
            right = x - PopupList.figureGap
        }
        theme.drawText(theme.fitted(row.title, size: fontSize, in: right - left), x: Int(clamping: left), y: top, size: fontSize, color: color)
        if let detail = row.detail {
            let size = theme.textSizes.tooltip
            theme.drawText(
                theme.fitted(detail, size: size, in: right - left),
                x: Int(clamping: left),
                y: top + fontSize + Int(PopupList.detailGap),
                size: size,
                color: isFilled ? color : theme.secondaryText
            )
        }
    }

    // The button Enter presses is filled with the accent, unless the document gave it a look of its own
    // with a style or image.
    private func drawButton(_ control: UIScript.Control, in bounds: Rectangle, isDefault: Bool, key: String?) {
        let state = buttonState(of: control, in: bounds)
        if let drawButton {
            let isDrawn = drawButton(control.name, bounds, state)
            InterfaceScale.restore()
            Clip.restore()
            if isDrawn {
                return
            }
        }
        let style = resolvedStyle(for: control)
        if let picture = pictures[control.name] {
            let look = pictureLook(of: control, style: style)
            let border = look.border
            if let fill = look.fill {
                theme.fillRectangle(bounds, fill)
            }
            let inner = Rectangle(
                x: bounds.x + border,
                y: bounds.y + border,
                width: max(0, bounds.width - (border * 2)),
                height: max(0, bounds.height - (border * 2))
            )
            drawPicture(picture, in: inner, tint: state == .disabled ? Fade(.white, 0.5) : .white)
            if let outline = look.outline {
                theme.outlineRectangle(bounds, outline, thickness: border)
            }
            return
        }
        let color: Color
        if let image = control.image {
            drawImage(named: image, state: state, in: bounds)
            color = style?.textColor(for: state) ?? (state == .disabled ? theme.secondaryText : theme.text)
        } else {
            let look = buttonColors(of: control, style: style, state: state, isDefault: isDefault)
            theme.fillRectangle(bounds, look.fill)
            theme.outlineRectangle(bounds, look.outline)
            color = look.text
        }
        guard var label = labels[control.name] else {
            return
        }
        let theme = self.theme(for: control.name)
        let fontSize = style?.fontSize ?? theme.textSizes.body
        let inset = Self.labelInset(for: control, style: style)
        if control.overflow != nil {
            let room = Int(clamping: bounds.width) - (inset * 2)
            label = shownLines(of: control, label: label, in: room, fontSize: fontSize) { theme.textWidth(of: $0, size: fontSize) }
                .joined(separator: "\n")
        }
        let width = Float(theme.textWidth(of: label, size: fontSize))
        var keyRoom: Float = 0
        var keyWidth: Float = 0
        if control.image == nil, state != .disabled, let key {
            keyWidth = Float(theme.textWidth(of: key, size: theme.textSizes.tooltip)) + (Self.keyPadding * 2)
            // Only when it fits beside the words, which come first.
            if width + Self.keyGap + keyWidth <= bounds.width - Float(inset * 2) {
                keyRoom = Self.keyGap + keyWidth
            }
        }
        let left = Self.labelStart(ofWidth: width + keyRoom, in: bounds, inset: inset, alignment: control.alignment)
        if keyRoom > 0, let key {
            drawKey(key, at: Vector2(x: left + width + Self.keyGap, y: bounds.y + (bounds.height / 2)), width: keyWidth, theme: theme, color: color)
        }
        theme.drawText(
            label,
            x: Int(clamping: left),
            y: Int(clamping: bounds.y + ((bounds.height - Float(fontSize)) / 2)),
            size: fontSize,
            color: color
        )
    }

    /// Where a button's words, and the key beside them, start across it.
    static func labelStart(
        ofWidth width: Float,
        in bounds: Rectangle,
        inset: Int,
        alignment: UIScript.TextAlignment
    ) -> Float {
        switch alignment {
        case .left: bounds.x + Float(inset)
        case .center: bounds.x + ((bounds.width - width) / 2)
        case .right: bounds.x + bounds.width - Float(inset) - width
        }
    }

    /// The least room between a button's words and its sides. Words held to a side clear its rounded corners.
    /// With no edge to be seen, they line up with whatever is above and below the button.
    static func labelInset(for button: UIScript.Control, style: UIScript.Style?) -> Int {
        guard button.alignment != .center else {
            return buttonLabelInset
        }
        let isOnlyWords = button.image == nil && style?.backgroundColor?.a == 0 && style?.borderColor?.a == 0
        return isOnlyWords ? 0 : alignedLabelInset
    }

    private static let keyGap: Float = 8
    private static let keyPadding: Float = 4

    // A key's name in a small outline, as on a keyboard, from the middle of its left edge.
    private func drawKey(_ key: String, at left: Vector2, width: Float, theme: InterfaceTheme, color: Color) {
        let size = theme.textSizes.tooltip
        let height = Float(size) + Self.keyPadding
        let box = Rectangle(x: left.x.rounded(), y: (left.y - (height / 2)).rounded(), width: width.rounded(), height: height)
        Shape.outline(box, color, radius: min(theme.cornerRadius, 3))
        theme.drawText(key, x: Int(clamping: box.x + Self.keyPadding), y: Int(clamping: box.y + (Self.keyPadding / 2)), size: size, color: color)
    }

    /// The keys that press a button now, to show on it: none until the player uses the keyboard, and none
    /// in a window behind another.
    func shownKeys() -> [String: String] {
        guard Self.isKeyboardInUse, hasKeys, openPopup == nil else {
            return [:]
        }
        var keys: [String: String] = [:]
        if let cancel = button(for: .escape) {
            keys[cancel] = "Esc"
        }
        // Enter in a text field submits its form, and in a text area starts a line.
        let enter = if let typingIn = focusedTextControl {
            textFields[typingIn] == nil ? nil : formsByControl[typingIn]?.submit.flatMap { isShown($0) ? $0 : nil }
        } else {
            button(for: .enter)
        }
        if let enter {
            keys[enter] = "Enter"
        }
        return keys
    }

    /// What a button draws behind and around a picture from the host, and how much room its border takes.
    ///
    /// A button whose document gives it an image shows only that, so a picture in its place has nothing
    /// behind it either. It still shows that it's selected.
    func pictureLook(
        of control: UIScript.Control,
        style: UIScript.Style?
    ) -> (fill: Color?, outline: Color?, border: Float) {
        let isSelected = selectedNames.contains(control.name)
        let isBare = control.image != nil
        return (
            fill: isBare ? nil : style?.backgroundColor ?? theme.panel,
            outline: isSelected ? theme.accent : isBare ? nil : style?.borderColor ?? theme.border,
            border: isSelected ? Float(Self.selectedPictureBorder) : isBare ? 0 : 1
        )
    }

    /// The colors of a button with no image, in the theme's unless its style says otherwise.
    ///
    /// The default button without a style fills with the accent, and the pointer tints a button whose style
    /// doesn't say how its words change under it.
    func buttonColors(
        of control: UIScript.Control,
        style: UIScript.Style?,
        state: UIScript.ButtonState,
        isDefault: Bool
    ) -> (fill: Color, outline: Color, text: Color) {
        let outline = style?.borderColor ?? theme.border
        if let chosen = chosenColors(of: control, style: style, state: state) {
            return (chosen.fill, outline, chosen.text)
        }
        if state == .disabled {
            let fill = style?.backgroundColor ?? theme.raised
            if style?.disabledTextColor == nil, fill.a > 127, InterfaceTheme.contrast(theme.secondaryText, fill) < 3 {
                // Quiet words wouldn't read on a bright fill, so the button loses it.
                return (theme.raised, theme.border, theme.secondaryText)
            }
            return (fill, outline, style?.disabledTextColor ?? theme.secondaryText)
        }
        let leads = isDefault && style == nil
        let fill = style?.backgroundColor ?? (leads ? theme.accent : theme.raised)
        let text = style?.textColor(for: state) ?? (leads ? theme.accentText : theme.text)
        let isPointedAt = state == .hovered && style?.highlightedTextColor == nil
            || state == .pressed && style?.selectedTextColor == nil
        return (isPointedAt ? InterfaceTheme.pointedAt(fill, text: text) : fill, leads ? theme.accent : outline, text)
    }

    /// What a selected or pressed button is filled with and draws its words in, or `nil` to look as it does
    /// otherwise.
    ///
    /// A style's `selectedBackgroundColor` applies whenever its `selectedTextColor` does. A style with only the
    /// words' color has said how it shows a selected button, so it keeps its fill. Any other selected button
    /// fills with the accent.
    func chosenColors(
        of control: UIScript.Control,
        style: UIScript.Style?,
        state: UIScript.ButtonState
    ) -> (fill: Color, text: Color)? {
        guard state == .pressed else {
            return nil
        }
        if let fill = style?.selectedBackgroundColor {
            return (fill, style?.selectedTextColor ?? InterfaceTheme.readable(on: fill))
        }
        guard selectedNames.contains(control.name), style?.selectedTextColor == nil else {
            return nil
        }
        return (theme.accent, theme.accentText)
    }

    // A thin track, filled up to the knob, so its value reads without comparing the two ends.
    private func drawSlider(_ control: UIScript.Control, in bounds: Rectangle) {
        let style = resolvedStyle(for: control)
        let knob = sliderThumb(of: control, in: bounds)
        let color = isOff(control.name) ? theme.secondaryText : (style?.fillColor ?? theme.accent)
        let parts = Self.sliderTrack(in: bounds, knob: knob)
        Self.fillPill(parts.track, style?.backgroundColor ?? Fade(theme.border, 0.6))
        if let border = style?.borderColor {
            Shape.outline(parts.track, border, radius: min(parts.track.width, parts.track.height) / 2)
        }
        Self.fillPill(parts.filled, color)
        Self.fillPill(knob, color)
        // Outlined while it has the keyboard, in the text's color, since the knob is the accent already.
        if focusedSlider == control.name {
            Shape.outline(knob, theme.text, radius: min(knob.width, knob.height) / 2)
        }
    }

    private static func fillPill(_ bounds: Rectangle, _ color: Color) {
        guard bounds.width > 0, bounds.height > 0 else {
            return
        }
        DrawRectangleRounded(InterfaceScale.current.onPixels(bounds), 1, Shape.cornerSegments, color)
    }

    private static let sliderTrackThickness: Float = 6

    /// Where a slider's track goes, thin and along the middle of its bounds, and the part of it that's
    /// filled: from its lowest value to the middle of the knob.
    static func sliderTrack(in bounds: Rectangle, knob: Rectangle) -> (track: Rectangle, filled: Rectangle) {
        var track = bounds
        if isVertical(bounds) {
            track.width = min(sliderTrackThickness, bounds.width)
            track.x += ((bounds.width - track.width) / 2).rounded(.down)
            var filled = track
            filled.y = knob.y + (knob.height / 2)
            filled.height = max(0, track.y + track.height - filled.y)
            return (track, filled)
        }
        track.height = min(sliderTrackThickness, bounds.height)
        track.y += ((bounds.height - track.height) / 2).rounded(.down)
        var filled = track
        filled.width = max(0, knob.x + (knob.width / 2) - track.x)
        return (track, filled)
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
