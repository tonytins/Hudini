import Raylib

/// A global menu bar, as a desktop shows the focused app's menus along the top of the screen.
///
/// The bar draws its menus' titles in the bounds the host gives it, and an open menu drops down
/// below them. The host draws the bar's background, so it can be a plain strip, a `<Panel>`
/// document with a region for the titles, or art of the game's own, and keeps the room it takes
/// out of a ``WindowManager``'s `workArea`.
///
/// Menus come from the host, a document, or both, merged with ``UIScript/Menu/merging(_:into:at:)``:
///
/// ```swift
/// menuBar.menus = UIScript.Menu.merging(windows.frontWindow?.view?.menus ?? [], into: appMenus)
/// if let name = menuBar.update(in: barBounds) {
///     // An app menu's item, or one of the front window's, which
///     // windows.pressMenuItem(named:) passes to it.
/// }
/// ```
///
/// Status items sit at the bar's right end, as a desktop's clock and indicators do. Each is a
/// button: a press reports its name from ``update(in:)``, as a picked item does, so give them names
/// no menu item has.
///
/// The pointer opens a menu by its title and picks an item, and moving to another title opens
/// that one instead. From the keyboard, Alt and a menu's `hotkey` opens it, the arrow keys move
/// through items and menus, Enter or an item's `hotkey` picks it, and Escape closes the menu. An
/// item's `shortcut` picks it whether a menu is open or not. Disabled items and menus can't be
/// picked, and their shortcuts do nothing. raylib also closes the window on Escape by default, so
/// call `SetExitKey(.null)` after `InitWindow`.
@MainActor
public final class MenuBar {
    /// One frame of the input the bar responds to.
    ///
    /// ``update(in:)`` reads it from raylib with ``current()``. A host's tests can build one and
    /// pass it to ``update(_:in:)``, so they drive the bar without a window.
    public struct Input: Equatable {
        /// A key the bar responds to.
        public enum Key: Equatable, Sendable {
            /// An arrow key.
            case up, down, left, right
            /// Enter, or the keypad's Enter.
            case enter
            /// Escape.
            case escape
            /// A letter, uppercase, or a digit.
            case character(Character)
        }

        /// Where the pointer is.
        public var pointer: Vector2
        /// Whether the left button was pressed this frame.
        public var isPressed: Bool
        /// Whether either Control key is held.
        public var isControlHeld: Bool
        /// Whether either Alt key is held.
        public var isAltHeld: Bool
        /// Whether either Shift key is held.
        public var isShiftHeld: Bool
        /// The keys pressed this frame, in the order the bar handles them.
        public var keys: [Key]

        /// Creates a frame of input.
        ///
        /// - Parameters:
        ///   - pointer: Where the pointer is.
        ///   - isPressed: Whether the left button was pressed this frame.
        ///   - isControlHeld: Whether either Control key is held.
        ///   - isAltHeld: Whether either Alt key is held.
        ///   - isShiftHeld: Whether either Shift key is held.
        ///   - keys: The keys pressed this frame.
        public init(
            pointer: Vector2 = .zero,
            isPressed: Bool = false,
            isControlHeld: Bool = false,
            isAltHeld: Bool = false,
            isShiftHeld: Bool = false,
            keys: [Key] = []
        ) {
            self.pointer = pointer
            self.isPressed = isPressed
            self.isControlHeld = isControlHeld
            self.isAltHeld = isAltHeld
            self.isShiftHeld = isShiftHeld
            self.keys = keys
        }

        private static let namedKeys: [(KeyboardKey, Key)] = [
            (.up, .up), (.down, .down), (.left, .left), (.right, .right),
            (.enter, .enter), (.kpEnter, .enter), (.escape, .escape),
        ]

        private static let characterKeys: [(KeyboardKey, Character)] =
            zip(Int(KeyboardKey.a.rawValue)...Int(KeyboardKey.z.rawValue), "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
                .compactMap { code, letter in KeyboardKey(rawValue: .init(code)).map { ($0, letter) } }
            + zip(Int(KeyboardKey.zero.rawValue)...Int(KeyboardKey.nine.rawValue), "0123456789")
                .compactMap { code, digit in KeyboardKey(rawValue: .init(code)).map { ($0, digit) } }

        /// Reads this frame's input from raylib.
        ///
        /// It checks each key the bar uses with `IsKeyPressed`, rather than taking raylib's queue
        /// of pressed keys, which the host's text fields read too. A key pressed and released
        /// within one frame, as automation such as `xdotool` can do, isn't seen.
        @MainActor
        public static func current() -> Input {
            var input = Input(
                pointer: InterfaceScale.current.pointer,
                isPressed: IsMouseButtonPressed(.left),
                isControlHeld: IsKeyDown(.leftControl) || IsKeyDown(.rightControl),
                isAltHeld: IsKeyDown(.leftAlt) || IsKeyDown(.rightAlt),
                isShiftHeld: IsKeyDown(.leftShift) || IsKeyDown(.rightShift)
            )
            for (key, named) in namedKeys where IsKeyPressed(key) {
                input.keys.append(named)
            }
            for (key, character) in characterKeys where IsKeyPressed(key) {
                input.keys.append(.character(character))
            }
            return input
        }
    }

    /// A button at the bar's right end, such as a clock, a volume control, or an app's indicator.
    ///
    /// A document describes one with a `<StatusItem>` root, read into ``UIScript/statusItem``, or
    /// the host makes one in code. A title-only item can show text the host changes each frame,
    /// such as the time.
    public struct StatusItem {
        /// The name a press reports.
        public var name: String

        /// The text the bar shows, after the image, or `nil` for none.
        public var title: String?

        /// A symbol the bar draws in its text color, scaled to the text's height, or `nil` for
        /// none. The host loads and unloads it.
        public var image: Texture2D?

        /// Whether the item shows as on, filled with the theme's `selectedItem`.
        public var isSelected: Bool

        /// Whether a small dot in the theme's accent marks something new behind the item.
        public var hasBadge: Bool

        /// How wide the item is, or `nil` to fit its image and title. Give one when
        /// ``MenuBar/drawStatusItem`` draws the item and it has neither.
        public var width: Float?

        /// Creates a status item.
        ///
        /// Each parameter sets the property of the same name.
        public init(
            name: String,
            title: String? = nil,
            image: Texture2D? = nil,
            isSelected: Bool = false,
            hasBadge: Bool = false,
            width: Float? = nil
        ) {
            self.name = name
            self.title = title
            self.image = image
            self.isSelected = isSelected
            self.hasBadge = hasBadge
            self.width = width
        }

        /// Creates a status item from a document's, with its image, which the host loads from the
        /// document's `resources.images`.
        ///
        /// - Parameters:
        ///   - item: The document's status item.
        ///   - image: The texture for its `image`, or `nil` for none.
        public init(_ item: UIScript.StatusItem, image: Texture2D? = nil) {
            self.init(name: item.name, title: item.title, image: image)
        }
    }

    private static let titlePadding: Float = 10
    private static let statusPadding: Float = 8
    private static let statusGap: Float = 4
    private static let badgeRadius: Float = 3
    private static let dropDownPadding: Float = 4
    private static let itemPadding: Float = 12
    private static let shortcutGap: Float = 24
    private static let separatorHeight: Float = 9
    private static let minimumDropDownWidth: Float = 160

    /// The colors, font, and text size the bar draws with. Its text is the theme's body size.
    public var theme: InterfaceTheme

    /// The menus, left to right. Setting them closes an open menu.
    public var menus: [UIScript.Menu] {
        didSet {
            close()
        }
    }

    /// Whether the first menu's title is bold, as an app or system menu's is on many desktops.
    public var emphasizesFirstMenu = false

    /// The status items, left to right, at the bar's right end. Those that would cover the menus'
    /// titles aren't shown.
    public var statusItems: [StatusItem] = []

    /// Draws a status item in its bounds in place of the bar's own drawing, or `nil` to let the bar
    /// draw it: its selected fill, image, title, and badge.
    ///
    /// Use it for icons drawn as shapes, such as when a game's font has no symbols.
    public var drawStatusItem: ((_ item: StatusItem, _ bounds: Rectangle) -> Void)?

    /// Writes a shortcut for the menus, such as to translate "Ctrl", or `nil` to use the shortcut's
    /// own `description`, such as `Ctrl+Shift+S`.
    public var shortcutLabel: ((UIScript.Shortcut) -> String)?

    /// Where open menus must stay, such as the screen, or `nil` to keep them within the bar's
    /// width.
    ///
    /// A bar along the top of the screen can leave it `nil`. A bar narrower than its menus, such
    /// as one inside a window, sets it so a drop-down can reach past the bar's ends. A drop-down
    /// that would cross the area's bottom moves up, and one taller than the area starts at its top.
    public var dropDownArea: Rectangle?

    /// The open menu's index in `menus`, or `nil` when every menu is closed.
    public private(set) var openMenu: Int?

    /// The highlighted entry's index in the open menu's `entries`, or `nil` for none.
    public private(set) var highlightedEntry: Int?

    /// Whether the last update used the pointer or keyboard, so nothing behind the bar should:
    /// a menu was open or opened, an item was picked, or the bar was pressed.
    public private(set) var tookInput = false

    private var disabledNames: Set<String> = []
    private var checkedNames: Set<String> = []
    private var selectedNames: Set<String> = []

    /// The bar of the window whose menus have joined this one's, so an item that's disabled or marked there
    /// is here too.
    weak var guest: MenuBar?

    /// Menus and items that can't be picked for now, whatever the host has disabled, such as a shell's while
    /// a modal window is open.
    var heldBack: Set<String> = []
    private var lastPointer: Vector2?

    /// Measures text in place of the theme's font, or `nil` to use the font.
    ///
    /// Set it in tests, which have no window to load a font into, such as to `{ $0.count * 8 }`.
    public var measure: ((String) -> Int)?

    /// Creates a bar.
    ///
    /// - Parameters:
    ///   - menus: The menus, left to right.
    ///   - theme: The colors, font, and text size the bar draws with.
    public init(menus: [UIScript.Menu] = [], theme: InterfaceTheme = .standard) {
        self.menus = menus
        self.theme = theme
    }

    // MARK: Disabled and checked

    /// Disables or enables a menu or item by name.
    ///
    /// A disabled menu doesn't open, and a disabled item can't be picked, from the menu or by its
    /// shortcut. Both draw in the theme's secondary text color.
    ///
    /// - Parameters:
    ///   - isDisabled: Whether to disable it.
    ///   - name: The menu's or item's name.
    public func setDisabled(_ isDisabled: Bool, named name: String) {
        if isDisabled {
            disabledNames.insert(name)
        } else {
            disabledNames.remove(name)
        }
    }

    /// Returns whether the menu or item with this name is disabled.
    public func isDisabled(named name: String) -> Bool {
        disabledNames.contains(name)
    }

    /// Marks an item with a check, such as a setting that's on, or clears it.
    ///
    /// - Parameters:
    ///   - isChecked: Whether to check it.
    ///   - name: The item's name.
    public func setChecked(_ isChecked: Bool, named name: String) {
        if isChecked {
            checkedNames.insert(name)
        } else {
            checkedNames.remove(name)
        }
    }

    /// Returns whether the item with this name is checked.
    public func isChecked(named name: String) -> Bool {
        checkedNames.contains(name)
    }

    /// Selects one item of a group, such as a speed menu's speeds, marking it with a dot, and clears
    /// the group's others.
    ///
    /// - Parameters:
    ///   - name: The item to select, or `nil` to clear the whole group.
    ///   - group: The names of every item in the group.
    public func setSelected(_ name: String?, inGroup group: [String]) {
        selectedNames.subtract(group)
        if let name {
            selectedNames.insert(name)
        }
    }

    /// Returns whether the item with this name is the selected one of its group.
    public func isSelected(named name: String) -> Bool {
        selectedNames.contains(name)
    }

    // What a menu or item draws and picks as, with the guest's marks and what's held back.
    private func isOff(named name: String) -> Bool {
        isDisabled(named: name) || heldBack.contains(name) || guest?.isDisabled(named: name) == true
    }

    private func isMarked(named name: String) -> Bool {
        isChecked(named: name) || guest?.isChecked(named: name) == true
    }

    private func isPicked(named name: String) -> Bool {
        isSelected(named: name) || guest?.isSelected(named: name) == true
    }

    // MARK: Input

    /// Handles this frame's pointer and keyboard input for a bar at `bounds`, and returns the name
    /// of the item picked, if any.
    ///
    /// Update the bar before what's behind it, and leave that alone this frame while `tookInput`
    /// is true.
    @discardableResult
    public func update(in bounds: Rectangle) -> String? {
        update(Input.current(), in: bounds)
    }

    /// Handles a frame of input for a bar at `bounds`, and returns the name of the item picked,
    /// if any.
    ///
    /// ``update(in:)`` calls it with ``Input/current()``. Call it directly to drive the bar from a
    /// test, with ``measure`` set when there's no window.
    ///
    /// - Parameters:
    ///   - input: The frame's pointer and keys.
    ///   - bounds: Where the bar is drawn.
    @discardableResult
    public func update(_ input: Input, in bounds: Rectangle) -> String? {
        let wasOpen = openMenu != nil
        var picked = handleKeys(input, in: bounds)
        if picked == nil {
            followPointer(to: input.pointer, in: bounds)
            if input.isPressed {
                picked = handlePress(at: input.pointer, in: bounds)
            }
        }
        lastPointer = input.pointer
        tookInput = wasOpen || openMenu != nil || picked != nil
            || (input.isPressed && CheckCollisionPointRec(input.pointer, bounds))
        return picked
    }

    private func handleKeys(_ input: Input, in bounds: Rectangle) -> String? {
        for key in input.keys {
            if case let .character(character) = key, input.isControlHeld || input.isAltHeld {
                let pressed = UIScript.Shortcut(
                    control: input.isControlHeld, alt: input.isAltHeld, shift: input.isShiftHeld, key: character
                )
                if let item = enabledItem(withShortcut: pressed) {
                    return pick(item)
                }
                if input.isAltHeld, !input.isControlHeld,
                   let index = menus.firstIndex(where: { Self.matches($0.hotkey, character) && !isOff(named: $0.name) }) {
                    open(index, highlightingFirst: true)
                }
                continue
            }
            if let openMenu, let picked = handleKey(key, in: openMenu) {
                return picked
            }
        }
        return nil
    }

    private func handleKey(_ key: Input.Key, in menu: Int) -> String? {
        switch key {
        case .escape:
            close()
        case .up:
            moveHighlight(by: -1, in: menu)
        case .down:
            moveHighlight(by: 1, in: menu)
        case .left:
            openNeighbor(of: menu, step: -1)
        case .right:
            openNeighbor(of: menu, step: 1)
        case .enter:
            if let highlightedEntry, case let .item(item) = menus[menu].entries[highlightedEntry] {
                return pick(item)
            }
        case let .character(character):
            if let item = menus[menu].items.first(where: { Self.matches($0.hotkey, character) && !isOff(named: $0.name) }) {
                return pick(item)
            }
        }
        return nil
    }

    // Only a pointer that moved changes what's open or highlighted, so a resting pointer doesn't
    // fight the arrow keys.
    private func followPointer(to pointer: Vector2, in bounds: Rectangle) {
        guard let openMenu, let lastPointer, lastPointer.x != pointer.x || lastPointer.y != pointer.y else {
            return
        }
        if let title = titleIndex(at: pointer, in: bounds) {
            if title != openMenu, !isOff(named: menus[title].name) {
                open(title, highlightingFirst: false)
            }
        } else {
            highlightedEntry = entryIndex(at: pointer, in: openMenu, bar: bounds).flatMap { isPickable(openMenu, $0) ? $0 : nil }
        }
    }

    private func handlePress(at pointer: Vector2, in bounds: Rectangle) -> String? {
        if let title = titleIndex(at: pointer, in: bounds) {
            if openMenu == title {
                close()
            } else if !isOff(named: menus[title].name) {
                open(title, highlightingFirst: false)
            }
            return nil
        }
        guard let openMenu else {
            return statusItemIndex(at: pointer, in: bounds).map { statusItems[$0].name }
        }
        if let entry = entryIndex(at: pointer, in: openMenu, bar: bounds) {
            if isPickable(openMenu, entry), case let .item(item) = menus[openMenu].entries[entry] {
                return pick(item)
            }
            // A separator or a disabled item keeps the menu open.
            return nil
        }
        // So does the drop-down's padding. Anywhere else closes it.
        if !CheckCollisionPointRec(pointer, dropDownBounds(of: openMenu, in: bounds)) {
            close()
        }
        return nil
    }

    /// Opens the menu with this name and highlights its first item that can be picked, as Alt and
    /// its hotkey do, such as for a key of the host's own. Does nothing for a disabled menu or a
    /// name no menu has.
    public func open(menuNamed name: String) {
        guard let index = menus.firstIndex(where: { $0.name == name }), !isOff(named: name) else {
            return
        }
        open(index, highlightingFirst: true)
    }

    /// Closes the open menu, if any.
    public func close() {
        openMenu = nil
        highlightedEntry = nil
    }

    private func open(_ menu: Int, highlightingFirst: Bool) {
        openMenu = menu
        highlightedEntry = highlightingFirst ? menus[menu].entries.indices.first { isPickable(menu, $0) } : nil
    }

    private func openNeighbor(of menu: Int, step: Int) {
        var index = menu
        for _ in menus.indices {
            index = (index + step + menus.count) % menus.count
            if !isOff(named: menus[index].name) {
                open(index, highlightingFirst: true)
                return
            }
        }
    }

    private func pick(_ item: UIScript.MenuItem) -> String {
        close()
        return item.name
    }

    // Steps to the next item that can be picked, wrapping, and past separators and disabled items.
    private func moveHighlight(by step: Int, in menu: Int) {
        let entries = menus[menu].entries
        guard entries.indices.contains(where: { isPickable(menu, $0) }) else {
            return
        }
        var index = highlightedEntry ?? (step > 0 ? -1 : entries.count)
        repeat {
            index = (index + step + entries.count) % entries.count
        } while !isPickable(menu, index)
        highlightedEntry = index
    }

    private func isPickable(_ menu: Int, _ entry: Int) -> Bool {
        guard case let .item(item) = menus[menu].entries[entry] else {
            return false
        }
        return !isOff(named: item.name)
    }

    private func enabledItem(withShortcut shortcut: UIScript.Shortcut?) -> UIScript.MenuItem? {
        guard let shortcut else {
            return nil
        }
        return menus.lazy
            .filter { !self.isOff(named: $0.name) }
            .flatMap(\.items)
            .first { $0.shortcut == shortcut && !self.isOff(named: $0.name) }
    }

    // MARK: Layout

    private var fontSize: Int {
        theme.textSizes.body
    }

    private var itemHeight: Float {
        Float(fontSize + 8)
    }

    private func textWidth(_ text: String) -> Float {
        Float(measure?(text) ?? theme.textWidth(of: text, size: fontSize))
    }

    /// Returns where a menu's title sits in the bar.
    ///
    /// - Parameters:
    ///   - index: The menu's index in ``menus``.
    ///   - bounds: Where the bar is drawn.
    public func titleBounds(_ index: Int, in bounds: Rectangle) -> Rectangle {
        var x = bounds.x
        for menu in menus[..<index] {
            x += textWidth(menu.title) + Self.titlePadding * 2
        }
        return Rectangle(x: x, y: bounds.y, width: textWidth(menus[index].title) + Self.titlePadding * 2, height: bounds.height)
    }

    /// Where the menus' titles end in a bar at `bounds`, so the host can draw its own things, such
    /// as a clock or status items, to the right without covering them.
    public func titlesEnd(in bounds: Rectangle) -> Float {
        menus.indices.last.map { titleBounds($0, in: bounds) }.map { $0.x + $0.width } ?? bounds.x
    }

    private func titleIndex(at point: Vector2, in bounds: Rectangle) -> Int? {
        menus.indices.first { CheckCollisionPointRec(point, titleBounds($0, in: bounds)) }
    }

    // Room for checks at the left, when any item in the menu is checked or selected: the mark and
    // a gap.
    private func checkRoom(_ menu: Int) -> Float {
        menus[menu].items.contains { isMarked(named: $0.name) || isPicked(named: $0.name) } ? Float(fontSize) + 6 : 0
    }

    private func label(for shortcut: UIScript.Shortcut) -> String {
        shortcutLabel?(shortcut) ?? shortcut.description
    }

    // An item's width: its image at the text's height, its title, and padding.
    private func statusItemWidth(_ item: StatusItem) -> Float {
        if let width = item.width {
            return width
        }
        let imageWidth = item.image.map { Float($0.width) * Float(fontSize) / Float(max($0.height, 1)) } ?? 0
        let titleWidth = item.title.map(textWidth) ?? 0
        let gap = imageWidth > 0 && titleWidth > 0 ? Self.statusGap : 0
        return imageWidth + gap + titleWidth + Self.statusPadding * 2
    }

    /// Returns where a status item sits at the bar's right end, or `nil` when there's no room for
    /// it right of the menus' titles, so it isn't shown.
    ///
    /// - Parameters:
    ///   - index: The item's index in ``statusItems``.
    ///   - bounds: Where the bar is drawn.
    public func statusItemBounds(_ index: Int, in bounds: Rectangle) -> Rectangle? {
        var right = bounds.x + bounds.width
        for item in statusItems[index...].reversed() {
            right -= statusItemWidth(item)
        }
        let width = statusItemWidth(statusItems[index])
        guard right >= titlesEnd(in: bounds) else {
            return nil
        }
        return Rectangle(x: right, y: bounds.y, width: width, height: bounds.height)
    }

    private func statusItemIndex(at point: Vector2, in bounds: Rectangle) -> Int? {
        statusItems.indices.first { index in
            statusItemBounds(index, in: bounds).map { CheckCollisionPointRec(point, $0) } ?? false
        }
    }

    private func entryHeight(_ entry: UIScript.Menu.Entry) -> Float {
        if case .separator = entry { Self.separatorHeight } else { itemHeight }
    }

    /// Returns where a menu's drop-down sits when it's open, under its title.
    ///
    /// It stays within ``dropDownArea``, or within the bar's width when that's `nil`. A host can
    /// use it to draw something of its own around an open menu, such as a shadow, before
    /// ``draw(in:)``.
    ///
    /// - Parameters:
    ///   - menu: The menu's index in ``menus``.
    ///   - bounds: Where the bar is drawn.
    public func dropDownBounds(of menu: Int, in bounds: Rectangle) -> Rectangle {
        let widest = menus[menu].items.map { item in
            textWidth(item.title) + (item.shortcut.map { Self.shortcutGap + textWidth(label(for: $0)) } ?? 0)
        }.max() ?? 0
        let width = max(Self.minimumDropDownWidth, widest + checkRoom(menu) + Self.itemPadding * 2)
        let height = menus[menu].entries.map(entryHeight).reduce(0, +) + Self.dropDownPadding * 2
        let area = dropDownArea ?? bounds
        let x = max(area.x, min(titleBounds(menu, in: bounds).x, area.x + area.width - width))
        var y = bounds.y + bounds.height
        if dropDownArea != nil {
            y = max(area.y, min(y, area.y + area.height - height))
        }
        return Rectangle(x: x, y: y, width: width, height: height)
    }

    /// Returns where an entry's row sits in a menu's drop-down.
    ///
    /// - Parameters:
    ///   - entry: The entry's index in the menu's `entries`.
    ///   - menu: The menu's index in ``menus``.
    ///   - bounds: Where the bar is drawn.
    public func entryBounds(_ entry: Int, of menu: Int, in bounds: Rectangle) -> Rectangle {
        let list = dropDownBounds(of: menu, in: bounds)
        let above = menus[menu].entries[..<entry].map(entryHeight).reduce(0, +)
        return Rectangle(
            x: list.x + Self.dropDownPadding,
            y: list.y + Self.dropDownPadding + above,
            width: list.width - Self.dropDownPadding * 2,
            height: entryHeight(menus[menu].entries[entry])
        )
    }

    private func entryIndex(at point: Vector2, in menu: Int, bar: Rectangle) -> Int? {
        menus[menu].entries.indices.first { CheckCollisionPointRec(point, entryBounds($0, of: menu, in: bar)) }
    }

    // MARK: Drawing

    /// Draws the menus' titles in a bar at `bounds`, and the open menu below them. Draw it after
    /// the windows, so an open menu sits on top of them.
    public func draw(in bounds: Rectangle) {
        drawTitles(in: bounds)
        drawOpenMenu(in: bounds)
    }

    /// Draws the open menu, if any, of a bar at `bounds`.
    func drawOpenMenu(in bounds: Rectangle) {
        if let openMenu {
            drawDropDown(openMenu, bar: bounds)
        }
    }

    /// Draws the bar without its open menu.
    func drawTitles(in bounds: Rectangle) {
        let textY = Int(bounds.y + (bounds.height - Float(fontSize)) / 2)
        for index in statusItems.indices {
            if let itemBounds = statusItemBounds(index, in: bounds) {
                drawStatusItem(statusItems[index], in: itemBounds)
            }
        }
        for index in menus.indices {
            let title = titleBounds(index, in: bounds)
            let isOpen = openMenu == index
            if isOpen {
                Shape.fill(title, theme.menuHighlight)
            }
            let color = isOff(named: menus[index].name) ? theme.secondaryText : isOpen ? theme.menuHighlightedText : theme.text
            drawLabel(
                menus[index].title, hotkey: menus[index].hotkey,
                x: Int(title.x + Self.titlePadding), y: textY,
                color: color, isBold: emphasizesFirstMenu && index == 0
            )
        }
    }

    private func drawStatusItem(_ item: StatusItem, in bounds: Rectangle) {
        if let drawStatusItem {
            drawStatusItem(item, bounds)
            InterfaceScale.restore()
            return
        }
        if item.isSelected {
            Shape.fill(bounds, theme.selectedItem)
        }
        var x = bounds.x + Self.statusPadding
        let top = bounds.y + (bounds.height - Float(fontSize)) / 2
        if let image = item.image {
            let width = Float(image.width) * Float(fontSize) / Float(max(image.height, 1))
            Shape.picture(
                image,
                Rectangle(x: 0, y: 0, width: Float(image.width), height: Float(image.height)),
                in: Rectangle(x: x, y: top, width: width, height: Float(fontSize)),
                tint: theme.text
            )
            x += width + (item.title == nil ? 0 : Self.statusGap)
        }
        if let title = item.title {
            theme.drawText(title, x: Int(x), y: Int(top), size: fontSize, color: theme.text)
        }
        if item.hasBadge {
            let center = Vector2(x: bounds.x + bounds.width - Self.badgeRadius - 2, y: top)
            DrawCircleV(center, Self.badgeRadius, theme.accent)
        }
    }

    private func drawDropDown(_ menu: Int, bar: Rectangle) {
        let list = dropDownBounds(of: menu, in: bar)
        theme.drawMenuShadow(under: list)
        // Opaque even when the theme's panels let what's behind show through, so the windows under
        // an open menu never show between its items.
        var background = theme.panel
        background.a = 255
        theme.fillRectangle(list, background)
        theme.outlineRectangle(list, theme.border)
        let checkRoom = checkRoom(menu)
        for (index, entry) in menus[menu].entries.enumerated() {
            let row = entryBounds(index, of: menu, in: bar)
            guard case let .item(item) = entry else {
                let y = Int(row.y + row.height / 2)
                Shape.strip(Rectangle(x: row.x.rounded(.towardZero) + 4, y: Float(y), width: row.width.rounded(.towardZero) - 8, height: 1), theme.border)
                continue
            }
            let isHighlighted = highlightedEntry == index
            if isHighlighted {
                theme.fillRectangle(row, theme.menuHighlight)
            }
            let color = isOff(named: item.name) ? theme.secondaryText : isHighlighted ? theme.menuHighlightedText : theme.text
            let textY = Int(row.y + (row.height - Float(fontSize)) / 2)
            let textX = row.x + Self.itemPadding - Self.dropDownPadding
            if isMarked(named: item.name) {
                theme.drawCheck(at: Vector2(x: textX, y: row.y + row.height / 2), size: Float(fontSize), color: color)
            } else if isPicked(named: item.name) {
                DrawCircleV(Vector2(x: textX + Float(fontSize) / 2, y: row.y + row.height / 2), Float(fontSize) / 5, color)
            }
            drawLabel(item.title, hotkey: item.hotkey, x: Int(textX + checkRoom), y: textY, color: color, isBold: false)
            if let shortcut = item.shortcut {
                let label = label(for: shortcut)
                let x = row.x + row.width - (Self.itemPadding - Self.dropDownPadding) - textWidth(label)
                theme.drawText(label, x: Int(x), y: textY, size: fontSize, color: isHighlighted ? color : theme.secondaryText)
            }
        }
    }

    // Underlines the hotkey's first match in the text, preferring one in the hotkey's own case, so
    // "Insert Time" with "T" underlines Time. Bold is the text drawn twice, a pixel apart, so only
    // one font needs loading.
    private func drawLabel(_ text: String, hotkey: Character?, x: Int, y: Int, color: Color, isBold: Bool) {
        theme.drawText(text, x: x, y: y, size: fontSize, color: color)
        if isBold {
            theme.drawText(text, x: x + 1, y: y, size: fontSize, color: color)
        }
        guard let letter = hotkey.flatMap({ text.firstIndex(of: $0) }) ?? text.firstIndex(where: { Self.matches(hotkey, $0) }) else {
            return
        }
        let start = Int(textWidth(String(text[..<letter])))
        let width = Int(textWidth(String(text[letter])))
        Shape.strip(Rectangle(x: Float(x + start), y: Float(y + fontSize + 1), width: Float(width), height: 1), color)
    }

    private static func matches(_ hotkey: Character?, _ character: Character) -> Bool {
        hotkey.map { $0.lowercased() == character.lowercased() } ?? false
    }
}
