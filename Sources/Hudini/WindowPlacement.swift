import Foundation
import Raylib

/// Stores a window's position and keeps its title bar within reach in the work area.
@MainActor
final class WindowPlacement {
    /// How much of the title bar stays showing when a window is dragged past the area's left or
    /// right side, as VentureOS keeps it, so it can be grabbed again.
    static let reachableWidth: Float = 40

    private let titleHeight: Int

    /// Where the window may go, or `nil` for the whole screen.
    var area: Rectangle?

    /// Whether all of the window stays in the area, rather than only its title bar.
    var staysInside = false

    private var position: Vector2? = nil

    private var grab: Vector2 = Vector2()

    // The scale and the area the window was last placed in.
    private var home: (factor: Float, area: Rectangle)?

    /// Creates a placement for a window whose title bar is the given height.
    init(titleBarHeight: Int) {
        precondition(titleBarHeight > 0, "titleBarHeight must be positive")
        titleHeight = titleBarHeight
    }

    /// Whether the user is dragging the window.
    private(set) var isDragging: Bool = false

    /// Returns the window's current bounds, using `initialOrigin` until it is moved.
    func bounds(size: Vector2, initialOrigin: Vector2) -> Rectangle {
        let position = keep(position ?? initialOrigin, size, in: currentArea)
        return Rectangle(x: position.x, y: position.y, width: size.x, height: size.y)
    }

    /// Starts a drag when `point` lands on the title bar.
    func beginDragging(at point: Vector2, within bounds: Rectangle) -> Bool {
        var titleBounds = bounds
        titleBounds.height = min(Float(titleHeight), bounds.height)
        guard CheckCollisionPointRec(point, titleBounds) else {
            return false
        }
        startDragging(from: point, within: bounds)
        return true
    }

    /// Starts a drag from `point`, wherever it is.
    func startDragging(from point: Vector2, within bounds: Rectangle) {
        position = Vector2(x: bounds.x, y: bounds.y)
        grab = point - Vector2(x: bounds.x, y: bounds.y)
        isDragging = true
    }

    /// Moves the window while the pointer button is held.
    func drag(to point: Vector2, isHeld: Bool, windowSize: Vector2) {
        guard isDragging else {
            return
        }
        position = keep(point - grab, windowSize, in: currentArea)
        isDragging = isHeld
    }

    /// Moves the window to the middle of the area, or to its top left when it's too big for it. It ends any drag.
    func center(size: Vector2) {
        let area = currentArea
        isDragging = false
        position = Vector2(
            x: (area.x + max(0, (area.width - size.x) / 2)).rounded(.down),
            y: (area.y + max(0, (area.height - size.y) / 2)).rounded(.down)
        )
    }

    /// Moves the window along when the interface's scale has changed since the last call, so it keeps its
    /// place in the area rather than ending up past its edge. One that hung past an edge still does.
    ///
    /// - Parameters:
    ///   - size: The window's size.
    ///   - initialOrigin: Where it is until it's moved.
    func followScale(size: Vector2, initialOrigin: Vector2) {
        let now = (factor: InterfaceScale.current.factor, area: currentArea)
        defer {
            home = now
        }
        guard let home, home.factor != now.factor, !isDragging else {
            return
        }
        let old = keep(position ?? initialOrigin, size, in: home.area)
        let x = Self.shifted(old.x, size: size.x, from: (home.area.x, home.area.width), to: (now.area.x, now.area.width))
        let y = Self.shifted(old.y, size: size.y, from: (home.area.y, home.area.height), to: (now.area.y, now.area.height))
        // Rounding at a larger scale would add up, as the room there is smaller: trying each size and
        // going back would leave the window somewhere else.
        position = now.factor == 1 ? Vector2(x: x.rounded(), y: y.rounded()) : Vector2(x: x, y: y)
    }

    /// Where a window goes along one axis when the area it's in changes size.
    ///
    /// One that was wholly inside keeps its share of the room around it, so one in the middle stays there
    /// and one against an edge stays against it. One that no longer fits starts at the area's start. One
    /// hanging past an edge shows as much of itself as it did.
    static func shifted(
        _ position: Float,
        size: Float,
        from old: (start: Float, length: Float),
        to new: (start: Float, length: Float)
    ) -> Float {
        let offset = position - old.start
        let room = old.length - size
        guard room > 0, offset >= 0 else {
            return new.start + offset
        }
        guard offset <= room else {
            return new.start + new.length - (old.length - offset)
        }
        return new.start + offset / room * max(0, new.length - size)
    }

    /// The area the window is kept in: `area`, or the screen without one.
    var currentArea: Rectangle {
        area ?? InterfaceScale.current.screenBounds
    }

    // The title bar stays inside the area, top to bottom, with at least `reachableWidth` of it
    // showing across, so the rest of the window may hang past the sides and the bottom. An area
    // too small for that pins the window to its top-left corner, as does one too small for all of a
    // window that stays inside.
    private func keep(_ position: Vector2, _ size: Vector2, in area: Rectangle) -> Vector2 {
        if staysInside {
            return Vector2(
                x: max(area.x, min(position.x, area.x + area.width - size.x)),
                y: max(area.y, min(position.y, area.y + area.height - size.y))
            )
        }
        let reach = min(Self.reachableWidth, size.x)
        let left = area.x + reach - size.x
        let right = max(area.x, area.x + area.width - reach)
        let bottom = max(area.y, area.y + area.height - Float(titleHeight))
        return Vector2(
            x: min(max(position.x, left), right),
            y: min(max(position.y, area.y), bottom)
        )
    }
}
