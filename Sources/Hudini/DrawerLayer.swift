import Raylib

/// The drawer under a ``WindowManager``'s windows: where it goes, what it does with its input, and its drawing.
/// The manager says where its room is, and when the pointer and the keyboard are its own.
@MainActor
struct DrawerLayer {
    /// The open drawer, or `nil`.
    private(set) var frame: WindowFrame?

    private(set) var handler: WindowManager.Handler?

    /// Shows a frame in place of any open now, or gives the open one a new handler.
    mutating func open(_ frame: WindowFrame, handler: WindowManager.Handler?) {
        if self.frame !== frame {
            close()
            frame.isDrawer = true
            self.frame = frame
        }
        self.handler = handler
    }

    /// Lets go of the open drawer, which starts afresh if it's opened again. Returns whether there was one.
    @discardableResult
    mutating func close() -> Bool {
        guard let old = frame else {
            return false
        }
        old.view?.clearFocus()
        old.view?.hasKeys = true
        old.isDrawer = false
        (frame, handler) = (nil, nil)
        return true
    }

    /// Where the drawer is: against its edge of `area`, as wide as its document says and as tall as the area.
    func bounds(in area: Rectangle) -> Rectangle? {
        guard let script = frame?.view?.script, let edge = script.drawer?.edge else {
            return nil
        }
        let width = min(script.window.size.width, max(0, area.width))
        return Rectangle(
            x: edge == .left ? area.x : area.x + area.width - width, y: area.y, width: width, height: max(0, area.height)
        )
    }

    /// Lays the drawer out for the room it has now.
    func fit(in area: Rectangle) {
        guard let frame, let bounds = bounds(in: area) else {
            return
        }
        let content = frame.viewBounds(in: bounds)
        frame.view?.setWindowSize(Vector2(x: content.width, y: content.height))
    }

    /// Whether `point` is on the drawer, all of which keeps a click from the game.
    func covers(_ point: Vector2, in area: Rectangle) -> Bool {
        bounds(in: area).map { CheckCollisionPointRec(point, $0) } ?? false
    }

    /// Handles this frame's input.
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
        guard let frame, let view = frame.view, let bounds = bounds(in: area) else {
            return ([], false)
        }
        let events = frame.updateUnframed(in: bounds, keys: keys, hasPointer: hasPointer)
        guard isEscapePressed, keys != .none, !view.tookInput, frame.showsCloseButton else {
            return (events, view.tookInput)
        }
        return (events + [.closeRequested], true)
    }

    /// Draws the drawer, cut off at the edges of its room.
    func draw(in area: Rectangle) {
        guard let frame, let bounds = bounds(in: area) else {
            return
        }
        Clip.begin(area)
        frame.drawDrawer(in: bounds)
        Clip.end()
    }
}
