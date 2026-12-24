import Foundation
import Raylib

/// A multi-line text box. It takes typing while it has focus: Enter adds a line break, and
/// Backspace removes the last character, repeating while held. Text wraps at spaces, and the area
/// scrolls with the wheel, through `scroll(byLines:)` and `scroll(toFraction:)`, and with the
/// classic scroll bar it draws down its right edge once its text doesn't fit. The bar takes 15
/// pixels from the text only then, and a press on it leaves focus where it was.
///
/// The caret stays at the end of the text, and typing scrolls it back into view. The built-in
/// raylib font draws printable ASCII, so other characters are ignored.
///
/// While it has focus, Command+V on macOS, or Control+V elsewhere, pastes at the caret, line breaks
/// included. The same with C copies the whole text, and with X cuts it.
///
/// An area can remember its bounds through `place(in:)`, for example from a ``FormLayout``, or
/// receive them on each `update(in:)` and `draw(in:)`.
@MainActor
public final class TextArea: FormLayoutControl {
    private static let padding: Int = 6
    private static let lineGap: Int = 4
    private static let caretRoom: Int = 4
    private static let linesPerWheelNotch: Float = 3

    private var _text: String = ""

    private let maxLength: Int

    private let placeholder: String?

    // What the caller asked for. Anything left out comes from the theme when drawing.
    private var fontSizeOverride: Int?
    private var textColorOverride: Color?
    private var backgroundColorOverride: Color?
    private var borderColorOverride: Color?

    // The theme's size this area uses without a fontSize: `input`, or another for an area that a
    // document owns.
    private let themeSize: KeyPath<InterfaceTheme.TextSizes, Int>

    private var fontSize: Int {
        fontSizeOverride ?? theme.textSizes[keyPath: themeSize]
    }

    private var textColor: Color {
        textColorOverride ?? theme.text
    }

    private var backgroundColor: Color {
        backgroundColorOverride ?? theme.inputBackground
    }

    private var borderColor: Color {
        borderColorOverride ?? theme.border
    }

    /// Replaces the colors and size the document's style gave this control, after its view resolved
    /// them against a new theme.
    func applyStyle(fontSize: Int?, textColor: Color?, backgroundColor: Color?, borderColor: Color?) {
        fontSizeOverride = fontSize
        textColorOverride = textColor
        backgroundColorOverride = backgroundColor
        borderColorOverride = borderColor
        wrappedWidth = nil
    }

    private var lines: [String] = []
    // The width `lines` was wrapped to, or nil when the text has changed since.
    private var wrappedWidth: Int?
    // The room lines were wrapped into, short of the scroll bar when it shows, which they align in.
    private var lineRoom = 1
    // The visible line count `lines` was wrapped for, since that decides whether the bar shows.
    private var wrappedVisibleLineCount: Int?
    private var visibleLineCount = 1
    private var scrollBar = ScrollBar()
    // Whether the text overflowed, so it was wrapped short of the scroll bar.
    private var showsScrollBar = false

    // The line at the top of the area.
    private var firstLine = 0
    // Whether the next layout moves to the last line, after typing or a followed change.
    private var movesToEnd: Bool
    private var pendingWheelLines: Float = 0

    /// The colors and size the area draws with. Setting it takes effect from the next draw, and keeps
    /// the area's text and focus. Colors and a size passed when creating the area still win.
    public var theme: InterfaceTheme {
        didSet {
            wrappedWidth = nil
        }
    }

    /// Whether this area only displays text. A read-only area never takes focus or typing, still
    /// scrolls, and the host can still set its `text`.
    public let isReadOnly: Bool

    /// Whether the area stays at its last line when its text changes while it shows that line, as
    /// a terminal or a log does. Scrolled back, it stays put. An area that follows opens at its
    /// last line, and one that doesn't opens at its first.
    public let follows: Bool

    /// Whether this area currently receives keyboard input.
    public private(set) var isFocused = false

    /// The area's most recently assigned bounds.
    public private(set) var bounds = Rectangle()

    /// Where each line sits across the area. The caret follows the end of the last line, and the
    /// placeholder is placed the same way.
    public var alignment: UIScript.TextAlignment = .left

    /// Creates a text area.
    ///
    /// - Parameters:
    ///   - text: The text it starts with.
    ///   - maximumLength: The most characters it accepts, counting line breaks.
    ///   - fontSize: The text's size, or `nil` for the theme's `input` size.
    ///   - theme: The colors and size the area draws with.
    ///   - placeholder: Text shown in the secondary color while the area is empty, or `nil` for none.
    ///   - textColor: The text's color, or `nil` for the theme's.
    ///   - backgroundColor: The background's color, or `nil` for the theme's.
    ///   - borderColor: The border's color, or `nil` for the theme's.
    ///   - isReadOnly: Whether the area only displays text. See ``isReadOnly``.
    ///   - follows: Whether it stays at its last line as text arrives. See ``follows``.
    public convenience init(
        text: String = "",
        maximumLength: Int,
        fontSize: Int? = nil,
        theme: InterfaceTheme = .standard,
        placeholder: String? = nil,
        textColor: Color? = nil,
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        isReadOnly: Bool = false,
        follows: Bool = false
    ) {
        self.init(
            text: text,
            maximumLength: maximumLength,
            fontSize: fontSize,
            themeSize: \.input,
            theme: theme,
            placeholder: placeholder,
            textColor: textColor,
            backgroundColor: backgroundColor,
            borderColor: borderColor,
            isReadOnly: isReadOnly,
            follows: follows
        )
    }

    /// Creates an area whose size, without a `fontSize`, is `themeSize` from the theme.
    init(
        text: String,
        maximumLength: Int,
        fontSize: Int?,
        themeSize: KeyPath<InterfaceTheme.TextSizes, Int>,
        theme: InterfaceTheme,
        placeholder: String?,
        textColor: Color?,
        backgroundColor: Color?,
        borderColor: Color?,
        isReadOnly: Bool,
        follows: Bool
    ) {
        precondition(maximumLength > 0, "maximumLength must be positive")
        precondition(fontSize.map { $0 > 0 } ?? true, "fontSize must be positive")
        maxLength = maximumLength
        fontSizeOverride = fontSize
        self.themeSize = themeSize
        self.theme = theme
        self.placeholder = placeholder
        textColorOverride = textColor
        backgroundColorOverride = backgroundColor
        borderColorOverride = borderColor
        self.isReadOnly = isReadOnly
        self.follows = follows
        movesToEnd = follows
        self.text = text
    }

    /// The text in the area, with `\n` between lines. Setting it keeps the scroll position, or
    /// stays at the last line when the area `follows` and shows it.
    public var text: String {
        get {
            _text
        }
        set {
            if follows, isAtEnd {
                movesToEnd = true
            }
            _text.removeAll()
            add(newValue)
            wrappedWidth = nil
        }
    }

    /// Gives or removes keyboard focus, for example so a window opens with its area ready for
    /// typing. A read-only area stays unfocused.
    ///
    /// `update` still applies the current frame's click, so a click outside the area takes focus
    /// away again if this is called before `update` in that frame. Focus is not shared between
    /// controls: remove it from the others first, or they all react to the same keys.
    public func setFocused(_ isFocused: Bool) {
        self.isFocused = isFocused && !isReadOnly
    }

    /// Returns the height required to display the given number of lines.
    public func height(forLineCount lineCount: Int) -> Int {
        (lineCount * lineHeight) - TextArea.lineGap + (TextArea.padding * 2)
    }

    /// The area's default four-line height when used in a ``FormLayout``.
    public var formHeight: Float {
        Float(height(forLineCount: 4))
    }

    /// Assigns the area's bounds, for example when placing it in a ``FormLayout``.
    public func place(in bounds: Rectangle) {
        self.bounds = bounds
    }

    /// Updates focus, typing, and wheel scrolling using the area's most recently assigned bounds,
    /// and reports whether typing changed the text.
    public func update() -> Bool {
        update(in: bounds)
    }

    /// Updates focus from pointer input, scrolls with the wheel while the pointer is over the area
    /// and with its scroll bar, takes typing while focused, and reports whether typing changed the
    /// text. Clicking outside the area gives up focus; a press on its scroll bar changes nothing.
    public func update(in bounds: Rectangle) -> Bool {
        update(in: bounds, wheel: GetMouseWheelMove())
    }

    /// Updates as ``update(in:)`` does, with the wheel movement that's the area's. A press doesn't reach an
    /// area that `isInReach` is off for, such as one whose scrolling page cuts it off there.
    func update(in bounds: Rectangle, wheel: Float, isInReach: Bool = true) -> Bool {
        self.bounds = bounds
        prepareLines(for: bounds)
        let mouse = InterfaceScale.current.pointer
        let barTookPointer = updateScrollBar(
            in: bounds,
            pointer: mouse,
            isPressed: isInReach && IsMouseButtonPressed(MouseButton.left),
            isDown: IsMouseButtonDown(MouseButton.left),
            time: GetTime()
        )
        if isInReach, CheckCollisionPointRec(mouse, bounds) {
            scroll(byWheelMovement: wheel)
        }
        guard !isReadOnly else {
            return false
        }
        if IsMouseButtonPressed(MouseButton.left), !barTookPointer {
            isFocused = isInReach && CheckCollisionPointRec(mouse, bounds)
        }
        guard isFocused else {
            return false
        }
        return takeTyping()
    }

    /// Takes this frame's typing regardless of focus and reports whether the text changed.
    func takeTyping() -> Bool {
        let before = _text
        while let character = GetCharPressed() {
            add(String(character))
        }
        ClipboardShortcut.applyPressed(apply)
        for enter in [KeyboardKey.enter, KeyboardKey.kpEnter]
        where IsKeyPressed(enter) || IsKeyPressedRepeat(enter) {
            add("\n")
        }
        if (IsKeyPressed(KeyboardKey.backspace) || IsKeyPressedRepeat(KeyboardKey.backspace)), !_text.isEmpty {
            _text.removeLast()
        }
        return typed(changing: before)
    }

    /// Records that typing replaced `before`, so the caret comes back into view, and reports
    /// whether anything changed.
    func typed(changing before: String) -> Bool {
        guard _text != before else {
            return false
        }
        wrappedWidth = nil
        movesToEnd = true
        return true
    }

    /// Adds typed text at the caret, as typing does, and reports whether the text changed.
    func type(_ typed: String) -> Bool {
        let before = _text
        add(typed)
        return self.typed(changing: before)
    }

    /// Applies a clipboard shortcut, reading what's pasted from `clipboard` and leaving there what's
    /// copied or cut.
    func apply(_ shortcut: ClipboardShortcut, clipboard: inout String?) {
        if shortcut == .paste {
            _ = type(clipboard ?? "")
            return
        }
        guard !_text.isEmpty else {
            return
        }
        clipboard = _text
        if shortcut == .cut {
            let before = _text
            _text = ""
            _ = typed(changing: before)
        }
    }

    // MARK: Scrolling

    private var lineHeight: Int {
        fontSize + TextArea.lineGap
    }

    private var lastFirstLine: Int {
        max(0, lines.count - visibleLineCount)
    }

    private var isAtEnd: Bool {
        firstLine >= lastFirstLine
    }

    /// The scroll position, where zero shows the first line and one shows the last.
    public var scrollFraction: Float {
        guard lastFirstLine > 0 else {
            return 1
        }
        return Float(firstLine) / Float(lastFirstLine)
    }

    /// The fraction of the text's lines the area shows at once.
    public var scrollThumbFraction: Float {
        guard !lines.isEmpty else {
            return 1
        }
        return min(1, Float(visibleLineCount) / Float(lines.count))
    }


    /// Moves through the text. Positive values reveal earlier lines, as for ``TextList``.
    public func scroll(byLines lineCount: Int) {
        firstLine = min(max(firstLine - lineCount, 0), lastFirstLine)
    }

    /// Moves to a scroll position, where zero shows the first line and one shows the last.
    public func scroll(toFraction fraction: Float) {
        guard fraction.isFinite else {
            return
        }
        firstLine = Int((min(max(fraction, 0), 1) * Float(lastFirstLine)) + 0.5)
    }

    /// Moves through the text by a mouse wheel reading. Positive values reveal earlier lines.
    ///
    /// Partial lines carry over to later calls, so the small steps a trackpad reports still add up
    /// to movement.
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

    /// Whether the text at `bounds` can scroll the way a wheel movement goes, or at all without one.
    func canScroll(byWheelMovement movement: Float? = nil, in bounds: Rectangle) -> Bool {
        prepareLines(for: bounds)
        guard let movement else {
            return lastFirstLine > 0
        }
        return movement > 0 ? firstLine > 0 : firstLine < lastFirstLine
    }

    /// How many lines Page Up and Page Down move through.
    var linesPerPage: Int {
        visibleLineCount
    }

    // MARK: Scroll bar

    private var scrollBarPosition: ScrollBar.Position {
        ScrollBar.Position(first: firstLine, last: showsScrollBar ? lastFirstLine : 0, shown: visibleLineCount)
    }

    /// The scroll bar's parts at `bounds`, or `nil` when the area has no bar showing.
    func scrollBarGeometry(in bounds: Rectangle) -> ScrollBar.Geometry? {
        prepareLines(for: bounds)
        return scrollBar.geometry(in: bounds, position: scrollBarPosition)
    }

    /// Gives the scroll bar a width and an appearance's art, or `nil` art for the theme's classic
    /// bar. Text wraps short of the new width from the next layout.
    func useScrollBar(width: Float, art: ScrollBar.Art?) {
        scrollBar.width = width
        scrollBar.art = art
        wrappedWidth = nil
    }

    /// Whether `point` is on the scroll bar the area shows at `bounds`.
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
            firstLine = first
        }
        return result.tookPointer
    }

    /// Wraps the text to `bounds` and keeps the scroll position within it.
    func prepareLines(for bounds: Rectangle) {
        let width = max(1, Int(clamping: bounds.width) - (TextArea.padding * 2) - TextArea.caretRoom)
        visibleLineCount = max(1, (Int(clamping: bounds.height) - (TextArea.padding * 2) + TextArea.lineGap) / lineHeight)
        if wrappedWidth != width || wrappedVisibleLineCount != visibleLineCount {
            wrap(to: width)
            // The bar takes room only once the text overflows, and wrapping short of it can only
            // add lines, so it still shows afterward.
            showsScrollBar = lines.count > visibleLineCount
            lineRoom = width
            if showsScrollBar {
                lineRoom = max(1, width - Int(scrollBar.width))
                wrap(to: lineRoom)
            }
            wrappedWidth = width
            wrappedVisibleLineCount = visibleLineCount
        }
        if movesToEnd {
            firstLine = lastFirstLine
            movesToEnd = false
        } else {
            firstLine = min(firstLine, lastFirstLine)
        }
    }

    private func wrap(to width: Int) {
        lines = _text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .flatMap { paragraph -> [String] in
                let wrapped = theme.wrappedLines(for: String(paragraph), size: fontSize, maximumWidth: width)
                return wrapped.isEmpty ? [""] : wrapped
            }
    }

    /// The first line the area shows, after the last ``update(in:)`` or ``draw(in:)``.
    var firstVisibleLine: Int {
        firstLine
    }

    // MARK: Drawing

    /// Draws the area in its most recently assigned bounds.
    public func draw() {
        draw(in: bounds)
    }

    /// Draws the area in `bounds`, with a caret at the end of the text when it has focus and the
    /// end is in view, and its scroll bar when the text overflows. Contents are clipped to the area.
    public func draw(in bounds: Rectangle) {
        prepareLines(for: bounds)
        theme.fillRectangle(bounds, backgroundColor)
        theme.outlineRectangle(bounds, isFocused ? theme.accent : borderColor)
        defer {
            if let geometry = scrollBar.geometry(in: bounds, position: scrollBarPosition) {
                scrollBar.draw(geometry, position: scrollBarPosition, theme: theme)
            }
        }
        Clip.begin(Rectangle(
            x: bounds.x + 1,
            y: bounds.y + 1,
            width: max(0, bounds.width - 2 - (showsScrollBar ? scrollBar.width : 0)),
            height: max(0, bounds.height - 2)
        ))
        defer {
            Clip.end()
        }
        let x = Int(clamping: bounds.x) + TextArea.padding
        let top = Int(clamping: bounds.y) + TextArea.padding
        func lineX(_ line: String) -> Int {
            x + alignment.offset(ofWidth: theme.textWidth(of: line, size: fontSize), in: lineRoom)
        }
        if _text.isEmpty, let placeholder {
            theme.drawText(placeholder, x: max(x, lineX(placeholder)), y: top, size: fontSize, color: theme.secondaryText)
        } else {
            let end = min(lines.count, firstLine + visibleLineCount)
            for index in firstLine..<end {
                theme.drawText(lines[index], x: lineX(lines[index]), y: top + ((index - firstLine) * lineHeight), size: fontSize, color: textColor)
            }
        }
        let caretLine = max(lines.count, 1) - 1
        if isFocused, Int(clamping: GetTime() * 2) % 2 == 0,
           caretLine >= firstLine, caretLine < firstLine + visibleLineCount {
            let last = lines.last ?? ""
            Shape.strip(
                Rectangle(
                    x: Float(lineX(last) + theme.textWidth(of: last, size: fontSize) + 2),
                    y: Float(top + ((caretLine - firstLine) * lineHeight)),
                    width: 2,
                    height: Float(fontSize)
                ),
                textColor
            )
        }
    }

    private func add(_ added: String) {
        var room = maxLength - _text.count
        for c in added {
            guard room > 0 else {
                return
            }
            // "\r\n" is one Character in Swift, so it never equals "\n".
            let c: Character = c == "\r\n" || c == "\r" ? "\n" : c
            if c == "\n" || (c >= " " && c <= "~") {
                _text.append(c)
                room -= 1
            }
        }
    }
}
