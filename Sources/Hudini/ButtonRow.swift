import Foundation
import Raylib

/// Draws and hit-tests a row of buttons aligned to a bottom-right corner.
@MainActor
public enum ButtonRow {
    private static let height: Int = 30

    private static let labelPadding: Int = 14

    private static let gap: Int = 10

    /// How tall the row is.
    public static let rowHeight: Int = height

    /// Finds the enabled button under a point.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - corner: The row's bottom-right corner.
    ///   - labels: The buttons' labels, left to right.
    ///   - enabled: Whether each button is enabled, or `nil` for all of them. A button with no flag
    ///     is enabled.
    ///   - theme: The theme the row is drawn with, so buttons are measured the same way.
    /// - Returns: The index of the enabled button containing `point`, or `nil` if there is none.
    public static func buttonIndex(
        at point: Vector2,
        endingAt corner: Vector2,
        labels: [String],
        enabled: [Bool]? = nil,
        theme: InterfaceTheme = .standard
    ) -> Int? {
        for index in labels.indices where isEnabled(index, enabled) {
            if CheckCollisionPointRec(point, bounds(endingAt: corner, labels: labels, index: index, theme: theme)) {
                return index
            }
        }
        return nil
    }

    /// Draws the row. Disabled buttons are dimmed.
    ///
    /// - Parameters:
    ///   - labels: The buttons' labels, left to right.
    ///   - corner: The row's bottom-right corner.
    ///   - mousePosition: The pointer, which highlights the enabled button under it.
    ///   - enabled: Whether each button is enabled, or `nil` for all of them. A button with no flag
    ///     is enabled.
    ///   - theme: The theme to draw with.
    public static func draw(
        labels: [String],
        endingAt corner: Vector2,
        mousePosition: Vector2,
        enabled: [Bool]? = nil,
        theme: InterfaceTheme = .standard
    ) {
        for index in labels.indices {
            let buttonBounds = bounds(endingAt: corner, labels: labels, index: index, theme: theme)
            theme.fillRectangle(buttonBounds, theme.border)
            let color = !isEnabled(index, enabled)
                ? theme.secondaryText
                : CheckCollisionPointRec(mousePosition, buttonBounds) ? theme.accent : theme.text
            theme.drawText(labels[index], x: Int(clamping: buttonBounds.x) + labelPadding, y: Int(clamping: buttonBounds.y) + ((height - theme.textSizes.button) / 2), size: theme.textSizes.button, color: color)
        }
    }

    private static func isEnabled(_ index: Int, _ enabled: [Bool]?) -> Bool {
        guard let enabled, enabled.indices.contains(index) else {
            return true
        }
        return enabled[index]
    }

    private static func bounds(endingAt corner: Vector2, labels: [String], index: Int, theme: InterfaceTheme) -> Rectangle {
        var right = corner.x
        for i in stride(from: labels.count - 1, through: 0, by: -1) {
            let width = theme.textWidth(of: labels[i], size: theme.textSizes.button) + (labelPadding * 2)
            if i == index {
                return Rectangle(x: right - Float(width), y: corner.y - Float(height), width: Float(width), height: Float(height))
            }
            right -= Float(width + gap)
        }
        return Rectangle()
    }
}
