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
/// A ``shell`` goes under them all and takes the whole screen, such as a main menu or a desktop. See
/// ``showShell(_:modal:handler:)``.
///
/// One ``drawer`` at a time goes between them, against the screen's left or right, with the game going on beside it. See
/// ``openDrawer(_:handler:)``.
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
            }
            shareKeys()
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
    ///
    /// Leave a ``shell``'s bar and sidebar out of it: windows are kept clear of those too.
    public var workArea: Rectangle? {
        didSet {
            shareWorkArea()
        }
    }

    /// Whether all of a window stays in the ``workArea``, rather than only its title bar. It's off by default, so a
    /// window can hang past the area's sides and bottom, over what's there.
    ///
    /// Turn it on for a desktop whose launcher or taskbar windows shouldn't cover. Setting it passes it to every open
    /// window's ``WindowFrame/staysInWorkArea``, and every window opened later takes it.
    public var keepsWindowsInWorkArea = false {
        didSet {
            for entry in entries {
                entry.frame.staysInWorkArea = keepsWindowsInWorkArea
            }
        }
    }

    /// The work area less the room the shell's bar and sidebar take, or `nil` for the whole screen.
    var windowArea: Rectangle? {
        guard let shell else {
            return workArea
        }
        let screen = screenBounds
        let room = shell.viewBounds(in: screen)
        guard room != screen || workArea != nil else {
            return nil
        }
        return Clip.shared(by: workArea ?? screen, room)
    }

    private func shareWorkArea() {
        let area = windowArea
        for entry in entries {
            entry.frame.workArea = area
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
            shareMenus()
        }
    }

    // MARK: The shell

    /// The shell under the windows, or `nil` when none is showing. It isn't one of ``windows``.
    public private(set) var shell: WindowFrame?

    /// Whether the shell takes every click no window does, and Tab from the start, as a main menu does, rather
    /// than leaving the game what isn't on something it shows. ``hasModal`` doesn't count it.
    public private(set) var isShellModal = false

    /// The shell's own menus, which start as its document's. Change them for what the game adds, such as a list
    /// of its open windows.
    ///
    /// The shell's ``WindowFrame/menuBar`` shows them with the front window's, so set these rather than the bar's.
    /// Disable and check a menu's items on the bar of the frame they came from, the shell's or the window's.
    public var shellMenus: [UIScript.Menu] = [] {
        didSet {
            shareMenus()
        }
    }

    /// Where the front window's menus go among the shell's, as in ``UIScript/Menu/merging(_:into:at:)``. It's after
    /// them by default.
    public var windowMenusPosition: UIScript.Menu.Position = .end {
        didSet {
            joined = nil
            shareMenus()
        }
    }

    /// How far the shell is from its place, such as while a main menu slides in. Windows don't move with it.
    public var shellOffset: Vector2 = .zero

    /// Whether the shell takes clicks and keys. Turn it off while it's on its way in, and what's on it waits.
    public var shellTakesInput = true

    private var shellHandler: Handler?

    // Whose the keyboard is, the windows', the drawer's, or the shell's.
    private var keyboard = KeyboardOwner()

    private var drawerLayer = DrawerLayer()

    // The drawer or the shell while a press that began on it is held, which keeps the pointer its own as it moves.
    private var heldBy: KeyboardOwner.Layer?

    // Whether the drawer or the shell took this update's press, or the shell's menus had the input, whatever they
    // did since.
    private var tookPointer = false

    // What the shell's bar was last made from, so its menus are only replaced when something changed.
    private var joined: (own: [UIScript.Menu], windows: [UIScript.Menu])?

    /// The screen, for tests, which have none.
    var testScreen: Rectangle?

    private var screenBounds: Rectangle {
        testScreen ?? InterfaceScale.current.screenBounds
    }

    private var shellBounds: Rectangle {
        let screen = screenBounds
        return Rectangle(x: screen.x + shellOffset.x, y: screen.y + shellOffset.y, width: screen.width, height: screen.height)
    }

    /// Shows a document across the whole screen, under every window, in place of any shell showing now.
    ///
    /// - The shell is laid out at the screen's size, below its bar and beside its sidebar, if its document has any.
    ///   Its toolbar items and menus share the bar, which it only has with one or the other. A status item in its
    ///   ``WindowFrame/menuBar`` counts too.
    /// - With ``showsMenusInWindows`` off, the front window's menus join the shell's in that bar, when there is
    ///   one, and picking an item reports to the window or shell it came from. With it on, each keeps its own.
    /// - Clicks and keys go to an open window first. The pointer is the shell's where no window covers it, and
    ///   the keyboard is when no window is showing, or once a click gives it to one of the shell's controls.
    ///   While a modal window is open, the shell waits.
    /// - Swapping shells, as from a main menu to its credits, says nothing to the old one's handler. It keeps
    ///   its text and choices for the next time it's shown.
    ///
    /// The player can't close a shell, so give a modal one a button that leaves it.
    ///
    /// - Parameters:
    ///   - frame: A frame made with `WindowFrame(view:)`. Its document is usually a `<Shell>`, but any will do,
    ///     such as a `.uis` file that was made to fill the screen.
    ///   - modal: Whether it takes every click no window does, or `nil` for what its document says.
    ///   - handler: Receives the shell's events during ``update()``.
    /// - Returns: Whether it's showing. It isn't, and nothing changes, when `frame` is open as a window or a
    ///   drawer, or has no view.
    @discardableResult
    public func showShell(_ frame: WindowFrame, modal: Bool? = nil, handler: Handler? = nil) -> Bool {
        guard let view = frame.view, !isOpen(frame), frame !== drawer else {
            return false
        }
        makeRoom(for: frame)
        if shell !== frame {
            closeShell()
            frame.isShell = true
            shell = frame
            shellMenus = view.menus
        }
        isShellModal = modal ?? view.script.shell?.isModal ?? false
        shellHandler = handler
        fitShell()
        shareKeys()
        return true
    }

    /// Takes the shell away, leaving the windows open over whatever the game draws.
    ///
    /// - Returns: Whether one was showing.
    @discardableResult
    public func closeShell() -> Bool {
        guard let old = shell else {
            return false
        }
        old.view?.clearFocus()
        old.view?.hasKeys = true
        old.isShell = false
        if let bar = old.menuBar {
            (bar.guest, bar.heldBack) = (nil, [])
            bar.menus = shellMenus
        }
        shell = nil
        shellHandler = nil
        isShellModal = false
        keyboard.forget(.shell)
        heldBy = heldBy == .shell ? nil : heldBy
        joined = nil
        shellMenus = []
        shareWorkArea()
        shareKeys()
        return true
    }

    /// Returns a snapshot of the shell, or `nil` when none is showing. ``WindowSnapshot/isFront`` says whether no window is
    /// in front of it.
    public func shellSnapshot() -> WindowSnapshot? {
        guard let shell else {
            return nil
        }
        let snapshot = shell.snapshot(in: shellBounds)
        return WindowSnapshot(
            title: snapshot.title,
            bounds: snapshot.bounds,
            isFront: frontWindow == nil,
            isModal: isShellModal,
            controls: snapshot.controls
        )
    }

    // Lays the shell out for the screen as it is now, and keeps the windows clear of its bar and sidebar.
    private func fitShell() {
        guard let shell else {
            return
        }
        shareMenus()
        let room = shell.viewBounds(in: screenBounds)
        shell.view?.setWindowSize(Vector2(x: room.width, y: room.height))
        shareWorkArea()
    }

    // Puts the front window's menus in the shell's bar beside its own, or takes them out. A shell without a bar
    // doesn't get one for them, so nothing under it moves as windows come and go.
    private func shareMenus() {
        guard let shell, let bar = shell.menuBar, let view = shell.view else {
            return
        }
        let hasBar = !shellMenus.isEmpty || !bar.statusItems.isEmpty || !view.script.toolbarItems.isEmpty
        let front = showsMenusInWindows || !hasBar ? nil : frontWindow?.menuBar
        let windowMenus = front?.menus ?? []
        bar.guest = front
        if joined?.own != shellMenus || joined?.windows != windowMenus {
            joined = (shellMenus, windowMenus)
            bar.menus = windowMenus.isEmpty ? shellMenus : UIScript.Menu.withUniqueHotkeys(
                UIScript.Menu.merging(windowMenus, into: shellMenus, at: windowMenusPosition)
            )
        }
        bar.heldBack = hasModal ? Self.heldBack(in: bar.menus, own: shellMenus) : []
        if let open = bar.openMenu, bar.heldBack.contains(bar.menus[open].name) {
            bar.close()
        }
    }

    // The shell's items, which wait for a modal window, and the menus with nothing else in them.
    private static func heldBack(in menus: [UIScript.Menu], own: [UIScript.Menu]) -> Set<String> {
        let items = Set(own.flatMap(\.items).map(\.name))
        let menus = menus.filter { $0.items.allSatisfy { items.contains($0.name) } }
        return items.union(menus.map(\.name))
    }

    // What the pointer is on, or `nil` for the game alone. It's the windows' while one is dragged by it or waits for its
    // menu to close, wherever it is.
    private func layer(at point: Vector2) -> KeyboardOwner.Layer? {
        if hasModal || window(at: point) != nil {
            return .windows
        }
        if let front = frontWindow, front.isDragging || front.isResizing || front.hasOpenMenu {
            return .windows
        }
        if drawerLayer.covers(point, in: drawerArea) {
            return .drawer
        }
        return shell == nil ? nil : .shell
    }

    // Whether the pointer is the shell's, with nothing over it there.
    func isShellPointer(at point: Vector2) -> Bool {
        shellTakesInput && layer(at: point) == .shell
    }

    // Whether a point no window covers belongs to the shell and not the game.
    private func shellCovers(_ point: Vector2) -> Bool {
        guard let shell else {
            return false
        }
        return isShellModal || shell.menuBar?.openMenu != nil || shell.shellShows(point, in: shellBounds)
    }

    // What each layer says for itself when it's settled who has the keyboard, front to back.
    private var keyboardClaims: [KeyboardOwner.Claim] {
        let front = frontWindow
        return [
            KeyboardOwner.Claim(
                layer: .windows, isShowing: front != nil, hasFocus: front?.view?.focusedControl != nil, isModal: hasModal
            ),
            KeyboardOwner.Claim(layer: .drawer, isShowing: drawer != nil, hasFocus: drawer?.view?.focusedControl != nil),
            KeyboardOwner.Claim(layer: .shell, isShowing: shell != nil, hasFocus: shell?.view?.focusedControl != nil)
        ]
    }

    // Whether the keyboard is the shell's: nothing over it is showing, or the player clicked into one of its controls.
    var shellHasKeys: Bool {
        KeyboardOwner.layer(among: keyboardClaims) == .shell
    }

    // Whether the keyboard is the drawer's, by the same rule.
    var drawerHasKeys: Bool {
        KeyboardOwner.layer(among: keyboardClaims) == .drawer
    }

    // Tells every view whether the keys come to it, which decides whether it shows them on its buttons.
    private func shareKeys() {
        let owner = KeyboardOwner.layer(among: keyboardClaims)
        let front = frontWindow
        for entry in entries {
            entry.frame.view?.hasKeys = owner == .windows && entry.frame === front
        }
        drawer?.view?.hasKeys = owner == .drawer
        drawerLayer.leaving?.view?.hasKeys = false
        shell?.view?.hasKeys = owner == .shell
    }

    // Hands the shell's bar this frame's input, and returns what came of it, or `nil` when it took none.
    private func updateShellBar() -> [Event]? {
        guard shellTakesInput else {
            return nil
        }
        return updateShellBar(.current())
    }

    /// Hands the shell's bar a frame of input, and returns the event of an item picked from it, or `nil` when the
    /// bar took none of the input.
    func updateShellBar(_ input: MenuBar.Input) -> [Event]? {
        guard let shell, let bar = shell.menuBar, let strip = shell.menuBarBounds(in: shellBounds) else {
            return nil
        }
        bar.dropDownArea = screenBounds
        let picked = bar.update(input, in: strip)
        guard bar.tookInput else {
            return nil
        }
        tookPointer = true
        tookInput = true
        if input.isPressed {
            frontWindow?.cancelEdit()
        }
        guard let picked else {
            return []
        }
        let own = shellMenus.flatMap(\.items).map(\.name) + bar.statusItems.map(\.name)
        guard own.contains(picked) else {
            return [pressMenuItem(named: picked)].compactMap { $0 }
        }
        // A status item has no look of its own for waiting, so its press does nothing.
        return hasModal ? [] : deliver([.view(.pressed(control: picked))], from: shell)
    }

    // Gives the shell what's left of this frame's input after the windows.
    private func updateShell(keys: UIView.KeyUse, hasPointer: Bool, isPressed: Bool) -> [Event] {
        guard let shell, shellTakesInput, !hasModal else {
            return []
        }
        // A press on a window, as one beside a field, takes the keyboard from the shell.
        if isPressed, !hasPointer {
            shell.view?.clearFocus()
            return []
        }
        let reported = shell.updateUnframed(in: shellBounds, keys: keys, hasPointer: hasPointer)
        tookInput = tookInput || shell.view?.tookInput == true
        listTookInput = listTookInput || shell.view?.openPopup != nil
        return deliver(reported, from: shell)
    }

    // MARK: The drawer

    /// The open drawer, or `nil`, as it is once it starts on its way out. It isn't one of ``windows``.
    public var drawer: WindowFrame? {
        drawerLayer.frame
    }

    /// How long a drawer takes to slide in or out, in seconds. It's 0.2 by default. Set it to 0 for a player who turned
    /// motion off, and drawers come and go at once.
    public var drawerSlideTime: Float = 0.2

    /// How far in the drawer is: 0 when none is showing, and 1 when it has arrived and its controls answer.
    ///
    /// It starts and ends slowly, as the drawer does. Once the drawer is closed, it goes back down to 0. When one opens in
    /// another's place, it's 0 until the first has gone.
    public var drawerProgress: Float {
        drawerLayer.progress
    }

    /// The part of the screen a drawer covers now, on its way in and out too, or `nil` when none is showing. Its handle
    /// isn't counted. Use it for what the game moves out of a drawer's way.
    public var drawerBounds: Rectangle? {
        drawerLayer.coveredBounds(in: drawerArea)
    }

    // The room a drawer has: what the game's panels and the shell's bar and sidebar leave.
    private var drawerArea: Rectangle {
        windowArea ?? screenBounds
    }

    /// Opens a drawer, which slides in from the side of the screen its document says, in place of any open now.
    ///
    /// - It takes ``drawerSlideTime`` to come in, and its controls answer once it has arrived. An open one slides out
    ///   first, and one on its way out turns around.
    /// - It's as wide as its document says, and as tall as the ``workArea``, less a ``shell``'s bar and sidebar. Its
    ///   toolbar items, such as those of its tabs, go in a bar across its top.
    /// - It's under every window, and over the shell. The game goes on beside it, and ``contains(_:)`` keeps clicks on
    ///   it from the game.
    /// - It has the keyboard when no window is showing, or once a click gives it to one of its controls. Tab stays the
    ///   game's until then.
    /// - The handle on the side that faces the game reports ``WindowFrame/Event/closeRequested``, and so does Escape,
    ///   unless one of its controls used it. As with a window, the game decides, and calls ``closeDrawer()``. Check
    ///   ``tookInput`` before using Escape for something else. A frame whose ``WindowFrame/showsCloseButton`` is off has
    ///   no handle, and leaves Escape to the game.
    /// - Its frame's ``WindowFrame/drawBackground`` draws behind what's on it.
    /// - While a modal window is open, the drawer waits.
    ///
    /// Opening the drawer that's open now gives it the new handler. Opening another says nothing to the old one's.
    ///
    /// - Parameters:
    ///   - frame: A frame made with `WindowFrame(view:)`, whose document is a `<Drawer>`.
    ///   - handler: Receives the drawer's events during ``update()``.
    /// - Returns: Whether it's open. It isn't, and nothing changes, when the document isn't a `<Drawer>`, or when `frame`
    ///   is open as a window or is the shell.
    @discardableResult
    public func openDrawer(_ frame: WindowFrame, handler: Handler? = nil) -> Bool {
        guard frame.view?.script.drawer != nil, !isOpen(frame), frame !== shell else {
            return false
        }
        if frame !== drawer {
            letGoOfDrawer()
        }
        drawerLayer.open(frame, handler: handler)
        drawerLayer.advance(by: 0, over: drawerSlideTime)
        drawerLayer.fit(in: drawerArea)
        shareKeys()
        return true
    }

    /// Closes the drawer, which slides out and does nothing more, and says nothing to its handler. Until it has gone,
    /// ``contains(_:)`` still keeps clicks where it was from the game.
    ///
    /// - Returns: Whether one was open.
    @discardableResult
    public func closeDrawer() -> Bool {
        letGoOfDrawer()
        let wasOpen = drawerLayer.close()
        drawerLayer.advance(by: 0, over: drawerSlideTime)
        shareKeys()
        return wasOpen
    }

    // A frame on its way out as a drawer goes at once when it's opened as something else.
    private func makeRoom(for frame: WindowFrame) {
        if drawerLayer.leaving === frame {
            drawerLayer.finishLeaving()
        }
    }

    // Takes the keyboard and a held press from the drawer, so the next one doesn't start with them.
    private func letGoOfDrawer() {
        keyboard.forget(.drawer)
        heldBy = heldBy == .drawer ? nil : heldBy
    }

    /// Returns a snapshot of the open drawer, or `nil`. ``WindowSnapshot/isFront`` says whether no window is in front of
    /// it. Everything is where it's drawn, so wait for ``drawerProgress`` to be 1 before clicking on something.
    public func drawerSnapshot() -> WindowSnapshot? {
        guard let drawer else {
            return nil
        }
        let snapshot = drawer.snapshot(in: drawerLayer.bounds(of: drawer, in: drawerArea))
        return WindowSnapshot(
            title: snapshot.title, bounds: snapshot.bounds, isFront: frontWindow == nil, controls: snapshot.controls
        )
    }

    // Gives the drawer what's left of this frame's input after the windows.
    private func updateDrawer(keys: UIView.KeyUse, hasPointer: Bool, isPressed: Bool) -> [Event] {
        guard let drawer, !hasModal else {
            return []
        }
        // A press anywhere else takes the keyboard from it.
        if isPressed, !hasPointer {
            drawer.view?.clearFocus()
            return []
        }
        let (events, usedInput) = drawerLayer.update(
            in: drawerArea, keys: keys, hasPointer: hasPointer, isEscapePressed: IsKeyPressed(.escape)
        )
        tookInput = tookInput || usedInput
        listTookInput = listTookInput || drawer.view?.openPopup != nil
        return deliver(events, from: drawer)
    }

    // MARK: Windows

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
        // It's already showing, across the whole screen or at its side.
        guard window !== shell, window !== drawer else {
            return
        }
        makeRoom(for: window)
        if index(of: window) != nil {
            restore(window)
            return
        }
        window.workArea = windowArea
        window.showsMenuBar = showsMenusInWindows
        window.staysInWorkArea = keepsWindowsInWorkArea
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
        guard window.view != nil, window !== shell, window !== drawer, let parentIndex = index(of: parent),
              entries[parentIndex].parent == nil else {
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
        makeRoom(for: window)
        closeSheet(of: parent)
        // The old sheet's handler may have closed the parent, or opened something over it.
        guard let parentIndex = index(of: parent), sheet(of: parent) == nil, index(of: window) == nil else {
            return false
        }
        window.workArea = windowArea
        window.showsMenuBar = showsMenusInWindows
        window.staysInWorkArea = keepsWindowsInWorkArea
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

    /// Moves an open window to the middle of ``workArea``, and its sheet with it. It keeps its place in the order, so call
    /// ``bringToFront(_:)`` as well for one that may be covered.
    ///
    /// Use it for a button that brings back a window the player lost sight of. A window opens where it was last left, so
    /// opening one again isn't enough.
    ///
    /// - Returns: Whether it moved. A sheet doesn't, since it stays over its parent, and neither does a window that isn't open.
    @discardableResult
    public func center(_ window: WindowFrame) -> Bool {
        guard let index = index(of: window), entries[index].parent == nil else {
            return false
        }
        window.center()
        return true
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

    /// Returns whether `point` is over a showing window, the ``drawer``, or something on the ``shell``, or anywhere at all with a
    /// modal shell, so the game behind should ignore it. While `hasModal` is true, the game should ignore the
    /// pointer wherever it is.
    ///
    /// Every point counts while a popup's list is open, and for the frame that closed it: a click
    /// beside the list only closes it, wherever it lands.
    public func contains(_ point: Vector2) -> Bool {
        listTookInput || tookPointer || hasOpenPopup || window(at: point) != nil
            || drawerLayer.covers(point, in: drawerArea) || shellCovers(point)
    }

    /// Whether the front window, the drawer, or the shell has a popup's list open, which takes all input until it closes. Update
    /// the manager before a ``MenuBar`` or anything else while it is, and leave them out that frame.
    public var hasOpenPopup: Bool {
        [frontWindow, drawer, shell].contains { $0?.view?.openPopup != nil }
    }

    /// Whether the last ``update()``'s input was the front window's, the drawer's, or the shell's alone: a popup's list had it,
    /// the frame it opened or closed included, the shell's menu bar did, its content used a key, as
    /// ``UIView/tookInput`` says, or the drawer asked to close on Escape.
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
    /// A ``drawer`` gets what the windows leave, and a ``shell`` what they both do, as ``openDrawer(_:handler:)`` and
    /// ``showShell(_:modal:handler:)`` describe.
    ///
    /// When the ``InterfaceScale`` has changed since the last update, each window first moves to keep its
    /// place in the ``workArea``, so set that for the new scale before this.
    @discardableResult
    public func update() -> [Event] {
        fitShell()
        drawerLayer.advance(by: GetFrameTime(), over: drawerSlideTime)
        drawerLayer.fit(in: drawerArea)
        // A sheet goes where its parent does.
        for entry in entries where entry.parent == nil {
            entry.frame.followScale(from: entry.start)
        }
        listTookInput = hasOpenPopup
        tookInput = listTookInput
        tookPointer = false
        // The one held still hears the release. After it, a hold that ended while a menu or list had the input is over.
        if !IsMouseButtonDown(MouseButton.left), !IsMouseButtonReleased(MouseButton.left) {
            heldBy = nil
        }
        defer {
            returnFocusToFront()
            shareFocusUnderWindows()
            lastFront = frontWindow
        }
        if listTookInput {
            return updateOpenPopup()
        }
        let pointer = InterfaceScale.current.pointer
        let isPressed = IsMouseButtonPressed(MouseButton.left)
        // Settled before the windows hear anything, since a press may close the one it's on.
        let isWindowsMenuOpen = frontWindow?.hasOpenMenu == true
        let hasShellPointer = heldBy.map { $0 == .shell } ?? isShellPointer(at: pointer)
        let hasDrawerPointer = (heldBy ?? layer(at: pointer)) == .drawer
        let oldDrawer = drawer
        let drawerKeys: UIView.KeyUse = !keyboard.allows(.drawer, among: keyboardClaims) ? .none : isShellModal ? .modal : .normal
        let shellMayUseKeys = keyboard.allows(.shell, among: keyboardClaims)
        let shellKeys: UIView.KeyUse = !shellMayUseKeys ? .none : isShellModal ? .modal : .normal
        if isPressed {
            heldBy = hasDrawerPointer ? .drawer : hasShellPointer && shellCovers(pointer) ? .shell : nil
            tookPointer = heldBy != nil
        }
        // Menus shared by all come first, as an open one is over the windows. A window with its own goes first.
        let isBarFirst = !showsMenusInWindows || shell?.menuBar?.openMenu != nil
        if isBarFirst, let events = updateShellBar() {
            return events
        }
        var events = updateWindows(pointer: pointer, isPressed: isPressed)
        // One that a window's handler has just opened waits for the next frame.
        if drawer === oldDrawer {
            events += updateDrawer(keys: drawerKeys, hasPointer: hasDrawerPointer, isPressed: isPressed)
        }
        if !isBarFirst, !isWindowsMenuOpen, !tookInput, frontWindow?.menuBar?.tookInput != true, let picked = updateShellBar() {
            return events + picked
        }
        return events + updateShell(keys: shellKeys, hasPointer: hasShellPointer, isPressed: isPressed)
    }

    // While a popup's list is open, it gets everything.
    private func updateOpenPopup() -> [Event] {
        if let front = frontWindow, front.view?.openPopup != nil, let bounds = bounds(of: front) {
            return deliver(front.updateWindow(in: bounds), from: front)
        }
        if let drawer, drawer.view?.openPopup != nil {
            let (events, _) = drawerLayer.update(in: drawerArea, keys: .normal, hasPointer: true, isEscapePressed: false)
            return deliver(events, from: drawer)
        }
        guard let shell else {
            return []
        }
        return deliver(shell.updateUnframed(in: shellBounds, keys: .normal, hasPointer: true), from: shell)
    }

    private func updateWindows(pointer: Vector2, isPressed: Bool) -> [Event] {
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
        let isWaiting = front !== lastFront || !keyboard.allows(.windows, among: keyboardClaims)
        // With a modal shell there's no game to leave Tab to.
        let keys: UIView.KeyUse = isWaiting ? .none : hasModal || isShellModal ? .modal : .normal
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
        let handler = window === shell ? shellHandler
            : window === drawer ? drawerLayer.handler
            : index(of: window).flatMap { entries[$0].handler }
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

    /// Draws the ``shell``, the ``drawer``, then the showing windows from back to front. A modal window that dims what's behind it draws
    /// its theme's `overlay` over the whole screen first. A popup's open list goes over them all, and so does the shell's open menu.
    ///
    /// A host that draws its windows itself, from ``windows``, calls ``drawShell()`` and ``drawDrawer()`` before them
    /// and ``drawShellMenus()`` after.
    public func draw() {
        drawShell()
        drawDrawer()
        for entry in entries where !entry.isMinimized {
            if entry.dimsBehind {
                DrawRectangleRec(InterfaceScale.current.screenBounds, entry.frame.theme.overlay)
            }
            entry.frame.draw(in: bounds(of: entry))
        }
        if let front = frontWindow, let bounds = bounds(of: front) {
            front.drawPopup(in: bounds)
        }
        drawShellMenus()
    }

    /// Draws the shell, if one is showing, without its open menu or popup's list. ``draw()`` does it.
    public func drawShell() {
        guard let shell else {
            return
        }
        // Nothing on it lights up while the pointer is on a window, or while it waits.
        UIView.isPointerElsewhere = !(heldBy.map { $0 == .shell } ?? isShellPointer(at: InterfaceScale.current.pointer))
        defer { UIView.isPointerElsewhere = false }
        shell.drawShell(in: shellBounds)
    }

    /// Draws the drawer, if one is showing, without its popup's list. ``draw()`` does it, after the shell and before the
    /// windows.
    public func drawDrawer() {
        guard drawerLayer.shown != nil else {
            return
        }
        let isUnderMenu = shell?.menuBar?.openMenu != nil
        UIView.isPointerElsewhere = isUnderMenu || !drawerLayer.hasArrived || (heldBy ?? layer(at: InterfaceScale.current.pointer)) != .drawer
        defer { UIView.isPointerElsewhere = false }
        drawerLayer.draw(in: drawerArea)
    }

    /// Draws the shell's open menu, and the shell's or drawer's open popup's list, over the windows. ``draw()`` does it.
    public func drawShellMenus() {
        if let drawer {
            drawer.drawPopup(in: drawerLayer.bounds(of: drawer, in: drawerArea))
        }
        guard let shell else {
            return
        }
        if let strip = shell.menuBarBounds(in: shellBounds) {
            shell.menuBar?.drawOpenMenu(in: strip)
        }
        shell.drawPopup(in: shellBounds)
    }

    /// Draws the tooltip of the front window's, the drawer's, or the shell's control the pointer rests on. Call this after
    /// everything else, so nothing covers it.
    public func drawTooltip() {
        shell?.drawTooltip(in: shellBounds)
        if let drawer, drawerLayer.hasArrived {
            drawer.drawTooltip(in: drawerLayer.bounds(of: drawer, in: drawerArea))
        }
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

    // The drawer and the shell give the keyboard up to a window that comes to the front, and take their place back when
    // the last one goes.
    private func shareFocusUnderWindows() {
        for view in [drawer?.view, shell?.view].compactMap({ $0 }) {
            if frontWindow == nil {
                view.takeBackFocus()
            } else if frontWindow !== lastFront, view.focusedControl != nil || view.openPopup != nil {
                view.setFocusAside()
            }
        }
        shareMenus()
        shareKeys()
        keyboard.settle(among: keyboardClaims)
    }

    // A window leaving the front gives up the keyboard, its title edit, and an open menu.
    private static func unfocus(_ window: WindowFrame) {
        window.menuBar?.close()
        window.cancelEdit()
        window.view?.setFocusAside()
    }
}
