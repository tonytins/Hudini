import Raylib

/// A game's windows: their stacking order, which one is in front, which are minimized, and which
/// get each frame's input.
///
/// The manager holds ``WindowFrame``s made with a view, from back to front. Each frame:
///
/// - A press brings the window under it to the front.
/// - Only the window in front takes input: clicks, the wheel, and keys. The windows behind it wait,
///   so overlapping windows never both react to one click.
/// - Modal windows stay above every other window, the newest on top, and the top one takes all
///   input while any is open. `hasModal` tells the host to pause the game and leave the map alone.
/// - A sheet is a window over another, its parent, which waits for it while every other window and
///   the game go on. See ``WindowManager/open(_:over:handler:)``.
/// - Minimized windows stay open, but aren't drawn and take no input. The host shows them however it
///   likes, such as a dock or a row of icons, from `minimizedWindows`.
///
/// Close and minimize are requests, as everywhere in Hudini: a window's `.closeRequested` and
/// `.minimizeRequested` reach the host, which calls ``WindowManager/close(_:)`` or ``WindowManager/minimize(_:)`` if it agrees.
///
/// Each window can carry its own handler, so its logic lives with it rather than in one big switch,
/// and two hosts, such as a game and its editor, can open the same window with different handlers.
/// `update()` also returns every event, labelled with its window, for a host that prefers one switch.
///
/// A window's menus go in a global ``MenuBar`` the host draws, with ``WindowManager/pressMenuItem(named:)``
/// passing a picked item to the front window, or, with ``WindowManager/showsMenusInWindows``, in a
/// menu bar inside each window, as Windows has them. The host chooses; a window's handler takes
/// its items the same way under either.
///
/// HUD panels that never stack, such as a control panel along the screen's edge, stay outside the
/// manager: draw them first, and use ``WindowManager/contains(_:)`` with their own check to keep clicks off the game.
/// Set `workArea` to the room the panels leave, so windows open there and can't be dragged under
/// them.
@MainActor
public final class WindowManager {
    /// Something one of the windows reported.
    public struct Event: Equatable {
        /// The window that reported it.
        public let window: WindowFrame

        /// What it reported.
        public let event: WindowFrame.Event

        /// Two events are equal when the same window, not merely an equal one, reported equal
        /// events.
        public static func == (lhs: Event, rhs: Event) -> Bool {
            lhs.window === rhs.window && lhs.event == rhs.event
        }
    }

    /// Handles one window's events, in the order they happen.
    public typealias Handler = (WindowFrame.Event) -> Void

    private struct Entry {
        let frame: WindowFrame
        let start: Vector2
        let isModal: Bool
        let dimsBehind: Bool
        // The window a sheet is over, whose entry is just before the sheet's, or `nil`.
        var parent: WindowFrame?
        var isMinimized: Bool
        var handler: Handler?
    }

    // How far each new window sits from the last, so they don't open exactly on top of each other.
    private static let cascade: Float = 24

    // Back to front, with every modal window after every other window.
    private var entries: [Entry] = [] {
        didSet {
            // A sheet and the window it's over are in front together.
            let front = entries.last { !$0.isMinimized }
            for entry in entries {
                entry.frame.isInFront = entry.frame === front?.frame || entry.frame === front?.parent
                entry.frame.view?.hasKeys = entry.frame === front?.frame
            }
        }
    }

    private var openedCount = 0

    /// Creates a manager with no windows.
    public init() {}

    /// Where windows open and may be dragged, or `nil`, the default, for the whole screen.
    ///
    /// Leave out the room the host's panels take, such as a menu bar along the top or a control
    /// panel along the bottom. New windows open centered in it, and every open window's title bar
    /// stays inside it, as ``WindowFrame/workArea`` describes. Setting it passes it to every open
    /// window, so set it again when the screen or a panel changes size.
    public var workArea: Rectangle? {
        didSet {
            for entry in entries {
                entry.frame.workArea = workArea
            }
        }
    }

    /// Whether each window shows its document's menus in a menu bar of its own, under its title
    /// bar, rather than leaving them to a global ``MenuBar``. It's off by default.
    ///
    /// Setting it passes it to every open window's ``WindowFrame/showsMenuBar``, and every window
    /// opened later takes it. While the front window has a menu open, a press anywhere goes to that
    /// window, which closes the menu, rather than bringing another window to the front.
    public var showsMenusInWindows = false {
        didSet {
            for entry in entries {
                entry.frame.showsMenuBar = showsMenusInWindows
            }
        }
    }

    /// The open windows from back to front, minimized ones included.
    public var windows: [WindowFrame] {
        entries.map(\.frame)
    }

    /// The minimized windows, in the order they were opened. A sheet minimized with its parent isn't
    /// listed, since restoring the parent brings it back.
    public var minimizedWindows: [WindowFrame] {
        entries.filter { $0.isMinimized && $0.parent == nil }.map(\.frame)
    }

    /// The window in front, which takes the input, or `nil` when none is showing.
    public var frontWindow: WindowFrame? {
        entries.last { !$0.isMinimized }?.frame
    }

    /// Whether a modal window is open. Pause the game and ignore the map while it is.
    public var hasModal: Bool {
        entries.contains { $0.isModal }
    }

    /// Returns whether `window` is open, minimized or not.
    public func isOpen(_ window: WindowFrame) -> Bool {
        index(of: window) != nil
    }

    /// Returns whether `window` is open and minimized.
    public func isMinimized(_ window: WindowFrame) -> Bool {
        index(of: window).map { entries[$0].isMinimized } ?? false
    }

    /// Opens a window in front, or brings an open one to the front, restored if it was minimized.
    ///
    /// - Parameters:
    ///   - window: A frame made with `WindowFrame(view:)`.
    ///   - start: Where its corner goes the first time. Without one, it opens centered in the
    ///     `workArea`, a little down and right of the last window opened.
    ///   - modal: Whether it stays above every other window and takes all input while open. A
    ///     modal window can't be minimized.
    ///   - dimsBehind: Whether a modal window dims everything drawn before it with the theme's
    ///     `overlay`.
    ///   - handler: Receives the window's events during ``update()``.
    public func open(
        _ window: WindowFrame,
        at start: Vector2? = nil,
        modal: Bool = false,
        dimsBehind: Bool = false,
        handler: Handler? = nil
    ) {
        precondition(window.view != nil, "A WindowManager needs frames made with WindowFrame(view:)")
        if index(of: window) != nil {
            restore(window)
            return
        }
        window.workArea = workArea
        window.showsMenuBar = showsMenusInWindows
        let oldFront = frontWindow
        let entry = Entry(
            frame: window,
            start: start ?? cascadedStart(for: window),
            isModal: modal,
            dimsBehind: modal && dimsBehind,
            isMinimized: false,
            handler: handler
        )
        openedCount += 1
        if modal {
            entries.append(entry)
        } else {
            entries.insert(entry, at: entries.firstIndex { $0.isModal } ?? entries.endIndex)
        }
        window.followScale(from: entry.start)
        unfocusIfBehind(oldFront)
    }

    /// Opens a window as a sheet over another, its parent, such as an adviser's opinion over the
    /// petition it's about.
    ///
    /// - The parent waits while its sheet is open: only its title bar works, to drag, minimize, or
    ///   close it. Every other window still takes input, and so does the game, since ``hasModal``
    ///   stays `false`. Over a modal parent, the sheet is modal with it, and `hasModal` stays `true`.
    /// - It stays directly above its parent, centered over it, under its title bar, and inside
    ///   ``workArea``. Dragging either one moves both, and pressing either brings both to the front.
    /// - Minimizing the parent hides both, and restoring it brings both back. A sheet can't be
    ///   minimized itself, so leave its minimize button off.
    /// - Closing the parent closes the sheet first. The sheet's handler then hears
    ///   ``WindowFrame/Event/closeRequested``, as when its close button is clicked, though it's
    ///   already closed. ``update()`` doesn't return that event.
    /// - A parent has one sheet at a time. Opening another closes the first, whose handler hears of
    ///   it the same way.
    ///
    /// Opening the sheet its parent already has gives it the new handler. The parent comes to the
    /// front, restored if it was minimized.
    ///
    /// - Parameters:
    ///   - window: A frame made with `WindowFrame(view:)`.
    ///   - parent: The open window it goes over.
    ///   - handler: Receives the sheet's events during ``update()``.
    /// - Returns: Whether it opened. It doesn't, and nothing changes, when `parent` isn't open or is
    ///   a sheet itself, when `window` is already open anywhere else, or when it has no view.
    @discardableResult
    public func open(_ window: WindowFrame, over parent: WindowFrame, handler: Handler? = nil) -> Bool {
        guard window.view != nil, let parentIndex = index(of: parent), entries[parentIndex].parent == nil else {
            return false
        }
        if let index = index(of: window) {
            guard entries[index].parent === parent else {
                return false
            }
            entries[index].handler = handler
            restore(parent)
            return true
        }
        closeSheet(of: parent)
        // The old sheet's handler may have closed the parent, or opened something over it.
        guard let parentIndex = index(of: parent), sheet(of: parent) == nil, index(of: window) == nil else {
            return false
        }
        window.workArea = workArea
        window.showsMenuBar = showsMenusInWindows
        window.isSheet = true
        let oldFront = frontWindow
        entries.insert(
            Entry(
                frame: window,
                start: .zero,
                isModal: entries[parentIndex].isModal,
                dimsBehind: false,
                parent: parent,
                isMinimized: entries[parentIndex].isMinimized,
                handler: handler
            ),
            at: parentIndex + 1
        )
        restore(parent)
        unfocusIfBehind(oldFront)
        return true
    }

    /// Returns the sheet open over `window`, or `nil`.
    public func sheet(of window: WindowFrame) -> WindowFrame? {
        entries.first { $0.parent === window }?.frame
    }

    /// Returns the window a sheet is over, or `nil` when `window` isn't an open sheet.
    public func parent(of window: WindowFrame) -> WindowFrame? {
        index(of: window).flatMap { entries[$0].parent }
    }

    /// Closes a window, dropping its title edit and keyboard focus. Its sheet, if any, closes first.
    ///
    /// - Returns: Whether it was open.
    @discardableResult
    public func close(_ window: WindowFrame) -> Bool {
        guard index(of: window) != nil else {
            return false
        }
        closeSheet(of: window)
        // A sheet its handler opened in answer goes without a word, so this always ends.
        if let late = sheet(of: window) {
            remove(late)
        }
        remove(window)
        return true
    }

    // Closes a window's sheet and tells its handler, which finds the sheet already closed, so one
    // that closes it, or its parent, in answer does no harm.
    private func closeSheet(of window: WindowFrame) {
        guard let sheet = sheet(of: window), let index = index(of: sheet) else {
            return
        }
        let handler = entries[index].handler
        remove(sheet)
        handler?(.closeRequested)
    }

    private func remove(_ window: WindowFrame) {
        guard let index = index(of: window) else {
            return
        }
        Self.unfocus(window)
        // Opened again, it starts afresh.
        window.view?.clearFocus()
        window.isSheet = false
        entries.remove(at: index)
        window.isInFront = true
        window.view?.hasKeys = true
    }

    /// Minimizes a window, which stays open but isn't drawn and takes no input. Its sheet, if any,
    /// goes with it.
    ///
    /// - Returns: Whether it was open, showing, and neither modal nor a sheet.
    @discardableResult
    public func minimize(_ window: WindowFrame) -> Bool {
        guard let index = index(of: window), !entries[index].isMinimized, !entries[index].isModal,
              entries[index].parent == nil else {
            return false
        }
        setMinimized(true, window)
        return true
    }

    /// Shows a minimized window again, and brings it to the front, with its sheet, if any.
    public func restore(_ window: WindowFrame) {
        let window = parent(of: window) ?? window
        setMinimized(false, window)
        bringToFront(window)
    }

    private func setMinimized(_ isMinimized: Bool, _ window: WindowFrame) {
        for index in group(of: window) {
            if isMinimized {
                Self.unfocus(entries[index].frame)
            }
            entries[index].isMinimized = isMinimized
        }
    }

    /// Brings an open window to the front, with its sheet or its parent, if any. A window that isn't
    /// modal stays below any modal one.
    public func bringToFront(_ window: WindowFrame) {
        let group = group(of: window)
        guard let last = group.last, frontWindow !== entries[last].frame else {
            return
        }
        let oldFront = frontWindow
        let moved = Array(entries[group])
        entries.removeSubrange(group)
        let isModal = moved.contains { $0.isModal }
        entries.insert(contentsOf: moved, at: isModal ? entries.endIndex : entries.firstIndex { $0.isModal } ?? entries.endIndex)
        unfocusIfBehind(oldFront)
    }

    // Where a window and its sheet are, or a sheet and its parent, which are always side by side.
    private func group(of window: WindowFrame) -> Range<Int> {
        guard let index = index(of: parent(of: window) ?? window) else {
            return 0..<0
        }
        let next = index + 1
        let hasSheet = next < entries.count && entries[next].parent === entries[index].frame
        return index..<(hasSheet ? next + 1 : next)
    }

    /// Returns where a window is on the screen, or `nil` when it isn't open.
    public func bounds(of window: WindowFrame) -> Rectangle? {
        index(of: window).map { bounds(of: entries[$0]) }
    }

    private func bounds(of entry: Entry) -> Rectangle {
        let own = entry.frame.place(at: entry.start)
        guard let parent = entry.parent, let over = bounds(of: parent) else {
            return own
        }
        return Self.sheetBounds(size: Vector2(x: own.width, y: own.height), over: over, in: entry.frame.currentWorkArea)
    }

    /// Where a sheet goes: centered over its parent, no higher than under the parent's title bar, so
    /// that stays in reach, and then inside the area, against its top left if it's too big.
    static func sheetBounds(size: Vector2, over parent: Rectangle, in area: Rectangle) -> Rectangle {
        let x = parent.x + ((parent.width - size.x) / 2)
        let y = parent.y + max(Float(WindowFrame.titleHeight), (parent.height - size.y) / 2)
        return Rectangle(
            x: max(area.x, min(x, area.x + area.width - size.x)).rounded(.down),
            y: max(area.y, min(y, area.y + area.height - size.y)).rounded(.down),
            width: size.x,
            height: size.y
        )
    }

    /// Returns a snapshot of every open window, minimized ones included, from back to front, in
    /// the order of ``windows``. See ``ControlSnapshot`` for what a snapshot is for, and take it inside
    /// ``InterfaceScale/apply(_:)`` like everything else.
    public func snapshot() -> [WindowSnapshot] {
        let front = frontWindow
        return entries.map { entry in
            let window = entry.frame.snapshot(in: bounds(of: entry))
            return WindowSnapshot(
                title: window.title,
                bounds: window.bounds,
                isFront: entry.frame === front,
                isMinimized: entry.isMinimized,
                isModal: entry.isModal,
                parentIndex: entry.parent.flatMap { index(of: $0) },
                controls: entry.isMinimized ? [] : window.controls
            )
        }
    }

    /// Returns the frontmost showing window under `point`, or `nil`.
    public func window(at point: Vector2) -> WindowFrame? {
        entries.last { entry in
            !entry.isMinimized && CheckCollisionPointRec(point, bounds(of: entry))
        }?.frame
    }

    /// Returns whether `point` is over a showing window, so the game behind should ignore it. While
    /// `hasModal` is true, the game should ignore the pointer wherever it is.
    ///
    /// Every point counts while a popup's list is open, and for the frame that closed it: a click
    /// beside the list only closes it, wherever it lands.
    public func contains(_ point: Vector2) -> Bool {
        listTookInput || hasOpenPopup || window(at: point) != nil
    }

    /// Whether the front window has a popup's list open, which takes all input until it closes. Update
    /// the manager before a ``MenuBar`` or anything else while it is, and leave them out that frame.
    public var hasOpenPopup: Bool {
        frontWindow?.view?.openPopup != nil
    }

    /// Whether the last ``update()``'s input was the front window's alone: a popup's list had it, the
    /// frame it opened or closed included, or its content used a key, as ``UIView/tookInput`` says.
    /// A host that closes a window on Escape checks it first, so one Escape doesn't do both.
    public private(set) var tookInput = false

    // Whether that was a popup's list, whose clicks are kept from the game wherever they land.
    private var listTookInput = false

    // The window in front when the last update ended. One that came to the front since then doesn't take
    // this frame's keys, one of which may be what opened it.
    private weak var lastFront: WindowFrame?

    /// Handles this frame's input: brings a pressed window to the front, unless a modal window is
    /// open, then updates the window in front. While that's a sheet, its parent's title bar still
    /// drags, minimizes, and closes. Each event goes to its window's handler, and all of them are
    /// returned in order.
    ///
    /// While the window in front has a popup's list open, the list takes all of it instead: a press
    /// elsewhere only closes the list.
    ///
    /// When the ``InterfaceScale`` has changed since the last update, each window first moves to keep its
    /// place in the ``workArea``, so set that for the new scale before this.
    @discardableResult
    public func update() -> [Event] {
        // A sheet goes where its parent does.
        for entry in entries where entry.parent == nil {
            entry.frame.followScale(from: entry.start)
        }
        listTookInput = hasOpenPopup
        tookInput = listTookInput
        defer {
            returnFocusToFront()
            lastFront = frontWindow
        }
        if listTookInput, let front = frontWindow, let bounds = bounds(of: front) {
            return deliver(front.updateWindow(in: bounds), from: front)
        }
        let pointer = InterfaceScale.current.pointer
        let isPressed = IsMouseButtonPressed(MouseButton.left)
        if isPressed {
            focusWindow(at: pointer)
        }
        guard let front = frontWindow else {
            return []
        }
        var events: [Event] = []
        if let parent = parent(of: front) {
            if isPressed {
                events += pressBar(over: parent, sheet: front, at: pointer)
            }
            dragParent(parent, to: pointer, isHeld: IsMouseButtonDown(MouseButton.left))
        }
        // The parent's handler may have closed or minimized them both.
        guard frontWindow === front, let bounds = bounds(of: front) else {
            return events
        }
        returnFocusToFront()
        let keys: UIView.KeyUse = front !== lastFront ? .none : hasModal ? .modal : .normal
        let reported = front.updateWindow(in: bounds, keys: keys)
        listTookInput = hasOpenPopup
        tookInput = front.view?.tookInput == true
        return events + deliver(reported, from: front)
    }

    /// Applies a press at `point` to what works on a window while its sheet is open: either one's
    /// title bar, which drags both, and the window's own close and minimize buttons. The rest of
    /// its bar, such as its toolbar items, waits with its contents.
    func pressBar(over parent: WindowFrame, sheet: WindowFrame, at point: Vector2) -> [Event] {
        guard !sheet.hasOpenMenu, let parentBounds = bounds(of: parent), let sheetBounds = bounds(of: sheet) else {
            return []
        }
        if CheckCollisionPointRec(point, sheetBounds) {
            if sheet.isDragHandle(at: point, in: sheetBounds) {
                parent.startDragging(from: point, within: parentBounds)
            }
            return []
        }
        if parent.isMinimizeButton(at: point, in: parentBounds) {
            return deliver([.minimizeRequested], from: parent)
        }
        if parent.isCloseButton(at: point, in: parentBounds) {
            return deliver([.closeRequested], from: parent)
        }
        _ = parent.beginDragging(at: point, within: parentBounds)
        return []
    }

    /// Moves a window being dragged while its sheet is open. The sheet follows it.
    func dragParent(_ parent: WindowFrame, to point: Vector2, isHeld: Bool) {
        guard let bounds = bounds(of: parent) else {
            return
        }
        parent.drag(to: point, isHeld: isHeld, windowSize: Vector2(x: bounds.width, y: bounds.height))
    }

    /// Passes an item picked from the front window's menus to that window, as its view's
    /// `.pressed` event with the item's name, so the window's handler takes menu items as it
    /// takes buttons. Returns the event, or `nil` when no window is showing.
    ///
    /// Call it with a name ``MenuBar/update(in:)`` returned from the front window's view's `menus`,
    /// not one of the host's own menus.
    @discardableResult
    public func pressMenuItem(named name: String) -> Event? {
        guard let front = frontWindow else {
            return nil
        }
        return deliver([.view(.pressed(control: name))], from: front).first
    }

    /// Hands a window's events to its handler, and labels them with the window.
    func deliver(_ events: [WindowFrame.Event], from window: WindowFrame) -> [Event] {
        let handler = index(of: window).flatMap { entries[$0].handler }
        for event in events {
            handler?(event)
        }
        return events.map { Event(window: window, event: $0) }
    }

    /// Brings the window under a press at `point` to the front, unless a modal window holds the
    /// input, or the front window has a menu open, which the press closes instead.
    func focusWindow(at point: Vector2) {
        guard !hasModal, frontWindow?.hasOpenMenu != true, let target = window(at: point) else {
            return
        }
        bringToFront(target)
    }

    /// Draws the showing windows from back to front. A modal window that dims what's behind it draws
    /// its theme's `overlay` over the whole screen first. A popup's open list goes over them all.
    public func draw() {
        for entry in entries where !entry.isMinimized {
            if entry.dimsBehind {
                DrawRectangleRec(InterfaceScale.current.screenBounds, entry.frame.theme.overlay)
            }
            entry.frame.draw(in: bounds(of: entry))
        }
        if let front = frontWindow, let bounds = bounds(of: front) {
            front.drawPopup(in: bounds)
        }
    }

    /// Draws the tooltip of the front window's control the pointer rests on. Call this after
    /// everything else, so nothing covers it.
    public func drawTooltip() {
        guard let front = frontWindow, let bounds = bounds(of: front) else {
            return
        }
        front.drawTooltip(in: bounds)
    }

    private func index(of window: WindowFrame) -> Int? {
        entries.firstIndex { $0.frame === window }
    }

    // Centered in the work area, then stepped down and right for each window opened, wrapping
    // after six. Called after the window takes the manager's work area.
    private func cascadedStart(for window: WindowFrame) -> Vector2 {
        let area = window.currentWorkArea
        let size = window.place(at: Vector2(x: area.x, y: area.y))
        let offset = Self.cascade * Float(openedCount % 6)
        return Vector2(
            x: max(area.x, area.x + ((area.width - size.width) / 2) + offset),
            y: max(area.y, area.y + ((area.height - size.height) / 2) + offset - Self.cascade)
        )
    }

    // The window that was in front gives up the keyboard if another one has taken its place.
    private func unfocusIfBehind(_ oldFront: WindowFrame?) {
        if let oldFront, frontWindow !== oldFront {
            Self.unfocus(oldFront)
        }
    }

    // A window that's now in front gets back the place Tab had reached in it.
    private func returnFocusToFront() {
        if let frontWindow, frontWindow !== lastFront {
            frontWindow.view?.takeBackFocus()
        }
    }

    // A window leaving the front gives up the keyboard, its title edit, and an open menu.
    private static func unfocus(_ window: WindowFrame) {
        window.menuBar?.close()
        window.cancelEdit()
        window.view?.setFocusAside()
    }
}
