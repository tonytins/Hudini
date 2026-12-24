import Raylib

/// Lays out and draws a bottom-left row of icon buttons.
public enum IconToolbar {
    private static let buttonSize: Float = 42
    private static let buttonGap: Float = 4
    private static let padding: Float = 6
    private static let barHeight = buttonSize + (padding * 2)

    /// Returns the toolbar's bounds in the bottom-left corner of an area.
    ///
    /// - Parameters:
    ///   - itemCount: How many buttons the toolbar holds.
    ///   - area: The area the toolbar sits in.
    ///   - inset: The room between the toolbar and the area's left and bottom edges.
    public static func bounds(
        itemCount: Int,
        in area: Rectangle,
        inset: Float = 12
    ) -> Rectangle {
        precondition(itemCount >= 0, "itemCount must not be negative")
        precondition(inset >= 0, "inset must not be negative")
        guard itemCount > 0 else {
            return Rectangle()
        }

        let width = (Float(itemCount) * buttonSize)
            + (Float(itemCount - 1) * buttonGap)
            + (padding * 2)
        return Rectangle(
            x: area.x + inset,
            y: area.y + area.height - inset - barHeight,
            width: width,
            height: barHeight
        )
    }

    /// Returns a button's bounds.
    ///
    /// - Parameters:
    ///   - index: The button's position, from the left.
    ///   - itemCount: How many buttons the toolbar holds.
    ///   - area: The area the toolbar sits in.
    ///   - inset: The room between the toolbar and the area's left and bottom edges.
    /// - Returns: The button's bounds, or `nil` when `index` is outside the toolbar.
    public static func buttonBounds(
        at index: Int,
        itemCount: Int,
        in area: Rectangle,
        inset: Float = 12
    ) -> Rectangle? {
        let toolbar = bounds(itemCount: itemCount, in: area, inset: inset)
        return bounds(ofButtonAt: index, itemCount: itemCount, in: toolbar)
    }

    private static func bounds(
        ofButtonAt index: Int,
        itemCount: Int,
        in toolbar: Rectangle
    ) -> Rectangle? {
        guard index >= 0, index < itemCount else {
            return nil
        }
        return Rectangle(
            x: toolbar.x + padding + (Float(index) * (buttonSize + buttonGap)),
            y: toolbar.y + padding,
            width: buttonSize,
            height: buttonSize
        )
    }

    /// Finds the button under a point.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - itemCount: How many buttons the toolbar holds.
    ///   - area: The area the toolbar sits in.
    ///   - inset: The room between the toolbar and the area's left and bottom edges.
    /// - Returns: The index of the button containing `point`, or `nil` when none does.
    public static func buttonIndex(
        at point: Vector2,
        itemCount: Int,
        in area: Rectangle,
        inset: Float = 12
    ) -> Int? {
        let toolbar = bounds(itemCount: itemCount, in: area, inset: inset)
        for index in 0..<itemCount {
            guard let button = bounds(
                ofButtonAt: index,
                itemCount: itemCount,
                in: toolbar
            ) else {
                continue
            }
            if CheckCollisionPointRec(point, button) {
                return index
            }
        }
        return nil
    }

    /// Draws the toolbar and each icon. The host provides the icons and owns the selection.
    ///
    /// - Parameters:
    ///   - itemCount: How many buttons the toolbar holds.
    ///   - selectedIndex: The selected button, or `nil` for none.
    ///   - mousePosition: The pointer, which highlights the button under it.
    ///   - area: The area the toolbar sits in.
    ///   - inset: The room between the toolbar and the area's left and bottom edges.
    ///   - theme: The theme to draw with.
    ///   - showsBackground: Whether to draw the toolbar's background. Pass `false` when the buttons
    ///     sit on a shared HUD surface.
    ///   - drawIcon: Draws one button's icon, given its index, its bounds, and the color to draw
    ///     it in, which is the accent while it's selected or under the pointer.
    @MainActor
    public static func draw(
        itemCount: Int,
        selectedIndex: Int?,
        mousePosition: Vector2,
        in area: Rectangle,
        inset: Float = 12,
        theme: InterfaceTheme = .standard,
        showsBackground: Bool = true,
        drawIcon: (Int, Rectangle, Color) -> Void
    ) {
        let toolbar = bounds(itemCount: itemCount, in: area, inset: inset)
        guard itemCount > 0 else {
            return
        }
        if showsBackground {
            theme.fillRectangle(toolbar, theme.panel)
            theme.outlineRectangle(toolbar, theme.border)
        }

        for index in 0..<itemCount {
            guard let button = bounds(
                ofButtonAt: index,
                itemCount: itemCount,
                in: toolbar
            ) else {
                continue
            }
            let isSelected = selectedIndex == index
            let isHovered = CheckCollisionPointRec(mousePosition, button)
            if isSelected || isHovered {
                theme.fillRectangle(button, isSelected ? theme.chosenTab : theme.border)
            }
            let iconColor = isSelected ? theme.chosenTabText : isHovered ? theme.accent : theme.text
            drawIcon(index, button, iconColor)
        }
    }
}
