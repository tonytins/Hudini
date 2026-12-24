import Raylib

/// Displays host-provided plain-text items in a clipped, scrollable viewport.
///
/// By default the list works as a log: it opens on its newest items and stays at the end as
/// items arrive. A selectable list works as a pick list: it opens on its first items, stays where
/// it is when items change, and a click selects an item.
///
/// Once its lines don't all fit, the list draws a classic scroll bar down its right edge, taking
/// 15 pixels from its text: arrows scroll a line, the track a page, and the thumb drags.
@MainActor
public final class TextList {
    private static let padding: Int = 6
    private static let lineGap: Int = 2
    private static let linesPerWheelNotch: Float = 3

    /// The most seconds between two clicks on the same item that count as a double-click.
    public static let doubleClickInterval: Double = 0.5

    private var lines: [String] = []
    // The index of the item each line came from.
    private var lineItems: [Int] = []
    private var lineWidth: Int?
    // The visible line count `lines` was wrapped for, since that decides whether the bar shows.
    private var wrappedVisibleLineCount: Int?
    private var visibleLineCount = 1
    private var scrollBar = ScrollBar()
    // Whether the lines overflowed, so they were wrapped short of the scroll bar.
    private var showsScrollBar = false

    private var pendingWheelLines: Float = 0
    // The item the last click landed on, and when, so a second one can make a double-click.
    private var lastClick: (index: Int, time: Double)?

    /// The colors and size the list draws with. Setting it takes effect from the next draw, and keeps
    /// the list's items, selection, and scroll position. Colors and a size passed when creating the
    /// list still win.
    public var theme: InterfaceTheme {
        didSet {
            lineWidth = nil
        }
    }

    // What the caller asked for. Anything left out comes from the theme when drawing.
    private var fontSizeOverride: Int?
    private var textColorOverride: Color?
    private var backgroundColorOverride: Color?
    private var borderColorOverride: Color?

    var fontSize: Int {
        fontSizeOverride ?? theme.textSizes.body
    }

    var textColor: Color {
        textColorOverride ?? theme.text
    }

    var backgroundColor: Color {
        backgroundColorOverride ?? theme.raised
    }

    var borderColor: Color {
        borderColorOverride ?? theme.border
    }

    /// Replaces the colors and size the document's style gave this control, after its view resolved
    /// them against a new theme.
    func applyStyle(fontSize: Int?, textColor: Color?, backgroundColor: Color?, borderColor: Color?) {
        fontSizeOverride = fontSize
        textColorOverride = textColor
        backgroundColorOverride = backgroundColor
        borderColorOverride = borderColor
        lineWidth = nil
    }

    /// The plain-text items supplied by the host.
    public var items: [String] {
        didSet {
            lineWidth = nil
            if let selectedIndex, selectedIndex >= items.count {
                self.selectedIndex = nil
            }
        }
    }

    /// Whether clicking an item selects it.
    public let isSelectable: Bool

    /// The selected item, or `nil` when none is. It is always `nil` on a list that is not
    /// selectable, and an index outside `items` clears it.
    ///
    /// The list tracks a position, not an item, so a host that reorders `items` sets this again.
    public var selectedIndex: Int? {
        didSet {
            if let selectedIndex, !isSelectable || !items.indices.contains(selectedIndex) {
                self.selectedIndex = nil
            }
        }
    }

    /// An event produced by this list.
    public enum Event: Equatable, Sendable {
        /// A click changed the selected item to the one at this index.
        case selected(Int)

        /// The item at this index was double-clicked. The first click selected it.
        case submitted(Int)
    }

    /// How many lines the viewport is scrolled back from the newest content.
    ///
    /// The value is clamped to the available content during update and drawing.
    public private(set) var scrollOffset = 0

    /// The current scroll position, where zero is the oldest content and one
    /// is the newest content.
    public var scrollFraction: Float {
        let maximumOffset = max(0, lines.count - visibleLineCount)
        guard maximumOffset > 0 else {
            return 1
        }
        return 1 - (Float(scrollOffset) / Float(maximumOffset))
    }

    /// The fraction of the full scroll range visible in the viewport.
    public var scrollThumbFraction: Float {
        guard !lines.isEmpty else {
            return 1
        }
        return min(1, Float(visibleLineCount) / Float(lines.count))
    }


    /// Creates a list of the host's items.
    ///
    /// - Parameters:
    ///   - items: The items, top to bottom.
    ///   - fontSize: The text's size, or `nil` for the theme's `body` size.
    ///   - theme: The colors and size the list draws with.
    ///   - textColor: The text's color, or `nil` for the theme's.
    ///   - backgroundColor: The background's color, or `nil` for the theme's.
    ///   - borderColor: The border's color, or `nil` for the theme's.
    ///   - isSelectable: Whether clicking an item selects it.
    public init(
        items: [String] = [],
        fontSize: Int? = nil,
        theme: InterfaceTheme = .standard,
        textColor: Color? = nil,
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        isSelectable: Bool = false
    ) {
        precondition(fontSize.map { $0 > 0 } ?? true, "fontSize must be positive")
        self.items = items
        fontSizeOverride = fontSize
        self.theme = theme
        textColorOverride = textColor
        backgroundColorOverride = backgroundColor
        borderColorOverride = borderColor
        self.isSelectable = isSelectable
    }

    /// Updates the scroll bar, wheel, and Page Up and Page Down scrolling for this frame, and
    /// selection on a selectable list.
    ///
    /// A press on the scroll bar, and the pointer until it's let go, belong to the bar, so they
    /// never select an item. Positive values passed to ``scroll(byLines:)`` move toward older
    /// content. Returns an event when a click selects a different item, or when a second click on
    /// the same item within `doubleClickInterval` makes a double-click.
    @discardableResult
    public func update(in bounds: Rectangle) -> Event? {
        let event = update(in: bounds, wheel: GetMouseWheelMove())
        if CheckCollisionPointRec(InterfaceScale.current.pointer, bounds), !IsMouseButtonPressed(MouseButton.left), !scrollBar.isHeld {
            if IsKeyPressed(KeyboardKey.pageUp) {
                scroll(byLines: visibleLineCount)
            } else if IsKeyPressed(KeyboardKey.pageDown) {
                scroll(byLines: -visibleLineCount)
            }
        }
        return event
    }

    /// Updates as ``update(in:)`` does, with the wheel movement that's the list's, and leaving Page Up and
    /// Page Down to the caller. The wheel doesn't reach a list that `isInReach` is off for, such as one
    /// whose scrolling page cuts it off there.
    func update(in bounds: Rectangle, wheel: Float, isInReach: Bool = true) -> Event? {
        prepareLines(for: bounds)
        let mouse = InterfaceScale.current.pointer
        let tookPointer = updateScrollBar(
            in: bounds,
            pointer: mouse,
            isPressed: IsMouseButtonPressed(MouseButton.left),
            isDown: IsMouseButtonDown(MouseButton.left),
            time: GetTime()
        )
        guard !tookPointer else {
            return nil
        }
        guard IsMouseButtonPressed(MouseButton.left) else {
            if isInReach, CheckCollisionPointRec(mouse, bounds) {
                scroll(byWheelMovement: wheel)
            }
            return nil
        }

        return select(at: mouse, in: bounds, time: GetTime())
    }

    /// Whether the content at `bounds` can scroll the way a wheel movement goes, or at all without one.
    func canScroll(byWheelMovement movement: Float? = nil, in bounds: Rectangle) -> Bool {
        prepareLines(for: bounds)
        let last = max(0, lines.count - visibleLineCount)
        guard let movement else {
            return last > 0
        }
        return movement > 0 ? firstVisibleLine > 0 : firstVisibleLine < last
    }

    /// How many lines Page Up and Page Down move through.
    var linesPerPage: Int {
        visibleLineCount
    }

    // MARK: Scroll bar

    private var scrollBarPosition: ScrollBar.Position {
        ScrollBar.Position(
            first: firstVisibleLine,
            last: showsScrollBar ? max(0, lines.count - visibleLineCount) : 0,
            shown: visibleLineCount
        )
    }

    /// The scroll bar's parts at `bounds`, or `nil` when the list has no bar showing.
    func scrollBarGeometry(in bounds: Rectangle) -> ScrollBar.Geometry? {
        prepareLines(for: bounds)
        return scrollBar.geometry(in: bounds, position: scrollBarPosition)
    }

    /// Gives the scroll bar a width and an appearance's art, or `nil` art for the slim bar. Text wraps short of the new width from the next layout.
    func useScrollBar(width: Float, art: ScrollBar.Art?) {
        scrollBar.width = width
        scrollBar.art = art
        lineWidth = nil
    }

    /// Whether `point` is on the scroll bar the list shows at `bounds`.
    func scrollBarContains(_ point: Vector2, in bounds: Rectangle) -> Bool {
        scrollBarGeometry(in: bounds).map { CheckCollisionPointRec(point, $0.bar) } ?? false
    }

    /// Applies one frame of the pointer to the scroll bar, and reports whether the pointer is the
    /// bar's this frame.
    func updateScrollBar(in bounds: Rectangle, pointer: Vector2, isPressed: Bool, isDown: Bool, time: Double) -> Bool {
        prepareLines(for: bounds)
        let result = scrollBar.update(
            pointer: pointer,
            isPressed: isPressed,
            isDown: isDown,
            time: time,
            in: bounds,
            position: scrollBarPosition
        )
        if let first = result.first {
            scrollOffset = max(0, lines.count - visibleLineCount) - first
        }
        return result.tookPointer
    }

    /// Finds the item drawn under a point. An item that wraps covers all of its lines. This works
    /// whether or not the list is selectable.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - bounds: Where the list is drawn.
    /// - Returns: The item's index, or `nil` when no item is there.
    public func itemIndex(at point: Vector2, in bounds: Rectangle) -> Int? {
        prepareLines(for: bounds)
        let distance = point.y - bounds.y - Float(Self.padding)
        guard CheckCollisionPointRec(point, bounds), distance >= 0, !scrollBarContains(point, in: bounds) else {
            return nil
        }
        let row = Int(clamping: distance) / lineHeight
        let line = firstVisibleLine + row
        guard row < visibleLineCount, line < lines.count else {
            return nil
        }
        return lineItems[line]
    }

    /// The items with a line showing at `bounds`, from the top, each with where its lines are. A click
    /// anywhere in one lands on that item, so it leaves out the scroll bar.
    func visibleItems(in bounds: Rectangle) -> [(index: Int, bounds: Rectangle)] {
        prepareLines(for: bounds)
        let width = bounds.width - (showsScrollBar ? scrollBar.width : 0)
        let top = bounds.y + Float(Self.padding)
        let bottom = bounds.y + bounds.height
        let first = firstVisibleLine
        var result: [(index: Int, bounds: Rectangle)] = []
        for line in first..<max(first, min(lines.count, first + visibleLineCount)) {
            let y = top + Float((line - first) * lineHeight)
            // A list too short for a line still counts one, which may be cut off or out of sight.
            let height = min(Float(lineHeight), bottom - y)
            guard height > 0, width > 0 else {
                break
            }
            if let last = result.last, last.index == lineItems[line] {
                result[result.count - 1].bounds.height += height
            } else {
                result.append((lineItems[line], Rectangle(x: bounds.x, y: y, width: width, height: height)))
            }
        }
        return result
    }

    /// Selects the item at `point` for a click at `time`, in seconds. Reports a change to the
    /// selection, or a double-click when the last click landed on the same item close enough before.
    func select(at point: Vector2, in bounds: Rectangle, time: Double) -> Event? {
        guard isSelectable, let index = itemIndex(at: point, in: bounds) else {
            lastClick = nil
            return nil
        }
        if let lastClick, lastClick.index == index, time - lastClick.time <= Self.doubleClickInterval {
            // A third click starts over rather than making a second double-click.
            self.lastClick = nil
            return .submitted(index)
        }
        lastClick = (index, time)
        guard index != selectedIndex else {
            return nil
        }
        selectedIndex = index
        return .selected(index)
    }

    /// What a key does to the selection of the list with the keyboard.
    enum Key {
        case up, down, toStart, toEnd
    }

    /// Moves the selection by a key and scrolls it into view, reporting a change. With nothing selected,
    /// Down starts at the first item and Up at the last.
    func select(by key: Key, in bounds: Rectangle) -> Event? {
        guard isSelectable, !items.isEmpty else {
            return nil
        }
        let last = items.count - 1
        let index = switch key {
        case .up: selectedIndex.map { max($0 - 1, 0) } ?? last
        case .down: selectedIndex.map { min($0 + 1, last) } ?? 0
        case .toStart: 0
        case .toEnd: last
        }
        let isChanged = index != selectedIndex
        selectedIndex = index
        reveal(index, in: bounds)
        return isChanged ? .selected(index) : nil
    }

    // Scrolls as little as shows all of an item, or its first lines when it's taller than the list.
    private func reveal(_ index: Int, in bounds: Rectangle) {
        prepareLines(for: bounds)
        guard let first = lineItems.firstIndex(of: index), let last = lineItems.lastIndex(of: index) else {
            return
        }
        let top = min(max(firstVisibleLine, last - visibleLineCount + 1), first)
        scrollOffset = max(0, lines.count - visibleLineCount - top)
    }

    /// Moves through the list. Positive values reveal older content.
    public func scroll(byLines lineCount: Int) {
        let maximumOffset = max(0, lines.count - visibleLineCount)
        scrollOffset = min(max(scrollOffset + lineCount, 0), maximumOffset)
    }

    /// Moves to a scroll position, where zero is the oldest content and one is the newest.
    public func scroll(toFraction fraction: Float) {
        guard fraction.isFinite else {
            return
        }
        let maximumOffset = max(0, lines.count - visibleLineCount)
        scrollOffset = Int((1 - min(max(fraction, 0), 1)) * Float(maximumOffset) + 0.5)
    }

    /// Moves through the list by a mouse wheel reading. Positive values reveal older content.
    ///
    /// Partial lines carry over to later calls, so the small steps a trackpad
    /// reports still add up to movement.
    public func scroll(byWheelMovement movement: Float) {
        guard movement.isFinite else {
            return
        }
        pendingWheelLines += movement * Self.linesPerWheelNotch
        let lineCount = Int(clamping: pendingWheelLines)
        pendingWheelLines -= Float(lineCount)
        if lineCount != 0 {
            scroll(byLines: lineCount)
        }
    }

    /// Draws the list background, border, visible text, and its scroll bar when the text overflows.
    public func draw(in bounds: Rectangle) {
        prepareLines(for: bounds)

        theme.fillRectangle(bounds, backgroundColor)
        theme.outlineRectangle(bounds, borderColor)

        let firstLine = firstVisibleLine
        let endLine = min(lines.count, firstLine + visibleLineCount)
        let textBounds = Rectangle(
            x: bounds.x + 1,
            y: bounds.y + 1,
            width: max(0, bounds.width - 2 - (showsScrollBar ? scrollBar.width : 0)),
            height: max(0, bounds.height - 2)
        )
        Clip.begin(textBounds)
        for index in firstLine..<endLine {
            let y = Int(clamping: bounds.y) + Self.padding + ((index - firstLine) * lineHeight)
            if lineItems[index] == selectedIndex {
                Shape.fill(
                    Rectangle(
                        x: textBounds.x.rounded(.towardZero),
                        y: Float(y),
                        width: textBounds.width.rounded(.towardZero),
                        height: Float(lineHeight)
                    ),
                    theme.selectedItem
                )
            }
            theme.drawText(lines[index], x: Int(clamping: bounds.x) + Self.padding, y: y, size: fontSize, color: lineItems[index] == selectedIndex ? theme.selectedItemText ?? textColor : textColor)
        }
        Clip.end()
        if let geometry = scrollBar.geometry(in: bounds, position: scrollBarPosition) {
            scrollBar.draw(geometry, position: scrollBarPosition, theme: theme)
        }
    }

    private var lineHeight: Int {
        fontSize + Self.lineGap
    }

    private var firstVisibleLine: Int {
        max(0, lines.count - visibleLineCount) - scrollOffset
    }

    func prepareLines(for bounds: Rectangle) {
        let previousFirstLine = firstVisibleLine
        let width = max(1, Int(clamping: bounds.width) - (Self.padding * 2) - 2)
        visibleLineCount = max(
            1,
            (Int(clamping: bounds.height) - (Self.padding * 2) + Self.lineGap) / lineHeight
        )
        if lineWidth != width || wrappedVisibleLineCount != visibleLineCount {
            wrap(to: width)
            // The bar takes room only once the lines overflow, and wrapping short of it can only
            // add lines, so it still shows afterward.
            showsScrollBar = lines.count > visibleLineCount
            if showsScrollBar {
                wrap(to: max(1, width - Int(scrollBar.width)))
            }
            lineWidth = width
            wrappedVisibleLineCount = visibleLineCount
        }
        // scrollOffset counts from the end, so a pick list works out again what keeps its top line.
        let maximumOffset = max(0, lines.count - visibleLineCount)
        scrollOffset = isSelectable ? max(0, maximumOffset - previousFirstLine) : min(scrollOffset, maximumOffset)
    }

    private func wrap(to width: Int) {
        lines = []
        lineItems = []
        for (index, item) in items.enumerated() {
            let itemLines = TextWrapper.linesKeepingBreaks(for: item, maximumWidth: width) {
                theme.textWidth(of: $0, size: fontSize)
            }
            lines += itemLines
            lineItems += repeatElement(index, count: itemLines.count)
        }
    }
}
