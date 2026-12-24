import Raylib

/// Draws the whole interface larger, for people who can't read small text and for dense screens.
///
/// Documents, positions, and sizes keep their own units. Wrap everything that updates, opens, or draws
/// the interface in ``apply(_:)``, and leave the game's world out of it:
///
/// ```swift
/// let scale = InterfaceScale(1.25)
///
/// scale.apply { windows.update() }
/// // The world, at its own size.
/// scale.apply { windows.draw() }
/// ```
///
/// What a game draws in a region or a button's face grows with the rest. In there, use ``pointer`` and
/// ``screenSize`` in place of raylib's `GetMousePosition`, `GetScreenWidth`, and `GetScreenHeight`, which
/// know nothing of the scale.
///
/// raylib's cameras and render textures end the scale, and Hudini puts it back when the region or face
/// returns. Until then, wrap what's still to be drawn in the interface's units in ``apply(_:)`` again,
/// such as a texture just drawn to.
public struct InterfaceScale: Sendable, Equatable {
    /// The interface at its own size.
    public static let normal = InterfaceScale(1)
    /// The factors a scale can have.
    public static let range: ClosedRange<Float> = 1...3

    /// How many of the screen's pixels one of the interface's units covers, across and down.
    public let factor: Float

    /// Creates a scale, such as 1.25 for 125%.
    ///
    /// - Parameter factor: The scale's factor. One outside ``range`` becomes the nearest in it, and one
    ///   that isn't a number becomes 1.
    public init(_ factor: Float) {
        self.factor = factor.isNaN ? 1 : min(max(factor, Self.range.lowerBound), Self.range.upperBound)
    }

    /// The screen's size in the interface's units, for placing what belongs to the interface.
    @MainActor
    public var screenSize: Vector2 {
        Vector2(x: Float(GetScreenWidth()) / factor, y: Float(GetScreenHeight()) / factor)
    }

    /// The whole screen, in the interface's units.
    @MainActor
    var screenBounds: Rectangle {
        let size = screenSize
        return Rectangle(x: 0, y: 0, width: size.x, height: size.y)
    }

    /// Where the pointer is, in the interface's units.
    @MainActor
    public var pointer: Vector2 {
        GetMousePosition() / factor
    }

    /// Whether the screen has room for this much interface at this scale.
    ///
    /// A larger interface has less room, and a window too big for the screen can have buttons nobody can
    /// reach. Offer the sizes that fit, and ask again when the screen changes size:
    ///
    /// ```swift
    /// // The status bar's least width, and the tallest window above it.
    /// let room = Vector2(x: 640, y: 420)
    /// let sizes = [1, 1.25, 1.5, 2].map { InterfaceScale($0) }
    /// let scale = sizes.last { $0.factor <= chosen.factor && $0.fits(room) } ?? .normal
    /// ```
    ///
    /// - Parameter room: The least the interface can do with, in its own units.
    /// - Returns: Whether the screen is at least that large, both across and down.
    @MainActor
    public func fits(_ room: Vector2) -> Bool {
        fits(room, onScreen: Self.normal.screenSize)
    }

    // Compared in pixels, where 1280 at 125% is exactly 1600.
    func fits(_ room: Vector2, onScreen screen: Vector2) -> Bool {
        room.x * factor <= screen.x && room.y * factor <= screen.y
    }

    /// The screen's pixels under a rectangle of the interface.
    ///
    /// raylib's `BeginScissorMode` takes these, and so does drawing inside its `BeginMode2D`, where
    /// there's no scale.
    ///
    /// - Parameter bounds: A rectangle in the interface's units, such as a region's.
    /// - Returns: The same rectangle in pixels, with its edges on whole ones. At a factor of 1, it's
    ///   `bounds` unchanged.
    public func pixels(under bounds: Rectangle) -> Rectangle {
        guard factor != 1 else {
            return bounds
        }
        let left = (bounds.x * factor).rounded()
        let top = (bounds.y * factor).rounded()
        return Rectangle(
            x: left,
            y: top,
            width: ((bounds.x + bounds.width) * factor).rounded() - left,
            height: ((bounds.y + bounds.height) * factor).rounded() - top
        )
    }

    /// Runs `body` with the interface at this scale.
    ///
    /// One inside another doesn't multiply: the inner one's scale is used until it returns.
    ///
    /// - Parameter body: Updates, opens, or draws interface.
    /// - Returns: What `body` returns.
    @MainActor
    public func apply<Result>(_ body: () throws -> Result) rethrows -> Result {
        let outer = Self.current
        let outerDrawing = Self.drawing
        // Without a window, there's nothing to draw on.
        let found = IsWindowReady() ? rlGetMatrixModelview() : nil
        if let found {
            // What's inside another scale starts again from what that one started from.
            let base = outerDrawing.flatMap { Self.isSame($0.scaled, found) ? $0.base : nil } ?? found
            let scaled = MatrixMultiply(MatrixScale(factor, factor, 1), base)
            Self.drawing = Drawing(base: base, scaled: scaled)
            Self.draw(with: scaled)
        }
        Self.current = self
        defer {
            Self.current = outer
            Self.drawing = outerDrawing
            if let found {
                Self.draw(with: found)
            }
        }
        return try body()
    }

    // MARK: In force

    // How raylib was drawing when a scale was applied, and how it draws since.
    private struct Drawing {
        let base: Matrix
        let scaled: Matrix
    }

    /// The scale in force, which Hudini's own drawing and input go by.
    @MainActor
    private(set) static var current = InterfaceScale.normal
    @MainActor
    private static var drawing: Drawing?

    /// Puts the scale back after a game's own drawing, where a camera or a render texture ends it.
    @MainActor
    static func restore() {
        if let drawing {
            draw(with: drawing.scaled)
        }
    }

    // raylib draws in batches, so what's waiting goes out before the change.
    @MainActor
    private static func draw(with matrix: Matrix) {
        guard !isSame(rlGetMatrixModelview(), matrix) else {
            return
        }
        rlDrawRenderBatchActive()
        rlSetMatrixModelview(matrix)
    }

    // Only what a flat drawing's scale and position are made of.
    private static func isSame(_ first: Matrix, _ second: Matrix) -> Bool {
        first.m0 == second.m0 && first.m1 == second.m1 && first.m4 == second.m4 && first.m5 == second.m5
            && first.m12 == second.m12 && first.m13 == second.m13
    }
}
