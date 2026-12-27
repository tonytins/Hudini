import Raylib

/// The drawer under a ``WindowManager``'s windows: where it goes, how it comes and goes, what it does with its input,
/// and its drawing. The manager says where its room is, and when the pointer and the keyboard are its own.
@MainActor
struct DrawerLayer {
    /// The open drawer, or `nil`. It may be on its way in, or waiting for ``leaving`` to go.
    private(set) var frame: WindowFrame?

    private(set) var handler: WindowManager.Handler?

    /// The drawer on its way out, or `nil`. It's still drawn, and does nothing.
    private(set) var leaving: WindowFrame?

    // Of whichever is on the screen.
    private var slide = DrawerSlide()

    /// The drawer that's on the screen: the one leaving, or else the open one.
    var shown: WindowFrame? {
        leaving ?? frame
    }

    /// How far in the open drawer is, or the one leaving when none is open, from 0 to 1.
    var progress: Float {
        frame != nil && leaving != nil ? 0 : shown == nil ? 0 : slide.progress
    }

    /// Whether the open drawer is all the way in, so its controls answer.
    var hasArrived: Bool {
        frame != nil && leaving == nil && slide.progress == 1
    }

    // MARK: Coming and going

    /// Opens a frame in place of any open now, which goes first, or gives the open one a new handler. One on its way
    /// out turns around.
    mutating func open(_ frame: WindowFrame, handler: WindowManager.Handler?) {
        if self.frame !== frame {
            close()
            if leaving === frame {
                leaving = nil
            }
            frame.isDrawer = true
            self.frame = frame
        }
        self.handler = handler
    }

    /// Starts the open drawer on its way out. Returns whether there was one.
    @discardableResult
    mutating func close() -> Bool {
        guard let old = frame else {
            return false
        }
        old.view?.clearFocus()
        (frame, handler) = (nil, nil)
        if leaving == nil {
            leaving = old
        } else {
            // It was still waiting for the last one to go.
            Self.release(old)
        }
        return true
    }

    /// Takes a drawer that's on its way out off the screen, such as when it's opened as something else.
    mutating func finishLeaving() {
        guard let old = leaving else {
            return
        }
        Self.release(old)
        leaving = nil
        slide = DrawerSlide()
    }

    /// Moves what's on the screen on by a frame.
    mutating func advance(by seconds: Float, over duration: Float) {
        if leaving != nil {
            slide.advance(isEntering: false, by: seconds, over: duration)
            guard slide.progress == 0 else {
                return
            }
            finishLeaving()
        }
        if frame == nil {
            slide = DrawerSlide()
        } else {
            slide.advance(isEntering: true, by: seconds, over: duration)
        }
    }

    // A frame that's no longer a drawer works by itself again.
    private static func release(_ frame: WindowFrame) {
        frame.isDrawer = false
        frame.view?.hasKeys = true
    }

    // MARK: Its place

    /// Where a drawer is once it's in: against its edge of `area`, as wide as its document says and as tall as the
    /// area. A narrow area keeps room for its handle, so it can always be closed.
    private static func restingBounds(of frame: WindowFrame, in area: Rectangle) -> Rectangle {
        let width = min(frame.view?.script.window.size.width ?? 0, max(0, area.width - frame.handleRoom))
        let isOnLeft = frame.view?.script.drawer?.edge != .right
        return Rectangle(
            x: isOnLeft ? area.x : area.x + area.width - width, y: area.y, width: width, height: max(0, area.height)
        )
    }

    /// Where the open or the shown drawer is now, on its way in or out. All of it, its handle too, is out of `area` at
    /// the start.
    func bounds(of frame: WindowFrame, in area: Rectangle) -> Rectangle {
        var bounds = Self.restingBounds(of: frame, in: area)
        let progress = frame === shown ? slide.progress : 0
        let hidden = ((bounds.width + frame.handleRoom) * (1 - progress)).rounded()
        bounds.x += frame.view?.script.drawer?.edge == .right ? hidden : -hidden
        return bounds
    }

    /// The part of the screen the shown drawer covers now, without its handle.
    func coveredBounds(in area: Rectangle) -> Rectangle? {
        shown.map { Clip.shared(by: bounds(of: $0, in: area), area) }
    }

    /// Lays the drawers out for the room there is now.
    func fit(in area: Rectangle) {
        for frame in [frame, leaving].compactMap({ $0 }) {
            let content = frame.viewBounds(in: Self.restingBounds(of: frame, in: area))
            frame.view?.setWindowSize(Vector2(x: content.width, y: content.height))
        }
    }

    /// Whether a click at `point` is kept from the game. On its way in or out, a drawer keeps the whole place it has when
    /// it's in, so a second click on its handle doesn't land on what was under it.
    func covers(_ point: Vector2, in area: Rectangle) -> Bool {
        guard let shown, CheckCollisionPointRec(point, area) else {
            return false
        }
        let resting = Self.restingBounds(of: shown, in: area)
        return CheckCollisionPointRec(point, resting)
            || shown.handleBounds(in: resting).map { CheckCollisionPointRec(point, $0) } == true
    }

    // MARK: Each frame

    /// Handles this frame's input. A drawer on its way in only closes.
    ///
    /// - Parameters:
    ///   - area: The room the drawer is in.
    ///   - keys: The keys that are the drawer's.
    ///   - hasPointer: Whether the pointer is the drawer's.
    ///   - isEscapePressed: Whether Escape went down this frame. The drawer asks to close on one that none of
    ///     its controls used.
    /// - Returns: What it reported, and whether it used the input.
    func update(
        in area: Rectangle, keys: UIView.KeyUse, hasPointer: Bool, isEscapePressed: Bool
    ) -> (events: [WindowFrame.Event], tookInput: Bool) {
        guard let frame, let view = frame.view else {
            return ([], false)
        }
        view.forgetInput()
        let events = hasArrived
            ? frame.updateUnframed(in: bounds(of: frame, in: area), keys: keys, hasPointer: hasPointer) : []
        guard isEscapePressed, keys != .none, !view.tookInput, frame.showsCloseButton else {
            return (events, view.tookInput)
        }
        return (events + [.closeRequested], true)
    }

    /// Draws what's on the screen, cut off at the edges of the room.
    func draw(in area: Rectangle) {
        guard let shown else {
            return
        }
        Clip.begin(area)
        shown.drawDrawer(in: bounds(of: shown, in: area))
        Clip.end()
    }
}
