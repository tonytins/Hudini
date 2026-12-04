import Foundation
import Raylib

/// A movable notice with a title, message, and dismiss button.
@MainActor
public final class NoticePanel {
    private static let padding: Int = 12

    private static let width: Int = 340

    private static let top: Int = WindowFrame.titleHeight + 8

    private static let buttonWidth: Int = 90

    private static let buttonHeight: Int = 28

    private static let buttonText: String = "Okay"

    private let frame: WindowFrame

    private var message = ""

    private var lines: [String] = []

    /// The look the notice draws with, including its frame. Setting it takes effect from the next draw,
    /// and wraps an open notice's message again.
    public var theme: InterfaceTheme {
        didSet {
            frame.theme = theme
            wrapMessage()
        }
    }

    /// Whether the notice is currently visible.
    public private(set) var isOpen: Bool = false

    /// The notice's screen bounds.
    public var bounds: Rectangle {
        let size = Vector2(x: Float(Self.width), y: Float(height))
        return frame.place(
            size: size,
            at: Vector2(x: (Float(GetScreenWidth()) - size.x) / 2, y: (Float(GetScreenHeight()) - size.y) / 2)
        )
    }

    /// Presents the notice.
    ///
    /// - Parameters:
    ///   - title: The panel's title.
    ///   - message: The notice's text.
    public func show(title: String, message: String) {
        frame.title = title
        self.message = message
        wrapMessage()
        isOpen = true
    }

    private func wrapMessage() {
        lines = theme.wrappedLines(
            for: message,
            size: theme.textSizes.body,
            maximumWidth: Self.width - (Self.padding * 2)
        )
    }

    /// Handles input for this frame, including dragging, and reports whether the notice was
    /// dismissed.
    ///
    /// Escape dismisses. raylib also closes the window on Escape by default, so
    /// call `SetExitKey(.null)` after `InitWindow` when using this panel.
    public func update() -> Bool {
        if !isOpen || frame.followPointer(in: bounds) {
            return false
        }
        let closed = IsKeyPressed(KeyboardKey.enter) || IsKeyPressed(KeyboardKey.kpEnter) || IsKeyPressed(KeyboardKey.escape) || (IsMouseButtonPressed(MouseButton.left) && CheckCollisionPointRec(GetMousePosition(), Self.buttonBounds(bounds))) || frame.update(in: bounds) == .close
        isOpen = !closed
        return closed
    }

    /// Draws the notice when it is open.
    public func draw() {
        if !isOpen {
            return
        }
        let bounds = bounds
        frame.draw(in: bounds)
        let x = Int(clamping: bounds.x) + Self.padding
        var y = Int(clamping: bounds.y) + Self.top
        for line in lines {
            theme.drawText(line, x: x, y: y, size: theme.textSizes.body, color: theme.secondaryText)
            y += lineHeight
        }
        let button = Self.buttonBounds(bounds)
        let hovered = CheckCollisionPointRec(GetMousePosition(), button)
        theme.fillRectangle(button, hovered ? theme.border : theme.panel)
        theme.outlineRectangle(button, theme.accent)
        let textX = Int(clamping: button.x + Float((Self.buttonWidth - theme.textWidth(of: Self.buttonText, size: theme.textSizes.body)) / 2))
        theme.drawText(Self.buttonText, x: textX, y: Int(clamping: button.y) + ((Self.buttonHeight - theme.textSizes.body) / 2), size: theme.textSizes.body, color: hovered ? theme.accent : theme.text)
    }

    private var lineHeight: Int {
        theme.textSizes.body + 4
    }

    private var height: Int {
        Self.top + (max(lines.count, 1) * lineHeight) + Self.padding + Self.buttonHeight + Self.padding
    }

    private static func buttonBounds(_ bounds: Rectangle) -> Rectangle {
        Rectangle(x: bounds.x + ((bounds.width - Float(buttonWidth)) / 2), y: bounds.y + bounds.height - Float(padding) - Float(buttonHeight), width: Float(buttonWidth), height: Float(buttonHeight))
    }

    /// Creates a notice panel using `theme`.
    public init(theme: InterfaceTheme = .standard) {
        self.theme = theme
        frame = WindowFrame(title: "", theme: theme)
    }
}
