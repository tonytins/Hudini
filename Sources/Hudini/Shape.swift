import Raylib

/// Draws plain shapes and pictures with their edges on whole pixels at any ``InterfaceScale``, so they
/// stay sharp, and lines of one thickness come out the same wherever they fall.
@MainActor
enum Shape {
    /// Fills a rectangle.
    static func fill(_ bounds: Rectangle, _ color: Color) {
        DrawRectangleRec(InterfaceScale.current.onPixels(bounds), color)
    }

    /// Fills a thin strip, such as a separator or a caret, as many pixels thick as any other of its
    /// thickness.
    ///
    /// - Parameters:
    ///   - bounds: The strip. Its shorter side is its thickness.
    ///   - color: The fill color.
    ///   - keepsFarSide: Whether its bottom or right side stays in place when its thickness is rounded, for
    ///     one against the far side of something, rather than its top or left.
    static func strip(_ bounds: Rectangle, _ color: Color, keepsFarSide: Bool = false) {
        DrawRectangleRec(InterfaceScale.current.strip(bounds, keepsFarSide: keepsFarSide), color)
    }

    // raylib's automatic count falls to one segment per corner at small radii, which draws a
    // straight diagonal, so a slider thumb would come out as a diamond.
    static let cornerSegments = 8

    /// Outlines a rectangle, inside its edges, with its corners rounded by `radius`.
    static func outline(_ bounds: Rectangle, _ color: Color, thickness: Float = 1, radius: Float = 0) {
        let scale = InterfaceScale.current
        let isScaled = scale.factor != 1
        let innerRadius = (radius - thickness) * scale.factor
        // In the screen's pixels, since raylib's rounded outline has half pixels built in.
        let edge = scale.pixels(under: bounds)
        let thickness = isScaled ? scale.lineWidth(thickness) * scale.factor : thickness
        // raylib draws a rounded outline outside its rectangle and a square one inside.
        var inner = Rectangle(
            x: edge.x + thickness,
            y: edge.y + thickness,
            width: edge.width - (thickness * 2),
            height: edge.height - (thickness * 2)
        )
        guard innerRadius > 0, inner.width > 0, inner.height > 0 else {
            DrawRectangleLinesEx(scale.units(over: edge), thickness / scale.factor, color)
            return
        }
        let roundness = innerRadius * 2 / min(inner.width, inner.height)
        guard isScaled else {
            DrawRectangleRoundedLinesEx(inner, roundness, cornerSegments, thickness, color)
            return
        }
        // A thicker line starts half a pixel in.
        if thickness > 1 {
            inner = Rectangle(x: inner.x - 0.5, y: inner.y - 0.5, width: inner.width + 1, height: inner.height + 1)
        }
        rlPushMatrix()
        rlScalef(1 / scale.factor, 1 / scale.factor, 1)
        DrawRectangleRoundedLinesEx(inner, roundness, cornerSegments, thickness, color)
        rlPopMatrix()
    }

    /// Draws a line one unit thick.
    static func line(_ start: Vector2, _ end: Vector2, _ color: Color) {
        // raylib's plain lines are one pixel thick whatever the scale.
        guard InterfaceScale.current.factor != 1 else {
            DrawLineV(start, end, color)
            return
        }
        if start.x == end.x || start.y == end.y {
            strip(
                Rectangle(
                    x: min(start.x, end.x),
                    y: min(start.y, end.y),
                    width: max(1, abs(end.x - start.x)),
                    height: max(1, abs(end.y - start.y))
                ),
                color
            )
        } else {
            DrawLineEx(start, end, 1, color)
        }
    }

    /// Draws part of a texture.
    ///
    /// - Parameters:
    ///   - texture: The texture.
    ///   - source: The part of it to draw, in its own pixels.
    ///   - bounds: Where it goes.
    ///   - tint: The color it's multiplied by.
    static func picture(_ texture: Texture2D, _ source: Rectangle, in bounds: Rectangle, tint: Color = .white) {
        let scale = InterfaceScale.current
        DrawTexturePro(texture, scale.source(source, drawnIn: bounds), scale.onPixels(bounds), .zero, 0, tint)
    }
}

extension InterfaceScale {
    /// `bounds` moved to the nearest whole pixels, still in the interface's units.
    func onPixels(_ bounds: Rectangle) -> Rectangle {
        units(over: pixels(under: bounds))
    }

    /// The nearest thickness to `width` that's whole pixels, and at least one, in the interface's units.
    func lineWidth(_ width: Float) -> Float {
        factor == 1 ? width : max(1, (width * factor).rounded()) / factor
    }

    /// Where ``Shape/strip(_:_:keepsFarSide:)`` draws.
    func strip(_ bounds: Rectangle, keepsFarSide: Bool) -> Rectangle {
        guard factor != 1 else {
            return bounds
        }
        var strip = onPixels(bounds)
        if bounds.width < bounds.height {
            let right = strip.x + strip.width
            strip.width = lineWidth(bounds.width)
            strip.x = keepsFarSide ? right - strip.width : strip.x
        } else {
            let bottom = strip.y + strip.height
            strip.height = lineWidth(bounds.height)
            strip.y = keepsFarSide ? bottom - strip.height : strip.y
        }
        return strip
    }

    /// The part of a texture to draw in `bounds`, drawn in a little when it's enlarged. A smoothed texture
    /// would otherwise mix in what's beside the part, such as a button's next state.
    func source(_ source: Rectangle, drawnIn bounds: Rectangle) -> Rectangle {
        guard factor != 1, source.width > 0, source.height > 0 else {
            return source
        }
        // Puts the middle of the first pixel drawn on the middle of the texture's.
        func inset(_ size: Float, _ drawn: Float) -> Float {
            let enlarged = drawn * factor / size
            return enlarged > 1 ? 0.5 - (0.5 / enlarged) : 0
        }
        let (x, y) = (inset(source.width, bounds.width), inset(source.height, bounds.height))
        return Rectangle(x: source.x + x, y: source.y + y, width: source.width - (x * 2), height: source.height - (y * 2))
    }

    /// A rectangle of the screen's pixels in the interface's units.
    func units(over pixels: Rectangle) -> Rectangle {
        Rectangle(x: pixels.x / factor, y: pixels.y / factor, width: pixels.width / factor, height: pixels.height / factor)
    }
}
