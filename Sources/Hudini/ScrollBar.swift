import Raylib

/// The scroll bar a ``TextList`` or ``TextArea`` draws down its right edge once its lines don't all
/// fit, so a game never has to place a control beside one to scroll it.
///
/// Without an appearance's `<ScrollBar>` it's slim: a thumb on a faint track, in 10 pixels taken from
/// the content while it shows, and no arrows. With one it's VentureOS's classic bar, 15 pixels wide
/// unless the appearance says, with an up arrow at its top, a down arrow at its bottom, and a thumb
/// between them. The appearance can give images for any of its parts; a part without one is drawn from
/// the theme. Its `slider` instead names one
/// image packed as The Sims Online packs its scroll bar, and then every part is drawn at its own
/// size (`docs/design/2026-11-26-packed-scroll-bar.md`). An arrow scrolls a line and
/// the track a page, both repeating while held, and the thumb drags. A press on the bar belongs to
/// the bar alone, so it never selects a row or moves focus.
@MainActor
struct ScrollBar {
    /// The classic bar's width, and how tall its arrows are: Aqua's 15 pixels.
    static let defaultWidth: Float = Appearance.defaultScrollBarWidth

    /// The slim bar's width, and how wide its thumb and track are drawn in the middle of it.
    static let slimWidth: Float = 10
    static let slimThickness: Float = 6

    static let minimumThumbLength: Float = 18

    /// Seconds an arrow or the track is held before it repeats, and between repeats.
    static let repeatDelay: Double = 0.35
    static let repeatInterval: Double = 0.05

    /// Where the content is scrolled to, in lines: the first line shown, the most `first` can be,
    /// and how many lines show at once.
    struct Position: Equatable {
        var first: Int
        var last: Int
        var shown: Int
        /// How far an arrow goes: one line, or its height for content placed by the pixel.
        var line = 1
    }

    enum Part: Equatable {
        case up, down, pageUp, pageDown, thumb
    }

    /// The bar's parts on the screen.
    struct Geometry: Equatable {
        var bar: Rectangle
        var up: Rectangle
        var down: Rectangle
        var track: Rectangle
        var thumb: Rectangle
    }

    /// The images a bar draws with, from an appearance. A part left out is drawn from the theme.
    @MainActor
    struct Art {
        /// A loaded image and how it's sliced.
        struct Image {
            var texture: Texture2D
            var resource: UIScript.ImageResource
        }

        var up: Image?
        var down: Image?
        var thumb: Image?
        var track: Image?

        /// Pixels at the thumb image's top and bottom that keep their size while its middle
        /// stretches.
        var thumbCap: Float = 0

        /// Whether the appearance named a packed `slider`, so every part is drawn at its own size.
        /// It stays set when the slider's image couldn't be loaded, and the classic track and
        /// thumb take its place.
        var isPacked = false

        /// The packed image: the track in its top three-quarters, the thumb in its bottom quarter.
        var slider: Image?

        /// The bar's width with packed art: as wide as its widest part, the slider image or one
        /// state of an arrow. A slider that couldn't be loaded counts as the classic bar's width.
        var packedWidth: Float {
            let slider = slider.map { Float($0.texture.width) } ?? ScrollBar.defaultWidth
            let arrows = [up, down].compactMap { $0 }.map { ScrollBar.stateSize(of: $0).x }
            return ([slider] + arrows).max() ?? slider
        }
    }

    /// How wide the bar is, and how tall a classic bar's arrows are.
    var width: Float = slimWidth

    /// The classic bar's images, or `nil` for the slim bar.
    var art: Art?

    // An arrow or the track held down, and when it next repeats.
    private var hold: (part: Part, next: Double)?
    // Where the thumb was grabbed, from its top, while it's dragged.
    private var grab: Float?

    /// Whether a press on the bar is still held, so the pointer is the bar's until it's let go.
    var isHeld: Bool {
        hold != nil || grab != nil
    }

    /// Places the bar inside a control's one-pixel outline, or returns `nil` when everything fits
    /// and there is no bar.
    func geometry(in bounds: Rectangle, position: Position) -> Geometry? {
        guard position.last > 0 else {
            return nil
        }
        let bar = Rectangle(
            x: bounds.x + bounds.width - 1 - width,
            y: bounds.y + 1,
            width: width,
            height: max(0, bounds.height - 2)
        )
        if let art, art.isPacked {
            return packedGeometry(bar: bar, art: art, position: position)
        }
        let arrow = art == nil ? 0 : min(width, (bar.height / 3).rounded(.down))
        let up = Rectangle(x: bar.x, y: bar.y, width: bar.width, height: arrow)
        let down = Rectangle(x: bar.x, y: bar.y + bar.height - arrow, width: bar.width, height: arrow)
        let track = Rectangle(x: bar.x, y: bar.y + arrow, width: bar.width, height: max(0, bar.height - (2 * arrow)))

        let length = Self.classicThumbLength(track: track, position: position)
        let thumb = Rectangle(
            x: track.x,
            y: Self.thumbY(length: length, track: track, position: position),
            width: track.width,
            height: length
        )
        return Geometry(bar: bar, up: up, down: down, track: track, thumb: thumb)
    }

    // Packed art: each part at its own size, centered across the bar, the arrows at its ends and
    // the track between them. The thumb keeps its size and only moves.
    private func packedGeometry(bar: Rectangle, art: Art, position: Position) -> Geometry {
        let tallestArrow = (bar.height / 3).rounded(.down)
        func centered(_ width: Float) -> Float {
            bar.x + ((bar.width - width) / 2).rounded(.down)
        }
        func arrow(_ image: Art.Image?, atTop: Bool) -> Rectangle {
            // A classic arrow spans the bar, as tall as the classic bar is wide.
            let size = image.map(Self.stateSize(of:)) ?? Vector2(x: bar.width, y: Self.defaultWidth)
            let width = min(size.x, bar.width)
            let height = min(size.y, tallestArrow)
            return Rectangle(x: centered(width), y: atTop ? bar.y : bar.y + bar.height - height, width: width, height: height)
        }
        let up = arrow(art.up, atTop: true)
        let down = arrow(art.down, atTop: false)

        let trackWidth = min(art.slider.map { Float($0.texture.width) } ?? Self.defaultWidth, bar.width)
        let trackTop = up.y + up.height
        let track = Rectangle(x: centered(trackWidth), y: trackTop, width: trackWidth, height: max(0, down.y - trackTop))

        let thumbWidth: Float
        let length: Float
        if let slider = art.slider {
            let source = Self.packedSources(of: slider).thumb
            thumbWidth = min(source.width, track.width)
            // A track shorter than the thumb shrinks it to fit.
            length = min(source.height, track.height)
        } else {
            thumbWidth = track.width
            length = Self.classicThumbLength(track: track, position: position)
        }
        let thumb = Rectangle(
            x: centered(thumbWidth),
            y: Self.thumbY(length: length, track: track, position: position),
            width: thumbWidth,
            height: length
        )
        return Geometry(bar: bar, up: up, down: down, track: track, thumb: thumb)
    }

    // The classic thumb's length: the share of the content that shows, at least 18 pixels.
    private static func classicThumbLength(track: Rectangle, position: Position) -> Float {
        let shown = Float(max(1, position.shown))
        return min(
            track.height,
            max(min(minimumThumbLength, track.height), (track.height * shown / (Float(position.last) + shown)).rounded(.down))
        )
    }

    // Where a thumb of `length` sits down the track, by how far the content is scrolled.
    private static func thumbY(length: Float, track: Rectangle, position: Position) -> Float {
        let fraction = Float(min(max(position.first, 0), position.last)) / Float(max(1, position.last))
        return (track.y + ((track.height - length) * fraction)).rounded(.down)
    }

    /// The size of one state of an image: its width divided by its states, by its height.
    static func stateSize(of image: Art.Image) -> Vector2 {
        let source = source(of: image, state: .normal)
        return Vector2(x: source.width, y: source.height)
    }

    /// Where a packed slider image keeps its track and thumb: the track in its top three-quarters
    /// and the thumb in its bottom quarter, whose height is rounded down.
    static func packedSources(of image: Art.Image) -> (track: Rectangle, thumb: Rectangle) {
        let width = Float(image.texture.width)
        let height = Float(image.texture.height)
        let thumb = (height / 4).rounded(.down)
        return (
            Rectangle(x: 0, y: 0, width: width, height: height - thumb),
            Rectangle(x: 0, y: height - thumb, width: width, height: thumb)
        )
    }

    /// A packed track's caps: a third of its height, rounded down, at each end.
    static func trackCap(of source: Rectangle) -> Float {
        (source.height / 3).rounded(.down)
    }

    /// The part of the bar at `point`, or `nil` when the point is off the bar.
    static func part(at point: Vector2, in geometry: Geometry) -> Part? {
        guard CheckCollisionPointRec(point, geometry.bar) else {
            return nil
        }
        if CheckCollisionPointRec(point, geometry.up) {
            return .up
        }
        if CheckCollisionPointRec(point, geometry.down) {
            return .down
        }
        if CheckCollisionPointRec(point, geometry.thumb) {
            return .thumb
        }
        return point.y < geometry.thumb.y ? .pageUp : .pageDown
    }

    /// Handles one frame of the pointer for a control placed at `bounds`.
    ///
    /// Returns whether the pointer is the bar's this frame, so the control leaves it alone, and the
    /// first line the content should now show, or `nil` to leave it where it is.
    mutating func update(
        pointer: Vector2,
        isPressed: Bool,
        isDown: Bool,
        time: Double,
        in bounds: Rectangle,
        position: Position
    ) -> (tookPointer: Bool, first: Int?) {
        guard isDown, let geometry = geometry(in: bounds, position: position) else {
            hold = nil
            grab = nil
            return (false, nil)
        }
        if isPressed {
            hold = nil
            grab = nil
            guard let part = Self.part(at: pointer, in: geometry) else {
                return (false, nil)
            }
            if part == .thumb {
                grab = pointer.y - geometry.thumb.y
                return (true, nil)
            }
            hold = (part, time + Self.repeatDelay)
            return (true, Self.step(part, from: position))
        }
        if let grab {
            let travel = max(1, geometry.track.height - geometry.thumb.height)
            let fraction = min(max((pointer.y - grab - geometry.track.y) / travel, 0), 1)
            return (true, Int((fraction * Float(position.last)).rounded()))
        }
        if let hold {
            guard time >= hold.next else {
                return (true, nil)
            }
            self.hold = (hold.part, time + Self.repeatInterval)
            // The track pages toward the pointer and stops once the thumb reaches it, as Aqua's does.
            guard Self.part(at: pointer, in: geometry) == hold.part else {
                return (true, nil)
            }
            return (true, Self.step(hold.part, from: position))
        }
        return (false, nil)
    }

    /// The first line after an arrow or the track scrolls once: a line, or a page less one line.
    static func step(_ part: Part, from position: Position) -> Int {
        let page = max(1, position.shown - position.line)
        let change = switch part {
        case .up: -position.line
        case .down: position.line
        case .pageUp: -page
        case .pageDown: page
        case .thumb: 0
        }
        return min(max(position.first + change, 0), position.last)
    }

    /// The state an arrow's image shows: disabled at its end, pressed while held, hovered under
    /// the pointer, and otherwise normal.
    func arrowState(_ part: Part, in box: Rectangle, position: Position, pointer: Vector2, isDown: Bool) -> UIScript.ButtonState {
        let atEnd = part == .up ? position.first <= 0 : position.first >= position.last
        if atEnd {
            return .disabled
        }
        if isDown, hold?.part == part {
            return .pressed
        }
        return CheckCollisionPointRec(pointer, box) ? .hovered : .normal
    }

    /// Draws the slim bar, or the classic one, with art for the parts that have it.
    ///
    /// - Parameters:
    ///   - geometry: Where its parts are.
    ///   - position: Where the content is scrolled to.
    ///   - theme: The colors for the parts with no art.
    ///   - pointer: Where the pointer is, for the arrow it lights up.
    func draw(_ geometry: Geometry, position: Position, theme: InterfaceTheme, pointer: Vector2 = UIView.drawingPointer) {
        guard art != nil else {
            drawSlim(geometry, theme: theme, pointer: pointer)
            return
        }
        let isDown = IsMouseButtonDown(MouseButton.left)

        let packed = art?.isPacked == true ? art?.slider.map { ($0, Self.packedSources(of: $0)) } : nil
        if let (slider, sources) = packed {
            for (from, to) in Self.slices(source: sources.track, box: geometry.track, cap: Self.trackCap(of: sources.track)) {
                Self.drawImage(slider, in: to, source: from)
            }
        } else if let track = art?.track {
            Self.drawImage(track, in: geometry.track, source: Self.source(of: track, state: .normal))
        } else {
            let bar = geometry.bar
            let whole = Rectangle(
                x: bar.x.rounded(.towardZero),
                y: bar.y.rounded(.towardZero),
                width: bar.width.rounded(.towardZero),
                height: bar.height.rounded(.towardZero)
            )
            let top = Self.blend(theme.inputBackground, theme.border, 0.35)
            let bottom = Self.blend(theme.inputBackground, theme.border, 0.15)
            DrawRectangleGradientEx(InterfaceScale.current.onPixels(whole), top, bottom, bottom, top)
            Shape.strip(Rectangle(x: bar.x, y: bar.y, width: 1, height: bar.height), theme.border)
        }

        for (part, box, image) in [(Part.up, geometry.up, art?.up), (.down, geometry.down, art?.down)] {
            if let image {
                let state = arrowState(part, in: box, position: position, pointer: pointer, isDown: isDown)
                Self.drawImage(image, in: box, source: Self.source(of: image, state: state))
            } else {
                Self.drawArrow(in: box, pointsUp: part == .up, theme: theme)
            }
        }

        if let (slider, sources) = packed {
            Self.drawImage(slider, in: geometry.thumb, source: sources.thumb)
        } else if let thumb = art?.thumb {
            Self.drawThumb(thumb, in: geometry.thumb, cap: art?.thumbCap ?? 0)
        } else {
            Self.drawClassicThumb(in: geometry.thumb, theme: theme)
        }
    }

    // A thumb in the quieter text color, so what's scrolled stands out more than the bar, and in the accent
    // while it's dragged or under the pointer.
    private func drawSlim(_ geometry: Geometry, theme: InterfaceTheme, pointer: Vector2) {
        func pill(_ box: Rectangle, _ color: Color) {
            let pill = Rectangle(
                x: box.x + ((box.width - Self.slimThickness) / 2),
                y: box.y + 2,
                width: Self.slimThickness,
                height: box.height - 4
            )
            guard pill.height > 0 else {
                return
            }
            DrawRectangleRounded(InterfaceScale.current.onPixels(pill), 1, Shape.cornerSegments, color)
        }
        pill(geometry.track, Fade(theme.border, 0.4))
        let isLit = grab != nil || CheckCollisionPointRec(pointer, geometry.thumb)
        pill(geometry.thumb, isLit ? theme.accent : theme.secondaryText)
    }

    // The part of an image a state shows: one slice of a multi-state image, or all of it.
    private static func source(of image: Art.Image, state: UIScript.ButtonState) -> Rectangle {
        image.resource.sourceRectangle(
            for: state,
            textureWidth: Float(image.texture.width),
            textureHeight: Float(image.texture.height)
        )
    }

    private static func drawImage(_ image: Art.Image, in box: Rectangle, source: Rectangle) {
        guard box.width > 0, box.height > 0 else {
            return
        }
        Shape.picture(image.texture, source, in: box)
    }

    /// Draws a thumb image in three slices: its top and bottom `cap` pixels keep their height and
    /// its middle stretches. A thumb too short for both caps shrinks them evenly.
    static func drawThumb(_ image: Art.Image, in box: Rectangle, cap: Float) {
        let source = source(of: image, state: .normal)
        for (from, to) in slices(source: source, box: box, cap: cap) {
            drawImage(image, in: to, source: from)
        }
    }

    /// An image's three slices, its `cap`-pixel top and bottom and its stretched middle, as pairs of
    /// where they come from in the image and where they're drawn. A thumb and a packed track use it.
    static func slices(source: Rectangle, box: Rectangle, cap: Float) -> [(from: Rectangle, to: Rectangle)] {
        let sourceCap = min(max(cap, 0), source.height / 2)
        guard sourceCap > 0 else {
            return [(source, box)]
        }
        let drawnCap = min(sourceCap, box.height / 2)
        let middleSource = source.height - (2 * sourceCap)
        let middleDrawn = box.height - (2 * drawnCap)
        var slices: [(Rectangle, Rectangle)] = [
            (
                Rectangle(x: source.x, y: source.y, width: source.width, height: sourceCap),
                Rectangle(x: box.x, y: box.y, width: box.width, height: drawnCap)
            ),
        ]
        if middleSource > 0, middleDrawn > 0 {
            slices.append((
                Rectangle(x: source.x, y: source.y + sourceCap, width: source.width, height: middleSource),
                Rectangle(x: box.x, y: box.y + drawnCap, width: box.width, height: middleDrawn)
            ))
        }
        slices.append((
            Rectangle(x: source.x, y: source.y + source.height - sourceCap, width: source.width, height: sourceCap),
            Rectangle(x: box.x, y: box.y + box.height - drawnCap, width: box.width, height: drawnCap)
        ))
        return slices
    }

    // The classic thumb: a glossy pill in the accent.
    private static func drawClassicThumb(in box: Rectangle, theme: InterfaceTheme) {
        let thumb = Rectangle(
            x: box.x + 3,
            y: box.y + 1,
            width: box.width - 5,
            height: max(0, box.height - 2)
        )
        guard thumb.width > 0, thumb.height > 0 else {
            return
        }
        let white = Color(r: 255, g: 255, b: 255, a: 255)
        DrawRectangleRounded(thumb, 1, 8, blend(theme.accent, white, 0.2))
        // The gloss: a bright stripe down the thumb's left, short of its rounded ends.
        if thumb.height > thumb.width + 2 {
            Shape.strip(
                Rectangle(x: thumb.x + 2, y: thumb.y + (thumb.width / 2), width: 2, height: thumb.height - thumb.width),
                blend(theme.accent, white, 0.6)
            )
        }
    }

    // An arrow's box, a line between it and the track, and a small triangle in it.
    private static func drawArrow(in box: Rectangle, pointsUp: Bool, theme: InterfaceTheme) {
        guard box.height >= 4 else {
            return
        }
        let x = box.x.rounded(.towardZero), y = box.y.rounded(.towardZero)
        let width = box.width.rounded(.towardZero), height = box.height.rounded(.towardZero)
        Shape.fill(Rectangle(x: x + 1, y: y, width: width - 1, height: height), blend(theme.inputBackground, theme.border, 0.1))
        Shape.strip(Rectangle(x: x + 1, y: pointsUp ? y + height - 1 : y, width: width - 1, height: 1), theme.border, keepsFarSide: pointsUp)

        // Four rows, one to seven units wide, centered.
        let rows = 4
        let middle = x + 1 + ((width - 1) / 2).rounded(.towardZero)
        let top = y + ((height - Float(rows)) / 2).rounded(.towardZero)
        for row in 0..<rows {
            let half = Float(pointsUp ? row : rows - 1 - row)
            Shape.fill(Rectangle(x: middle - half, y: top + Float(row), width: (2 * half) + 1, height: 1), theme.text)
        }
    }

    nonisolated static func blend(_ from: Color, _ to: Color, _ amount: Float) -> Color {
        func mixed(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8(clamping: Int((Float(a) + ((Float(b) - Float(a)) * amount)).rounded()))
        }
        return Color(r: mixed(from.r, to.r), g: mixed(from.g, to.g), b: mixed(from.b, to.b), a: mixed(from.a, to.a))
    }
}
