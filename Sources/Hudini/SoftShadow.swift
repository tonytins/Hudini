import Foundation
import Raylib

/// A shadow with soft edges, lit from above: most of it falls below what casts it, a little shows at the
/// sides, and next to none above.
///
/// Its color's alpha is how dark it is at its middle, which what casts it covers.
struct SoftShadow {
    /// How far its edge takes to fade, as a blur's standard deviation.
    let blur: Float
    /// How far below what casts it the shadow sits.
    let drop: Float
    /// How much smaller than what casts it the shadow is on each side, which keeps the sides light.
    let inset: Float
    /// How much of the color's alpha it takes.
    var strength: Float = 1

    /// The window in front, which floats highest.
    static let frontWindow = SoftShadow(blur: 10, drop: 12, inset: 5)
    /// A window behind it.
    static let backWindow = SoftShadow(blur: 6, drop: 6, inset: 3, strength: 0.55)
    /// An open menu or popup.
    static let menu = SoftShadow(blur: 6, drop: 6, inset: 3)

    // How many bands the fade is drawn in. Each blends into the next, so more wouldn't show.
    private static let bandCount = 14
    // How far the fade runs each side of the shadow's edge, in blurs. Past this it's under 1 in 255.
    private static let reach: Float = 2.5
    private static let cornerSegments = 8

    /// How dark the shadow is, from 0 to 1, at a distance outside its edge, or inside it when negative.
    func darkness(at distance: Float) -> Float {
        strength * 0.5 * Float(erfc(Double(distance / (blur * Float(2).squareRoot()))))
    }

    /// Draws the shadow of something with rounded corners. Draw what casts it over the top.
    ///
    /// - Parameters:
    ///   - bounds: What casts the shadow.
    ///   - color: The shadow's color. A see-through one draws nothing.
    ///   - cornerRadius: The radius of what casts it.
    @MainActor
    func draw(under bounds: Rectangle, _ color: Color, cornerRadius: Float) {
        guard color.a > 0, bounds.width > 0, bounds.height > 0 else {
            return
        }
        let inset = min(inset, min(bounds.width, bounds.height) / 2)
        let edge = Rectangle(
            x: bounds.x + inset,
            y: bounds.y + inset + drop,
            width: bounds.width - (inset * 2),
            height: bounds.height - (inset * 2)
        )
        // Something small has less middle than the fade is wide, so the fade starts at its center.
        let halfSize = min(edge.width, edge.height) / 2
        let start = -min(blur * Self.reach, halfSize)
        let end = blur * Self.reach
        // A blur rounds corners off as well as softening them.
        let radius = min(max(cornerRadius, blur * 1.5), halfSize)

        func outline(_ distance: Float) -> [Vector2] {
            Self.outline(of: edge, grownBy: distance, radius: radius + distance)
        }
        func shade(_ distance: Float) -> Color {
            var shade = color
            shade.a = UInt8(clamping: Int((Float(color.a) * darkness(at: distance)).rounded()))
            return shade
        }
        var inner = outline(start)
        var innerShade = shade(start)
        Self.fill(inner, around: Vector2(x: edge.x + (edge.width / 2), y: edge.y + (edge.height / 2)), innerShade)
        for band in 1...Self.bandCount {
            let distance = start + ((end - start) * Float(band) / Float(Self.bandCount))
            let outer = outline(distance), outerShade = band == Self.bandCount ? Fade(color, 0) : shade(distance)
            Self.fillBand(from: inner, innerShade, to: outer, outerShade)
            (inner, innerShade) = (outer, outerShade)
        }
    }

    // The points around a rounded rectangle, counterclockwise on screen from its top right corner. Every
    // outline has as many, in the same order, so two of them make a band.
    static func outline(of edge: Rectangle, grownBy distance: Float, radius: Float) -> [Vector2] {
        let left = edge.x - distance, right = edge.x + edge.width + distance
        let top = edge.y - distance, bottom = edge.y + edge.height + distance
        let radius = max(0, radius)
        let centers = [
            Vector2(x: right - radius, y: top + radius), Vector2(x: left + radius, y: top + radius),
            Vector2(x: left + radius, y: bottom - radius), Vector2(x: right - radius, y: bottom - radius),
        ]
        return zip(centers, cornerDirections).flatMap { center, directions in
            directions.map { Vector2(x: center.x + ($0.x * radius), y: center.y + ($0.y * radius)) }
        }
    }

    private static let cornerDirections: [[Vector2]] = (0..<4).map { corner in
        (0...cornerSegments).map { step in
            let angle = (Float(corner) + (Float(step) / Float(cornerSegments))) * .pi / 2
            return Vector2(x: cos(angle), y: -sin(angle))
        }
    }

    @MainActor
    private static func fill(_ points: [Vector2], around center: Vector2, _ color: Color) {
        rlCheckRenderBatchLimit(Int32(points.count * 3))
        rlBegin(RL_TRIANGLES)
        for index in points.indices {
            vertex(center, color)
            vertex(points[index], color)
            vertex(points[(index + 1) % points.count], color)
        }
        rlEnd()
    }

    @MainActor
    private static func fillBand(from inner: [Vector2], _ innerColor: Color, to outer: [Vector2], _ outerColor: Color) {
        rlCheckRenderBatchLimit(Int32(inner.count * 6))
        rlBegin(RL_TRIANGLES)
        for index in inner.indices {
            let next = (index + 1) % inner.count
            vertex(inner[index], innerColor)
            vertex(outer[index], outerColor)
            vertex(outer[next], outerColor)
            vertex(inner[index], innerColor)
            vertex(outer[next], outerColor)
            vertex(inner[next], innerColor)
        }
        rlEnd()
    }

    @MainActor
    private static func vertex(_ point: Vector2, _ color: Color) {
        rlColor4ub(color.r, color.g, color.b, color.a)
        rlVertex2f(point.x, point.y)
    }
}
