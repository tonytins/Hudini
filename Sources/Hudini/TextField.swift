import Foundation
import Raylib

/// A one-line text box: it takes typed characters while it has focus, and Backspace removes the
/// last one, repeating while held. Raylib's built-in font draws only printable ASCII, so other
/// characters are not taken.
///
/// While it has focus, Command+V on macOS, or Control+V elsewhere, pastes at the end of the text,
/// leaving out the characters the field doesn't take, line breaks among them. The same with C
/// copies the whole text, and with X cuts it. A secure field pastes, but never copies or cuts.
///
/// A field can remember its bounds through `place(in:)`, for example from a ``FormLayout``, or
/// receive them on each `update(in:)` and `draw(in:)`.
@MainActor
public final class TextField: FormLayoutControl {
    private static let padding: Int = 6

    private static let caretRoom: Int = 4

    private static let mask: Character = "*"

    private var _text: String = ""

    private let maxLength: Int

    private let accepts: (Character) -> Bool

    /// The colors and size the field draws with. Setting it takes effect from the next draw, and
    /// keeps the field's text and focus. Colors and a size passed when creating the field still win.
    public var theme: InterfaceTheme

    private let placeholder: String?

    // What the caller asked for. Anything left out comes from the theme when drawing.
    private var fontSizeOverride: Int?
    private var textColorOverride: Color?
    private var backgroundColorOverride: Color?
    private var borderColorOverride: Color?

    // The theme's size this field uses without a fontSize: `input`, or another for a field that a
    // window or document owns.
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
    }

    /// Whether this field only displays text. A read-only field never takes focus or typing, and
    /// the host can still set its `text`.
    public let isReadOnly: Bool

    /// Whether this field draws a mask character in place of each character, as a password field
    /// does. Only drawing changes: `text` and submissions still hold what was typed.
    public let isSecure: Bool

    /// Whether this field currently receives keyboard input.
    public private(set) var isFocused = false

    /// The field's most recently assigned bounds.
    public private(set) var bounds = Rectangle()

    /// Where the text sits while all of it fits, with the caret and placeholder placed with it.
    /// Text that doesn't fit fills the field from the left and scrolls, whatever the alignment.
    public var alignment: UIScript.TextAlignment = .left

    /// Creates a text field.
    ///
    /// - Parameters:
    ///   - text: The text it starts with.
    ///   - maximumLength: The most characters it accepts.
    ///   - characters: Whether the field accepts a typed character. Others are dropped.
    ///   - fontSize: The text's size, or `nil` for the theme's `input` size.
    ///   - theme: The colors and size the field draws with.
    ///   - placeholder: Text shown in the secondary color while the field is empty, or `nil` for
    ///     none.
    ///   - textColor: The text's color, or `nil` for the theme's.
    ///   - backgroundColor: The background's color, or `nil` for the theme's.
    ///   - borderColor: The border's color, or `nil` for the theme's.
    ///   - isReadOnly: Whether the field only displays text. See ``isReadOnly``.
    ///   - isSecure: Whether it masks what's typed, as a password field does. See ``isSecure``.
    public convenience init(
        text: String = "",
        maximumLength: Int,
        accepting characters: @escaping (Character) -> Bool = { _ in true },
        fontSize: Int? = nil,
        theme: InterfaceTheme = .standard,
        placeholder: String? = nil,
        textColor: Color? = nil,
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        isReadOnly: Bool = false,
        isSecure: Bool = false
    ) {
        self.init(
            text: text,
            maximumLength: maximumLength,
            accepting: characters,
            fontSize: fontSize,
            themeSize: \.input,
            theme: theme,
            placeholder: placeholder,
            textColor: textColor,
            backgroundColor: backgroundColor,
            borderColor: borderColor,
            isReadOnly: isReadOnly,
            isSecure: isSecure
        )
    }

    /// Creates a field whose size, without a `fontSize`, is `themeSize` from the theme.
    init(
        text: String = "",
        maximumLength: Int,
        accepting characters: @escaping (Character) -> Bool = { _ in true },
        fontSize: Int?,
        themeSize: KeyPath<InterfaceTheme.TextSizes, Int>,
        theme: InterfaceTheme,
        placeholder: String? = nil,
        textColor: Color? = nil,
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        isReadOnly: Bool = false,
        isSecure: Bool = false
    ) {
        precondition(maximumLength > 0, "maximumLength must be positive")
        precondition(fontSize.map { $0 > 0 } ?? true, "fontSize must be positive")
        maxLength = maximumLength
        accepts = characters
        fontSizeOverride = fontSize
        self.themeSize = themeSize
        self.theme = theme
        self.placeholder = placeholder
        textColorOverride = textColor
        backgroundColorOverride = backgroundColor
        borderColorOverride = borderColor
        self.isReadOnly = isReadOnly
        self.isSecure = isSecure
        self.text = text
    }

    /// An event produced by this field.
    public enum Event: Equatable, Sendable {
        /// The user submitted a non-empty draft.
        case submitted(String)
    }

    /// The text in the field.
    public var text: String {
        get {
            _text
        }
        set {
            _text.removeAll()
            _ = type(newValue)
        }
    }

    /// The text as the field draws it.
    var shownText: String {
        isSecure ? String(repeating: TextField.mask, count: _text.count) : _text
    }

    /// The height this field is drawn at.
    public var height: Int {
        fontSize + (TextField.padding * 2)
    }

    /// The field's default height when used in a ``FormLayout``.
    public var formHeight: Float {
        Float(height)
    }

    /// Assigns the field's bounds, for example when placing it in a ``FormLayout``.
    public func place(in bounds: Rectangle) {
        self.bounds = bounds
    }

    /// Gives or removes keyboard focus, for example so a window opens with its field ready for
    /// typing. A read-only field stays unfocused.
    ///
    /// `update` still applies the current frame's click, so a click outside the field takes focus
    /// away again if this is called before `update` in that frame. Focus is not shared between
    /// fields: remove it from the others first, or they all react to the same keys.
    public func setFocused(_ isFocused: Bool) {
        self.isFocused = isFocused && !isReadOnly
    }

    /// Takes this frame's typing regardless of focus and reports whether the text changed.
    func takeTyping() -> Bool {
        let before = _text
        while let character = GetCharPressed() {
            _ = type(String(character))
        }
        ClipboardShortcut.applyPressed(apply)
        if (IsKeyPressed(KeyboardKey.backspace) || IsKeyPressedRepeat(KeyboardKey.backspace)), _text.count > 0 {
            _text.removeLast()
        }
        return _text != before
    }

    /// Updates focus and keyboard input using the field's most recently assigned bounds.
    public func update() -> Event? {
        update(in: bounds)
    }

    /// Updates focus from pointer input and handles keyboard input while focused.
    ///
    /// Clicking outside the field gives up focus. Enter returns a submission
    /// event for non-empty text and clears the draft.
    public func update(in bounds: Rectangle) -> Event? {
        takeInput(in: bounds) ? submit() : nil
    }

    /// Updates focus and takes typing as ``update(in:)`` does, and reports whether Enter was pressed,
    /// leaving what that submits to the caller. A press doesn't reach a field that `isInReach` is off for,
    /// such as one whose scrolling page cuts it off there.
    func takeInput(in bounds: Rectangle, isInReach: Bool = true) -> Bool {
        self.bounds = bounds
        guard !isReadOnly else {
            return false
        }
        if IsMouseButtonPressed(MouseButton.left) {
            isFocused = isInReach && CheckCollisionPointRec(InterfaceScale.current.pointer, bounds)
        }
        guard isFocused else {
            return false
        }
        _ = takeTyping()
        return IsKeyPressed(KeyboardKey.enter) || IsKeyPressed(KeyboardKey.kpEnter)
    }

    /// Submits and clears the current draft when it contains non-whitespace text.
    ///
    /// The submitted text is preserved exactly. An empty or whitespace-only
    /// draft remains in the field and produces no event, and a read-only field
    /// never submits.
    public func submit() -> Event? {
        guard !isReadOnly, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let submittedText = text
        text = ""
        return .submitted(submittedText)
    }

    /// Draws the field in its most recently assigned bounds.
    public func draw() {
        draw(in: bounds)
    }

    /// Draws the field in `bounds`, showing a caret when it has focus.
    ///
    /// Contents are clipped to the field. Text too wide to fit shifts left so
    /// its end and the caret stay visible.
    public func draw(in bounds: Rectangle) {
        theme.fillRectangle(bounds, backgroundColor)
        theme.outlineRectangle(bounds, isFocused ? theme.accent : borderColor)
        let text = shownText
        let left = Int(clamping: bounds.x) + TextField.padding
        let room = max(0, Int(clamping: bounds.width) - (TextField.padding * 2))
        let textWidth = theme.textWidth(of: text, size: fontSize)
        let overflow = max(0, textWidth + TextField.caretRoom - room)
        let x = overflow > 0
            ? left - overflow
            : left + alignment.offset(ofWidth: textWidth + TextField.caretRoom, in: room)
        let y = Int(clamping: bounds.y) + ((Int(clamping: bounds.height) - fontSize) / 2)
        Clip.begin(Rectangle(x: Float(left), y: bounds.y + 1, width: Float(room), height: max(0, bounds.height - 2)))
        defer {
            Clip.end()
        }
        if text.isEmpty, let placeholder {
            let placeholderX = left + alignment.offset(ofWidth: theme.textWidth(of: placeholder, size: fontSize), in: room)
            theme.drawText(placeholder, x: max(left, placeholderX), y: y, size: fontSize, color: theme.secondaryText)
        } else {
            theme.drawText(text, x: x, y: y, size: fontSize, color: textColor)
        }
        if isFocused, Int(clamping: GetTime() * 2) % 2 == 0 {
            let caretX = x + textWidth + 2
            Shape.strip(Rectangle(x: Float(caretX), y: Float(y), width: 2, height: Float(fontSize)), textColor)
        }
    }

    /// Adds typed or pasted text at the caret, dropping the characters the field doesn't take and
    /// any past its maximum length, and reports whether the text changed.
    func type(_ typed: String) -> Bool {
        var room = maxLength - _text.count
        let before = room
        for c in typed {
            guard room > 0 else {
                break
            }
            if c >= " ", c <= "~", accepts(c) {
                _text.append(c)
                room -= 1
            }
        }
        return room != before
    }

    /// Applies a clipboard shortcut, reading what's pasted from `clipboard` and leaving there what's
    /// copied or cut.
    func apply(_ shortcut: ClipboardShortcut, clipboard: inout String?) {
        if shortcut == .paste {
            _ = type(clipboard ?? "")
            return
        }
        guard !isSecure, !_text.isEmpty else {
            return
        }
        clipboard = _text
        if shortcut == .cut {
            _text = ""
        }
    }
}
