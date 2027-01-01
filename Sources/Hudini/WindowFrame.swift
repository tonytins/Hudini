import Foundation
import Raylib

/// A draggable window frame with a title bar, and an optional close button, minimize button,
/// toolbar, and title editing.
///
/// A frame works in one of two ways:
///
/// - **Around a ``UIView``**, made with ``WindowFrame/init(view:title:maximumTitleLength:)``. The frame
///   drives the view: ``WindowFrame/updateWindow(in:)`` handles the bar and the view and returns one list of
///   events, and `draw(in:)` draws both. The document describes the bar's toolbar items and
///   editable title, which the host reaches by name as it does the view's controls.
/// - **Around the host's own content**, made with ``WindowFrame/init(title:maximumTitleLength:theme:)``. The host
///   sets `toolbarItems` and `allowsTitleEditing`, handles `update(in:)`'s actions, and draws its
///   content over ``WindowFrame/content(in:)``.
///
/// Either way, close and minimize are requests: the frame never hides itself, and the host
/// decides what happens.
///
/// A frame around a view can also show its document's menus in a menu bar of its own, under the
/// title bar, as Windows does, when the host sets ``showsMenuBar``. Otherwise the host shows them
/// in a global ``MenuBar``, or not at all.
@MainActor
public final class WindowFrame {
    /// How tall the title bar is.
    public static let titleHeight: Int = 30

    private static let toolbarPadding: Int = 10

    private static let toolbarGap: Int = 4

    private static let margin: Int = 8

    private static let buttonRadius: Int = 6

    private static let buttonHit: Int = 20

    private static let editWidth: Int = 260

    /// How tall each of a sidebar's rows is.
    public static let sidebarRowHeight: Int = 28

    // The space around a sidebar's rows, and to the left of their text.
    private static let sidebarInset: Int = 6

    /// The size of the grip that resizes a resizable window, from its bottom-right corner.
    public static let gripSize: Float = 16

    /// How tall the menu bar under the title bar is, when the frame shows one.
    public static let menuBarHeight: Int = 24

    private let placement = WindowPlacement(titleBarHeight: WindowFrame.titleHeight)

    private let titleField: TextField

    /// The view the frame wraps, or `nil` for a frame around the host's own content.
    public let view: UIView?

    /// The window's own menu bar, holding its view's ``UIView/menus``, or `nil` for a frame around
    /// the host's own content.
    ///
    /// It's drawn under the title bar while ``showsMenuBar`` is true and it has menus. Disable and
    /// check its items through it, with ``MenuBar/setDisabled(_:named:)`` and
    /// ``MenuBar/setChecked(_:named:)``, as for a global bar.
    public let menuBar: MenuBar?

    /// Whether the window shows its document's menus in a menu bar of its own, under the title
    /// bar, as Windows does. It's off by default, for a host with a global ``MenuBar`` or no menus.
    ///
    /// The bar makes the window taller by ``menuBarHeight``, so the view keeps its size. A window
    /// whose document has no menus shows no bar. An item picked from it reaches the host as the
    /// view's `.pressed` event with the item's name, as
    /// ``WindowManager/pressMenuItem(named:)`` delivers one from a global bar, so a window's
    /// handler works under either. A ``WindowManager`` sets it on every window it opens from its
    /// own ``WindowManager/showsMenusInWindows``.
    public var showsMenuBar: Bool = false

    /// Whether this is the window in front, which has the theme's full title bar and its deepest
    /// shadow. One behind has a faded title, and close and minimize buttons that take their color under the
    /// pointer.
    ///
    /// A ``WindowManager`` sets it on its windows. A host that keeps its own sets it when another
    /// window comes in front. It only changes how the window looks.
    public var isInFront: Bool = true

    /// The look the frame draws with, including its title field. Setting it takes effect from the
    /// next draw, and keeps the window's position, title, and toolbar selection. A frame around a
    /// view passes the theme on to the view, so the window keeps one look.
    public var theme: InterfaceTheme {
        didSet {
            titleField.theme = theme.titled
            view?.theme = theme
            menuBar?.theme = theme
            shownFor = nil
        }
    }

    private var _title: String

    // The title as drawn, cut to fit the bar, worked out again only when the title or room changes.
    private var shownTitle: String = ""

    private var shownFor: String? = nil

    private var shownRoom: Float = -1.0

    // The document title field's text when its edit began, which a cancelled edit puts back.
    private var savedTitle: String = ""

    // Where a resize's press landed and what size the content had, while the grip is held.
    private var resizeStart: (pointer: Vector2, size: Vector2)?

    /// Creates a frame around the host's own content.
    ///
    /// - Parameters:
    ///   - title: The text on the title bar.
    ///   - maximumTitleLength: The most characters the title takes while the player edits it.
    ///   - theme: The colors and sizes the frame draws with.
    public convenience init(
        title: String,
        maximumTitleLength: Int = 80,
        theme: InterfaceTheme = .standard
    ) {
        self.init(title: title, maximumTitleLength: maximumTitleLength, theme: theme, view: nil)
    }

    /// Creates a frame around a view, in the view's theme.
    ///
    /// The document's `<ToolbarItem>`s go on the bar, and its `<TitleField>`, if any, makes the title
    /// editable. ``allowsTitleEditing`` and ``toolbarItems`` don't apply to a frame around a view.
    ///
    /// - Parameters:
    ///   - view: The view the window shows.
    ///   - title: The text on the bar when the document has no title field. Only the host changes it.
    ///   - maximumTitleLength: The most characters the document's title field takes.
    public convenience init(view: UIView, title: String = "", maximumTitleLength: Int = 256) {
        self.init(title: title, maximumTitleLength: maximumTitleLength, theme: view.theme, view: view)
    }

    private init(title: String, maximumTitleLength: Int, theme: InterfaceTheme, view: UIView?) {
        precondition(maximumTitleLength > 0, "maximumTitleLength must be positive")
        _title = title
        self.theme = theme
        self.view = view
        view?.showsPageRows = true
        menuBar = view.map { MenuBar(menus: $0.menus, theme: theme) }
        titleField = TextField(
            text: title,
            maximumLength: maximumTitleLength,
            fontSize: nil,
            themeSize: \.title,
            theme: theme.titled
        )
    }

    /// Something the input of a frame around the host's own content asks the host to act on.
    public enum Action: Equatable, Sendable {
        /// The close button was clicked.
        case close
        /// The toolbar item at this index was clicked.
        case toolbarItemSelected(Int)
        /// A new title was entered.
        case renamed
    }

    /// Something a frame around a view reports.
    public enum Event: Equatable, Sendable {
        /// The view, its toolbar items, or its title field reported this. A toolbar item reports
        /// `.pressed` with its name, after selecting its tab if it names one, and a submitted title
        /// `.submitted` with the title field's name.
        case view(UIView.Event)
        /// The close button was clicked. The host decides what closing means.
        case closeRequested
        /// The minimize button was clicked. The host decides where a minimized window goes.
        case minimizeRequested
    }

    /// The window's title. A frame around a view with a `<TitleField>` shows the field's text
    /// instead, which the host reaches through the view by name.
    public var title: String {
        get {
            _title
        }
        set {
            _title = newValue
            if !isEditingTitle {
                titleField.text = _title
            }
        }
    }

    /// Whether the frame has a close button. Without one, the frame reports no `.close` or
    /// `.closeRequested`, and the title and the drag area take the button's room.
    ///
    /// On a drawer it's the handle on the side that faces the game, and Escape reports `.closeRequested` too.
    public var showsCloseButton: Bool = true

    /// Whether the frame has a minimize button, beside the close button. It's off by default,
    /// since a game needs somewhere for minimized windows to go. Only a frame around a view reports
    /// it, as `.minimizeRequested`.
    public var showsMinimizeButton: Bool = false

    /// Whether the user can edit the title in place, for a frame around the host's own content.
    public var allowsTitleEditing: Bool = false

    /// Draws into the view's regions, for a frame around a view. ``draw(in:)`` calls it with each
    /// visible region's name and screen bounds, in its place among the view's controls, as
    /// ``UIView/draw(at:drawRegion:)`` does. Without it, regions draw nothing.
    ///
    /// Set it once, such as where the window's handler is made, so the window draws its regions
    /// wherever it's drawn, including by a ``WindowManager``.
    public var drawRegion: ((_ name: String, _ bounds: Rectangle) -> Void)?

    /// Draws the background of the bar across a shell's top, given its screen bounds, in place of the
    /// theme's fill and the line under it. The bar's menus and toolbar items draw over it.
    ///
    /// Use it for a look the theme doesn't have, such as a gloss. Without it, the bar has the theme's
    /// ``InterfaceTheme/titleBar`` colors. It's called for a shell with a bar, and never for a window.
    public var drawBarBackground: ((_ bounds: Rectangle) -> Void)?

    /// Draws a drawer's background, given its screen bounds, in place of its document's style or the theme. It goes
    /// under everything on the drawer, moves with it, and is cut off at its edges.
    ///
    /// It stays put while a page on the drawer scrolls. For what moves with the page, put a `<Region>` on it. It's called
    /// for a drawer, and never for a window or a shell.
    public var drawBackground: ((_ bounds: Rectangle) -> Void)?

    /// Returns a validation message for an invalid edited title, or `nil` when it is valid.
    public var validateTitle: ((String) -> String?)?

    /// Whether the user is editing the title. While editing, the keyboard is reserved for it.
    public private(set) var isEditingTitle: Bool = false

    /// The validation message shown after the user submits an invalid title.
    public private(set) var titleValidationMessage: String?

    /// The toolbar's items, ordered from left to right, for a frame around the host's own content.
    public var toolbarItems: [String] = []

    /// The selected toolbar item, or `nil` when no item is selected, for a frame around the host's
    /// own content. A frame around a view shows the items its view has selected.
    public var selectedToolbarIndex: Int?

    /// Whether a ``WindowManager`` has the window open as a sheet, which it places and drags with the
    /// sheet's parent rather than on its own.
    var isSheet = false

    /// Whether a ``WindowManager`` shows the frame as its shell: across the whole screen, with a bar only when
    /// it has something to go in it, and nothing to drag, resize, minimize, or close it by.
    var isShell = false

    /// Whether the frame is a ``WindowManager``'s drawer. The manager sets it.
    var isDrawer = false

    /// Whether the frame has no title bar, border, or title, as a shell's and a drawer's don't.
    var isUnframed: Bool {
        isShell || isDrawer
    }

    /// Whether the user is dragging the window.
    public var isDragging: Bool {
        placement.isDragging
    }

    /// Where on the screen the window may go, or `nil`, the default, for the whole screen.
    ///
    /// Leave out the room a game's HUD panels or a desktop's menu bar take, so windows can't
    /// slide under them. The title bar stays inside the area, with at least 40 pixels of it
    /// showing across, so it can always be grabbed again; the rest of the window may hang past
    /// the area's sides and bottom. A resize stops at the area's right and bottom edges.
    ///
    /// The area applies the next time the window is placed, so set it again when the screen or a
    /// panel changes size. A ``WindowManager`` sets it on every window it opens from its own
    /// `workArea`.
    public var workArea: Rectangle? {
        get { placement.area }
        set {
            placement.area = newValue
            view?.popupArea = newValue
        }
    }

    /// Whether all of the window stays in the ``workArea``, or only enough of its title bar to grab it by, the
    /// default.
    ///
    /// Turn it on when what's beside the area has to stay in sight, such as a desktop's launcher. A window larger
    /// than the area goes to its top left corner, and hangs past the other sides. A ``WindowManager`` sets it on every
    /// window it opens from ``WindowManager/keepsWindowsInWorkArea``.
    public var staysInWorkArea: Bool {
        get { placement.staysInside }
        set { placement.staysInside = newValue }
    }

    /// Moves the window along with a new ``InterfaceScale``, from its saved position or `start`.
    func followScale(from start: Vector2) {
        let bounds = place(at: start)
        placement.followScale(size: Vector2(x: bounds.width, y: bounds.height), initialOrigin: start)
    }

    /// The area the window is kept in: `workArea`, or the screen without one.
    var currentWorkArea: Rectangle {
        placement.currentArea
    }

    /// Whether the document lets the window be resized, by a grip in its bottom-right corner. Only
    /// a frame around a view can be, when its document's `<Window>` says `resizable="true"`.
    public var isResizable: Bool {
        !isShell && view?.script.window.isResizable == true
    }

    /// Whether the user is dragging the grip.
    public var isResizing: Bool {
        resizeStart != nil
    }

    /// Returns whether `point` is on the resize grip. This is always false when the window can't
    /// be resized.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - bounds: Where the window is drawn.
    public func isResizeGrip(at point: Vector2, in bounds: Rectangle) -> Bool {
        isResizable && CheckCollisionPointRec(point, Self.gripBounds(bounds))
    }

    static func gripBounds(_ bounds: Rectangle) -> Rectangle {
        Rectangle(
            x: bounds.x + bounds.width - gripSize,
            y: bounds.y + bounds.height - gripSize,
            width: gripSize,
            height: gripSize
        )
    }

    /// Starts a resize when `point` is on the grip, and reports whether it did.
    func beginResizing(at point: Vector2, in bounds: Rectangle) -> Bool {
        guard let view, isResizeGrip(at: point, in: bounds) else {
            return false
        }
        resizeStart = (point, view.windowSize)
        return true
    }

    /// Sizes the content so the grip follows the pointer, no smaller than the document allows and
    /// no larger than fits in the work area from the window's corner, and ends the resize when the
    /// button is let go. Controls follow their edge offsets.
    func resize(to point: Vector2, isHeld: Bool, in bounds: Rectangle) {
        guard let view, let start = resizeStart else {
            return
        }
        let area = currentWorkArea
        let smallest = view.script.window.minSize ?? view.script.window.size
        let width = start.size.x + point.x - start.pointer.x
        let height = start.size.y + point.y - start.pointer.y
        view.setWindowSize(Vector2(
            // The sidebar keeps its width, and the content takes the rest.
            x: max(smallest.width, min(width, area.x + area.width - bounds.x - sidebarWidth)),
            y: max(smallest.height, min(height, area.y + area.height - bounds.y - Float(Self.titleHeight) - menuBarRoom))
        ))
        if !isHeld {
            resizeStart = nil
        }
    }

    /// The area under the title bar, where the window draws its own content. For a frame around a
    /// view, ``viewBounds(in:)`` leaves out the view's menu bar and sidebar.
    public static func content(in bounds: Rectangle) -> Rectangle {
        var contentBounds = bounds
        contentBounds.y += Float(titleHeight)
        contentBounds.height = max(0.0, bounds.height - Float(titleHeight))
        return contentBounds
    }

    /// Where the view sits: under the title bar and the menu bar, if shown, and beside its
    /// document's sidebar, if any. This is ``content(in:)`` for a frame with neither.
    public func viewBounds(in bounds: Rectangle) -> Rectangle {
        var content = underBars(in: bounds)
        content.x += sidebarWidth
        content.width = max(0, content.width - sidebarWidth)
        return content
    }

    /// Whether the menu bar is showing: ``showsMenuBar`` is on and the bar has menus.
    public var hasMenuBar: Bool {
        if isShell {
            return menuBar.map { !$0.menus.isEmpty || !$0.statusItems.isEmpty } ?? false
        }
        return showsMenuBar && !(menuBar?.menus.isEmpty ?? true)
    }

    // How tall the bar across a shell's or drawer's top is: as tall as a title bar for toolbar items, as a menu bar for
    // menus alone, or 0 with neither.
    private var topBarHeight: Float {
        if !itemTitles.isEmpty {
            return Float(Self.titleHeight)
        }
        return hasMenuBar ? Float(Self.menuBarHeight) : 0
    }

    private func topBar(in bounds: Rectangle) -> Rectangle {
        Rectangle(x: bounds.x, y: bounds.y, width: bounds.width, height: min(topBarHeight, bounds.height))
    }

    /// Returns where the menu bar sits, across the window under the title bar, or `nil` when it
    /// isn't showing.
    ///
    /// - Parameter bounds: Where the window is drawn.
    public func menuBarBounds(in bounds: Rectangle) -> Rectangle? {
        guard hasMenuBar else {
            return nil
        }
        if isShell {
            var strip = topBar(in: bounds)
            if !itemTitles.isEmpty {
                strip.width = max(0, toolBounds(bounds, 0).x - Float(Self.margin) - strip.x)
            }
            return strip
        }
        var strip = Self.content(in: bounds)
        strip.height = min(menuBarRoom, strip.height)
        return strip
    }

    // How tall the menu bar is, or 0 when it isn't showing.
    private var menuBarRoom: Float {
        hasMenuBar ? Float(Self.menuBarHeight) : 0
    }

    // The area under the title bar and the menu bar, which the sidebar and the view share.
    private func underBars(in bounds: Rectangle) -> Rectangle {
        if isUnframed {
            let height = topBar(in: bounds).height
            return Rectangle(x: bounds.x, y: bounds.y + height, width: bounds.width, height: bounds.height - height)
        }
        var area = Self.content(in: bounds)
        area.y += menuBarRoom
        area.height = max(0, area.height - menuBarRoom)
        return area
    }

    // How wide the view's sidebar is, or 0 without one.
    private var sidebarWidth: Float {
        view?.script.sidebar?.width ?? 0
    }

    /// The bounds of the sidebar down the window's left, under the title bar, or `nil` when the
    /// view's document has none.
    func sidebarBounds(in bounds: Rectangle) -> Rectangle? {
        guard sidebarWidth > 0 else {
            return nil
        }
        var strip = underBars(in: bounds)
        strip.width = min(sidebarWidth, strip.width)
        return strip
    }

    /// The bounds of the sidebar row at `index`, which may run past the sidebar's bottom.
    func sidebarRowBounds(in bounds: Rectangle, _ index: Int) -> Rectangle? {
        guard let strip = sidebarBounds(in: bounds) else {
            return nil
        }
        let inset = Float(Self.sidebarInset)
        return Rectangle(
            x: strip.x + inset,
            y: strip.y + inset + Float(index * Self.sidebarRowHeight),
            width: max(0, strip.width - (inset * 2)),
            height: Float(Self.sidebarRowHeight)
        )
    }

    // The index of the pane whose row is at `point`, when the row is shown in full.
    private func paneRow(at point: Vector2, in bounds: Rectangle) -> Int? {
        guard let strip = sidebarBounds(in: bounds), let panes = view?.script.sidebar?.panes else {
            return nil
        }
        return panes.indices.first { index in
            guard let row = sidebarRowBounds(in: bounds, index), row.y + row.height <= strip.y + strip.height else {
                return false
            }
            return CheckCollisionPointRec(point, row)
        }
    }

    /// Returns bounds at the saved position or `start`, kept within reach in the `workArea`.
    ///
    /// - Parameters:
    ///   - size: The window's size, title bar included.
    ///   - start: Where its corner goes until it's dragged.
    public func place(size: Vector2, at start: Vector2) -> Rectangle {
        placement.bounds(size: size, initialOrigin: start)
    }

    /// Returns bounds that fit the view, its sidebar, the title bar, and the menu bar, if shown, at
    /// the saved position or `start`, kept within reach in the `workArea`. A frame around the
    /// host's own content has no size of its own, so use ``place(size:at:)`` for one.
    public func place(at start: Vector2) -> Rectangle {
        let size = view?.windowSize ?? .zero
        return place(size: Vector2(x: size.x + sidebarWidth, y: size.y + Float(Self.titleHeight) + menuBarRoom), at: start)
    }

    // Moves the window to the middle of its work area.
    func center() {
        let bounds = place(at: .zero)
        placement.center(size: Vector2(x: bounds.width, y: bounds.height))
    }

    // MARK: Toolbar items and title

    // The items' titles, from the document for a frame around a view.
    private var itemTitles: [String] {
        view.map { $0.script.toolbarItems.map(\.title) } ?? toolbarItems
    }

    private func isItemSelected(_ index: Int) -> Bool {
        guard let view else {
            return selectedToolbarIndex == index
        }
        return view.isSelected(named: view.script.toolbarItems[index].name)
    }

    // Whether a press on the item moves the window, since the item has nothing else to do: it's
    // already selected. Around a view, only a tab's item is sure to do nothing then.
    private func dragsByItem(_ index: Int) -> Bool {
        guard let view else {
            return selectedToolbarIndex == index
        }
        return view.script.toolbarItems[index].tab != nil && isItemSelected(index)
    }

    private func isItemDisabled(_ index: Int) -> Bool {
        guard let view else {
            return false
        }
        return view.isDisabled(named: view.script.toolbarItems[index].name)
    }

    // The document's title field, when it can be edited now.
    private var editableField: UIScript.TitleField? {
        guard !isShell, let view, let field = view.script.titleField, !view.isDisabled(named: field.name) else {
            return nil
        }
        return field
    }

    private var isTitleEditable: Bool {
        view == nil ? allowsTitleEditing : editableField != nil
    }

    // What the bar shows as the title, and whether that's the field's placeholder.
    var displayedTitle: (text: String, isPlaceholder: Bool) {
        guard let view, let field = view.script.titleField else {
            return (_title, false)
        }
        let text = view.text(named: field.name) ?? ""
        if text.isEmpty, let placeholder = field.placeholder {
            return (placeholder, true)
        }
        return (text, false)
    }

    // MARK: Input

    /// Starts a drag on the title bar or selected toolbar item, but not on the close or minimize
    /// button, an unselected toolbar item, or an editable title. A frame around a view drags from
    /// the selected tab's item, and none of its others, since those report a click.
    ///
    /// - Parameters:
    ///   - point: Where the press landed, in screen coordinates.
    ///   - bounds: Where the window is drawn.
    /// - Returns: Whether a drag started.
    public func beginDragging(at point: Vector2, within bounds: Rectangle) -> Bool {
        isDragHandle(at: point, in: bounds) && placement.beginDragging(at: point, within: bounds)
    }

    /// Whether a press at `point` drags the window, rather than pressing something on the bar or
    /// landing under it.
    func isDragHandle(at point: Vector2, in bounds: Rectangle) -> Bool {
        let toolbarIndex = toolAt(point, bounds)
        if isCloseButton(at: point, in: bounds)
            || isMinimizeButton(at: point, in: bounds)
            || (toolbarIndex >= 0 && !dragsByItem(toolbarIndex))
            || (isTitleEditable && CheckCollisionPointRec(point, titleBounds(bounds))) {
            return false
        }
        return CheckCollisionPointRec(point, Self.barBounds(bounds))
    }

    /// The title bar of a window drawn at `bounds`.
    static func barBounds(_ bounds: Rectangle) -> Rectangle {
        Rectangle(x: bounds.x, y: bounds.y, width: bounds.width, height: min(Float(titleHeight), bounds.height))
    }

    /// Starts a drag from a point that may be off the window's own bar, as from its sheet's.
    func startDragging(from point: Vector2, within bounds: Rectangle) {
        placement.startDragging(from: point, within: bounds)
    }

    /// Moves the window with the pointer while the button is held, and lets it go when it isn't.
    ///
    /// - Parameters:
    ///   - point: The pointer, in screen coordinates.
    ///   - isHeld: Whether the button is still held.
    ///   - windowSize: The window's size, title bar included.
    public func drag(to point: Vector2, isHeld: Bool, windowSize: Vector2) {
        placement.drag(to: point, isHeld: isHeld, windowSize: windowSize)
    }

    /// For a window nothing else drags: starts a drag on a press on the bar, and moves the window
    /// while the button is held. Returns whether the window is being dragged.
    public func followPointer(in bounds: Rectangle) -> Bool {
        let mouse = InterfaceScale.current.pointer
        if !isDragging, IsMouseButtonPressed(MouseButton.left) {
            _ = beginDragging(at: mouse, within: bounds)
        }
        if isDragging {
            drag(
                to: mouse,
                isHeld: IsMouseButtonDown(MouseButton.left),
                windowSize: Vector2(x: bounds.width, y: bounds.height)
            )
        }
        return isDragging
    }

    /// Returns whether `point` is on the close button. This is always false when the frame has none.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - bounds: Where the window is drawn.
    public func isCloseButton(at point: Vector2, in bounds: Rectangle) -> Bool {
        closeButtonBounds(in: bounds).map { CheckCollisionPointRec(point, $0) } ?? false
    }

    /// Returns whether `point` is on the minimize button. This is always false when the frame has
    /// none.
    ///
    /// - Parameters:
    ///   - point: The point to test, in screen coordinates.
    ///   - bounds: Where the window is drawn.
    public func isMinimizeButton(at point: Vector2, in bounds: Rectangle) -> Bool {
        showsMinimizeButton && !isUnframed && CheckCollisionPointRec(point, buttonBounds(bounds, slot: showsCloseButton ? 1 : 0))
    }

    /// Drops an edit of the title, as closing the window does. A frame around a view puts its title
    /// field's text back as it was.
    public func cancelEdit() {
        if isEditingTitle, let view, let field = view.script.titleField {
            view.setText(savedTitle, named: field.name)
        }
        isEditingTitle = false
        titleField.setFocused(false)
        titleValidationMessage = nil
        titleField.text = _title
    }

    /// Takes this frame's clicks on the bar, and the typing while the title is edited, and returns
    /// anything the host should act on. This is for a frame around the host's own content; a frame
    /// around a view uses ``updateWindow(in:)``.
    ///
    /// Call it before the window's own input: while `isEditingTitle` was true at the start of the
    /// frame, the keyboard was the title's, and the window should leave Enter and Escape alone.
    ///
    /// Escape cancels a title edit. raylib also closes the window on Escape by default, so call
    /// `SetExitKey(.null)` after `InitWindow` when titles are editable.
    public func update(in bounds: Rectangle) -> WindowFrame.Action? {
        let mouse = InterfaceScale.current.pointer
        let pressed = IsMouseButtonPressed(MouseButton.left)
        if isEditingTitle {
            return updateEdit(bounds, mouse, pressed)
        }
        if !pressed {
            return nil
        }
        if isCloseButton(at: mouse, in: bounds) {
            return .close
        }
        let tool = toolAt(mouse, bounds)
        if tool >= 0 {
            return selectedToolbarIndex == tool ? nil : .toolbarItemSelected(tool)
        }
        if allowsTitleEditing, CheckCollisionPointRec(mouse, titleBounds(bounds)) {
            titleField.text = _title
            titleField.setFocused(true)
            titleValidationMessage = nil
            isEditingTitle = true
        }
        return nil
    }

    /// Handles this frame's input for the whole window, for a frame made with a view: the menu
    /// bar, if shown, then dragging, the bar's buttons, toolbar items, and title field, then the
    /// view in the content area.
    ///
    /// While the menu bar takes the input, such as while one of its menus is open, nothing else in
    /// the window does. An item picked from it reports as the view's `.pressed` with its name.
    ///
    /// While a popup's list is open, it takes the input instead, the menu bar's included.
    ///
    /// While the title is being edited, the keyboard is the title's. A click on one of the window's
    /// toolbar items keeps the edit, so an item such as Go can act on what was typed, which the
    /// view's ``UIView/text(named:)`` returns. Escape or a click anywhere else puts the old text back. raylib
    /// also closes the window on Escape by default, so call `SetExitKey(.null)` after `InitWindow`.
    ///
    /// Enter and Escape press the `default` and `cancel` buttons of the document's forms, except while
    /// the title is being edited.
    public func updateWindow(in bounds: Rectangle) -> [Event] {
        updateWindow(in: bounds, keys: .normal)
    }

    /// Updates as ``updateWindow(in:)`` does, with only the keys that are the window's content's: none that
    /// were pressed before it came to the front, and Tab always when it's modal.
    func updateWindow(in bounds: Rectangle, keys: UIView.KeyUse) -> [Event] {
        guard let view else {
            preconditionFailure("updateWindow(in:) needs a frame made with init(view:)")
        }
        let content = viewBounds(in: bounds)
        let corner = Vector2(x: content.x, y: content.y)
        // An open list takes everything, the title bar's and menus' input included.
        if view.openPopup != nil {
            return view.update(at: corner).map(Event.view)
        }
        view.forgetInput()
        // An edit that ends this frame still had the key that ended it.
        let wasEditingTitle = isEditingTitle
        if hasMenuBar {
            let picked = updateMenuBar(.current(), in: bounds)
            if menuBar?.tookInput == true {
                return picked
            }
        }
        if !isSheet {
            _ = followPointer(in: bounds)
        }
        var events: [Event] = []
        let pointer = InterfaceScale.current.pointer
        var gripHasPointer = false
        if IsMouseButtonPressed(MouseButton.left) {
            if beginResizing(at: pointer, in: bounds) {
                gripHasPointer = true
            } else {
                events += press(at: pointer, in: bounds)
            }
        }
        if isResizing {
            resize(to: pointer, isHeld: IsMouseButtonDown(MouseButton.left), in: bounds)
            gripHasPointer = true
        }
        if isEditingTitle {
            events += takeTitleTyping()
        }
        // The grip sits over the content, so while it has the pointer the view sees none of it.
        guard !gripHasPointer else {
            return events
        }
        // Worked out again, since a resize above may have moved it.
        let placed = viewBounds(in: bounds)
        events += view.update(at: Vector2(x: placed.x, y: placed.y), keys: wasEditingTitle ? .none : keys)
            .map(Event.view)
        return events
    }

    /// Hands a frame of input to the menu bar, if shown, keeping its drop-downs in the work area,
    /// and reports a picked item as the view's `.pressed`. A press that opens or picks from the
    /// bar drops a title edit, as a press anywhere else in the window does.
    func updateMenuBar(_ input: MenuBar.Input, in bounds: Rectangle) -> [Event] {
        guard let menuBar, let strip = menuBarBounds(in: bounds) else {
            return []
        }
        menuBar.dropDownArea = currentWorkArea
        let picked = menuBar.update(input, in: strip)
        if menuBar.tookInput, input.isPressed {
            cancelEdit()
        }
        return picked.map { [.view(.pressed(control: $0))] } ?? []
    }

    /// Whether the window's menu bar has a menu open, which takes every press until it closes.
    var hasOpenMenu: Bool {
        hasMenuBar && menuBar?.openMenu != nil
    }

    /// Applies a press at `point` to the bar of a frame around a view.
    func press(at point: Vector2, in bounds: Rectangle) -> [Event] {
        if isMinimizeButton(at: point, in: bounds) {
            cancelEdit()
            return [.minimizeRequested]
        }
        if isCloseButton(at: point, in: bounds) {
            cancelEdit()
            return [.closeRequested]
        }
        let tool = toolAt(point, bounds)
        if tool >= 0, let view {
            // The selected tab's item only drags the window.
            guard !isItemDisabled(tool), !dragsByItem(tool) else {
                return []
            }
            // The edit stays, so the item can act on what was typed. An item that names a tab
            // selects it, and still reports the press, so the host can follow it.
            let item = view.script.toolbarItems[tool]
            return [.view(view.choosePage(item.name) ?? .pressed(control: item.name))]
        }
        if let field = editableField, CheckCollisionPointRec(point, titleBounds(bounds)) {
            if !isEditingTitle {
                beginTitleEdit(field)
            }
            return []
        }
        cancelEdit()
        if let view, let sidebar = view.script.sidebar, let row = paneRow(at: point, in: bounds) {
            return [view.choosePage(sidebar.panes[row].name)].compactMap { $0.map(Event.view) }
        }
        return []
    }

    private func beginTitleEdit(_ field: UIScript.TitleField) {
        guard let view else {
            return
        }
        view.clearFocus()
        savedTitle = view.text(named: field.name) ?? ""
        titleField.text = savedTitle
        titleField.setFocused(true)
        titleValidationMessage = nil
        isEditingTitle = true
    }

    private func takeTitleTyping() -> [Event] {
        if IsKeyPressed(KeyboardKey.escape) {
            cancelEdit()
            return []
        }
        if titleField.takeTyping() {
            titleValidationMessage = nil
            if let view, let field = view.script.titleField {
                view.setText(titleField.text, named: field.name)
            }
        }
        guard IsKeyPressed(KeyboardKey.enter) || IsKeyPressed(KeyboardKey.kpEnter) else {
            return []
        }
        return submitTitleEdit()
    }

    /// Ends a title field's edit with what was typed, unless `validateTitle` refuses it, and
    /// reports it as the view's `.submitted` under the field's name.
    func submitTitleEdit() -> [Event] {
        guard isEditingTitle, let view, let field = view.script.titleField else {
            return []
        }
        let edited = titleField.text.trimmingCharacters(in: .whitespacesAndNewlines)
        titleValidationMessage = validateTitle?(edited)
        if titleValidationMessage != nil {
            return []
        }
        isEditingTitle = false
        titleField.setFocused(false)
        view.setText(edited, named: field.name)
        return [.view(.submitted(control: field.name, text: edited))]
    }

    /// Replaces what a title edit holds, as typing does, for tests that have no keyboard.
    func typeTitle(_ text: String) {
        titleField.text = text
        if let view, let field = view.script.titleField {
            view.setText(text, named: field.name)
        }
    }

    // MARK: Shells and drawers

    /// Handles this frame's input for a shell or drawer at `bounds`, apart from a shell's menu bar's, which
    /// the ``WindowManager`` shares with its windows.
    ///
    /// - Parameters:
    ///   - bounds: Where it's drawn.
    ///   - keys: The keys that are its own.
    ///   - hasPointer: Whether the pointer is on it, rather than something over it.
    func updateUnframed(in bounds: Rectangle, keys: UIView.KeyUse, hasPointer: Bool) -> [Event] {
        guard let view else {
            return []
        }
        var events: [Event] = []
        if view.openPopup == nil, hasPointer, IsMouseButtonPressed(MouseButton.left) {
            events += press(at: InterfaceScale.current.pointer, in: bounds)
        }
        let content = viewBounds(in: bounds)
        return events + view.update(at: Vector2(x: content.x, y: content.y), keys: keys, hasPointer: hasPointer)
            .map(Event.view)
    }

    /// Whether `point` is on something a shell at `bounds` shows: its bar, its sidebar, or its view.
    func shellShows(_ point: Vector2, in bounds: Rectangle) -> Bool {
        let content = viewBounds(in: bounds)
        return CheckCollisionPointRec(point, topBar(in: bounds))
            || sidebarBounds(in: bounds).map { CheckCollisionPointRec(point, $0) } == true
            || view?.containsPoint(point, origin: Vector2(x: content.x, y: content.y)) == true
    }

    /// Draws a shell without its open menu, which goes over the windows.
    func drawShell(in bounds: Rectangle) {
        guard let view else {
            return
        }
        let content = viewBounds(in: bounds)
        view.draw(at: Vector2(x: content.x, y: content.y), drawRegion: drawRegion ?? { _, _ in })
        drawSidebar(in: bounds)
        drawTopBar(in: bounds)
    }

    // How far a drawer's handle reaches past the side that faces the game, and how tall it is and how far down.
    private static let handleSize = (width: Float(20), height: Float(40))
    private static let handleTop: Float = 14

    /// The room a drawer's handle takes beside it, or 0 without one.
    var handleRoom: Float {
        showsCloseButton ? Self.handleSize.width : 0
    }

    /// Where a drawer's handle is, outside the side of `bounds` that faces the game, or `nil` without one. A short
    /// drawer has a short one.
    func handleBounds(in bounds: Rectangle) -> Rectangle? {
        guard showsCloseButton else {
            return nil
        }
        let top = min(Self.handleTop, max(0, bounds.height - Self.handleSize.height))
        return Rectangle(
            x: view?.script.drawer?.edge == .right ? bounds.x - Self.handleSize.width : bounds.x + bounds.width,
            y: bounds.y + top,
            width: Self.handleSize.width,
            height: min(Self.handleSize.height, bounds.height)
        )
    }

    /// Where what closes the frame is: a window's close button, a drawer's handle, or `nil` for neither.
    func closeButtonBounds(in bounds: Rectangle) -> Rectangle? {
        if isDrawer {
            return handleBounds(in: bounds)
        }
        return showsCloseButton && !isShell ? buttonBounds(bounds, slot: 0) : nil
    }

    // A tab in the drawer's colors with an arrow toward the edge it goes out by.
    private func drawHandle(of bounds: Rectangle, isOnLeft: Bool, style: UIScript.Style?) {
        guard let handle = handleBounds(in: bounds) else {
            return
        }
        // Its far corners are under the drawer, which is drawn over it.
        let tuck = theme.cornerRadius(for: handle) + 1
        let tab = Rectangle(x: isOnLeft ? handle.x - tuck : handle.x, y: handle.y, width: handle.width + tuck, height: handle.height)
        let words = style?.textColor ?? theme.text
        let fill = style?.backgroundColor ?? theme.panel
        let isLit = CheckCollisionPointRec(UIView.drawingPointer, handle)
        theme.fillRectangle(tab, isLit ? InterfaceTheme.pointedAt(fill, text: words) : fill)
        theme.outlineRectangle(tab, style?.borderColor ?? theme.border)
        let center = Vector2(x: (handle.x + (handle.width / 2)).rounded(), y: (handle.y + (handle.height / 2)).rounded())
        let (tip, tail): (Float, Float) = isOnLeft ? (-3, 2) : (3, -2)
        for end: Float in [-5, 5] {
            Shape.line(Vector2(x: center.x + tip, y: center.y), Vector2(x: center.x + tail, y: center.y + end), words)
        }
    }

    /// Draws a drawer: its handle, its background, its view, its bar, and a line along the side that faces the game.
    func drawDrawer(in bounds: Rectangle) {
        guard let view else {
            return
        }
        let style = view.drawerStyle
        let isOnLeft = view.script.drawer?.edge != .right
        drawHandle(of: bounds, isOnLeft: isOnLeft, style: style)
        Clip.begin(bounds)
        defer { Clip.end() }
        if let drawBackground {
            drawBackground(bounds)
            InterfaceScale.restore()
            Clip.restore()
        } else if let color = style?.backgroundColor {
            Shape.fill(bounds, color)
        } else {
            theme.fillDrawer(bounds)
        }
        let content = viewBounds(in: bounds)
        view.draw(at: Vector2(x: content.x, y: content.y), drawRegion: drawRegion ?? { _, _ in })
        drawTopBar(in: bounds)
        Shape.strip(
            Rectangle(x: isOnLeft ? bounds.x + bounds.width - 1 : bounds.x, y: bounds.y, width: 1, height: bounds.height),
            style?.borderColor ?? theme.border,
            keepsFarSide: isOnLeft
        )
    }

    // The bar across a shell's or drawer's top, when it has toolbar items or menus.
    private func drawTopBar(in bounds: Rectangle) {
        let bar = topBar(in: bounds)
        guard bar.height > 0 else {
            return
        }
        if let drawBarBackground {
            drawBarBackground(bar)
            InterfaceScale.restore()
            Clip.restore()
        } else {
            theme.fillShellBar(bar)
            Shape.strip(Rectangle(x: bar.x, y: bar.y + bar.height - 1, width: bar.width, height: 1), theme.border)
        }
        drawToolbar(in: bounds, titleColor: theme.titleText)
        if let menuBar, let strip = menuBarBounds(in: bounds) {
            menuBar.drawTitles(in: strip)
        }
    }

    // MARK: Drawing

    /// Draws the window's background, border, and title bar, and for a frame around a view, the
    /// menu bar, if shown, and the view in the content area, with `drawRegion` drawing into its
    /// regions. A frame around the host's own content leaves the host to draw over the area
    /// ``content(in:)`` returns.
    ///
    /// An open menu drops down over the window and past its edges, over anything drawn before it.
    public func draw(in bounds: Rectangle) {
        theme.drawWindowShadow(under: bounds, isInFront: isInFront)
        drawBar(in: bounds)
        if let view {
            let strip = menuBarBounds(in: bounds)
            if let strip {
                let bottom = (strip.y + strip.height).rounded(.towardZero) - 1
                Shape.line(Vector2(x: strip.x.rounded(.towardZero), y: bottom), Vector2(x: (strip.x + strip.width).rounded(.towardZero), y: bottom), theme.border)
            }
            drawSidebar(in: bounds)
            let content = viewBounds(in: bounds)
            view.draw(at: Vector2(x: content.x, y: content.y), drawRegion: drawRegion ?? { _, _ in })
            if isResizable {
                drawGrip(in: bounds)
            }
            if let strip, let menuBar {
                menuBar.dropDownArea = currentWorkArea
                menuBar.draw(in: strip)
            }
        }
    }

    // Six dots in a triangle against the bottom-right corner, as VentureOS draws its grip, in the
    // accent while the pointer is on it or dragging it.
    private func drawGrip(in bounds: Rectangle) {
        let grip = Self.gripBounds(bounds)
        let color = isResizing || CheckCollisionPointRec(UIView.drawingPointer, grip) ? theme.accent : theme.secondaryText
        let right = Int(clamping: grip.x + grip.width) - 4
        let bottom = Int(clamping: grip.y + grip.height) - 4
        for row in 0..<3 {
            for column in 0...row {
                Shape.fill(Rectangle(x: Float(right - (column * 4) - 1), y: Float(bottom - ((row - column) * 4) - 1), width: 2, height: 2), color)
            }
        }
    }

    // The sidebar's shade, a line between it and the content, and a row per pane, the selected one
    // filled and in the accent, as toolbar items are. Rows past the bottom aren't drawn, and a title
    // too long for its row ends in an ellipsis.
    private func drawSidebar(in bounds: Rectangle) {
        guard let view, let panes = view.script.sidebar?.panes, let strip = sidebarBounds(in: bounds) else {
            return
        }
        theme.fillSidebar(strip, radius: isShell ? 0 : theme.cornerRadius(for: bounds))
        let edge = (strip.x + strip.width).rounded(.towardZero)
        Shape.line(Vector2(x: edge, y: strip.y.rounded(.towardZero)), Vector2(x: edge, y: (strip.y + strip.height).rounded(.towardZero)), theme.border)
        if !isShell {
            theme.outlineRectangle(bounds, theme.border)
        }
        let mouse = UIView.drawingPointer
        Clip.begin(strip)
        defer { Clip.end() }
        for (index, pane) in panes.enumerated() {
            guard let row = sidebarRowBounds(in: bounds, index), row.y + row.height <= strip.y + strip.height else {
                break
            }
            let isSelected = view.isSelected(named: pane.name)
            if isSelected {
                theme.fillRectangle(row, theme.chosenTab)
            }
            let color = if isSelected {
                theme.chosenTabText
            } else if CheckCollisionPointRec(mouse, row) {
                theme.text
            } else {
                theme.secondaryText
            }
            let room = row.width - Float(Self.sidebarInset * 2)
            theme.drawText(theme.fitted(pane.title, size: theme.textSizes.body, in: room), x: Int(clamping: row.x) + Self.sidebarInset, y: Int(clamping: row.y + ((row.height - Float(theme.textSizes.body)) / 2)), size: theme.textSizes.body, color: color)
        }
        if let index = panes.firstIndex(where: { $0.name == view.ringedControl }), let row = sidebarRowBounds(in: bounds, index) {
            drawRing(around: row)
        }
    }

    // The mark of the tab or sidebar row with the keyboard, as a control's.
    private func drawRing(around item: Rectangle) {
        theme.outlineRectangle(UIView.focusRing(around: item), theme.accent, thickness: UIView.focusRingThickness)
    }

    /// Draws the tooltip of the view's control the pointer rests on, for a frame around a view.
    /// Call this after drawing every window, so nothing covers it.
    public func drawTooltip(in bounds: Rectangle) {
        let content = viewBounds(in: bounds)
        view?.drawTooltip(at: Vector2(x: content.x, y: content.y))
    }

    /// Draws the open list of the view's popup, if any, for a frame around a view. Call this after
    /// drawing every window, so nothing covers it. ``WindowManager/draw()`` does it for its windows.
    public func drawPopup(in bounds: Rectangle) {
        let content = viewBounds(in: bounds)
        view?.drawPopup(at: Vector2(x: content.x, y: content.y))
    }

    private func drawBar(in bounds: Rectangle) {
        let mouse = UIView.drawingPointer
        theme.fillPanel(bounds)
        var bar = bounds
        bar.height = Float(WindowFrame.titleHeight)
        theme.fillTitleBar(bar, isInFront: isInFront)
        let edge = (bounds.y + Float(WindowFrame.titleHeight)).rounded(.towardZero)
        Shape.line(Vector2(x: bounds.x.rounded(.towardZero), y: edge), Vector2(x: (bounds.x + bounds.width).rounded(.towardZero), y: edge), theme.border)
        theme.outlineRectangle(bounds, theme.border)
        if showsCloseButton {
            drawButton(in: buttonBounds(bounds, slot: 0), fill: theme.closeButton, mark: theme.closeMark, mouse: mouse, isClose: true)
        }
        if showsMinimizeButton {
            drawButton(in: buttonBounds(bounds, slot: showsCloseButton ? 1 : 0), fill: theme.minimizeButton, mark: theme.minimizeMark, mouse: mouse, isClose: false)
        }
        let titleColor = isInFront ? theme.titleText : theme.backTitleText
        drawToolbar(in: bounds, titleColor: titleColor)
        let title = titleBounds(bounds)
        if isEditingTitle {
            titleField.draw(in: title)
            if let titleValidationMessage {
                theme.drawText(titleValidationMessage, x: Int(clamping: title.x), y: Int(clamping: bounds.y + Float(WindowFrame.titleHeight) + 2), size: theme.textSizes.problem, color: theme.error)
            }
            return
        }
        let displayed = displayedTitle
        let shown = shown(displayed.text, in: title.width)
        let width = theme.titled.textWidth(of: shown, size: theme.textSizes.title)
        let shownColor = if displayed.isPlaceholder {
            isInFront ? theme.quietTitleText : theme.backTitleText
        } else if isTitleEditable, CheckCollisionPointRec(mouse, title) {
            theme.accent
        } else {
            titleColor
        }
        theme.titled.drawText(shown, x: Int(clamping: title.x + ((title.width - Float(width)) / 2)), y: Int(clamping: bounds.y + Float((WindowFrame.titleHeight - theme.textSizes.title) / 2)), size: theme.textSizes.title, color: shownColor)
    }

    // The toolbar's items, the selected one filled.
    private func drawToolbar(in bounds: Rectangle, titleColor: Color) {
        let mouse = UIView.drawingPointer
        let titles = itemTitles
        for i in 0..<titles.count {
            let item = toolBounds(bounds, i)
            let isSelected = isItemSelected(i)
            if isSelected {
                theme.fillRectangle(item, theme.chosenTab)
            }
            let color = if isItemDisabled(i) {
                Fade(theme.secondaryText, 0.5)
            } else if isSelected {
                theme.chosenTabText
            } else if CheckCollisionPointRec(mouse, item) {
                titleColor
            } else {
                isInFront ? theme.quietTitleText : theme.backTitleText
            }
            var (title, inset) = (titles[i], WindowFrame.toolbarPadding)
            if isDrawer {
                // In the middle of its share of the bar, and cut short when that's too narrow for it.
                title = theme.fitted(title, size: theme.textSizes.body, in: item.width - 4)
                inset = Int(clamping: (item.width - Float(theme.textWidth(of: title, size: theme.textSizes.body))) / 2)
            }
            theme.drawText(title, x: Int(clamping: item.x) + inset, y: Int(clamping: item.y + ((item.height - Float(theme.textSizes.body)) / 2)), size: theme.textSizes.body, color: color)
        }
        if let view, let index = view.script.toolbarItems.firstIndex(where: { $0.name == view.ringedControl }) {
            drawRing(around: toolBounds(bounds, index))
        }
    }

    // A colored dot, as macOS has it: marked with an x for close, or a dash for minimize, while the
    // pointer is over it.
    private func drawButton(in button: Rectangle, fill: Color, mark: Color, mouse: Vector2, isClose: Bool) {
        let half = Float(WindowFrame.buttonHit / 2)
        let center = Vector2(x: (button.x + half).rounded(.towardZero), y: (button.y + half).rounded(.towardZero))
        let isHovered = CheckCollisionPointRec(mouse, button)
        DrawCircleV(center, Float(WindowFrame.buttonRadius), isInFront || isHovered ? fill : ScrollBar.blend(theme.backTitleBar, theme.secondaryText, 0.35))
        guard isHovered else {
            return
        }
        if isClose {
            Shape.line(Vector2(x: center.x - 3, y: center.y - 3), Vector2(x: center.x + 3, y: center.y + 3), mark)
            Shape.line(Vector2(x: center.x - 3, y: center.y + 3), Vector2(x: center.x + 3, y: center.y - 3), mark)
        } else {
            Shape.line(Vector2(x: center.x - 3, y: center.y), Vector2(x: center.x + 4, y: center.y), mark)
        }
    }

    private func updateEdit(_ bounds: Rectangle, _ mouse: Vector2, _ pressed: Bool) -> WindowFrame.Action? {
        if IsKeyPressed(KeyboardKey.escape) || (pressed && !CheckCollisionPointRec(mouse, titleBounds(bounds))) {
            cancelEdit()
            return nil
        }
        if titleField.takeTyping() {
            titleValidationMessage = nil
        }
        if !IsKeyPressed(KeyboardKey.enter), !IsKeyPressed(KeyboardKey.kpEnter) {
            return nil
        }
        let edited = titleField.text.trimmingCharacters(in: .whitespacesAndNewlines)
        titleValidationMessage = validateTitle?(edited)
        if titleValidationMessage != nil {
            return nil
        }
        _title = edited
        isEditingTitle = false
        titleField.setFocused(false)
        return .renamed
    }

    // The title as it fits the room, cut with an ellipsis when it doesn't; kept until either changes.
    private func shown(_ text: String, in room: Float) -> String {
        if shownFor == text, shownRoom == room {
            return shownTitle
        }
        (shownFor, shownRoom) = (text, room)
        shownTitle = theme.titled.fitted(text, size: theme.textSizes.title, in: room)
        return shownTitle
    }

    // The close button sits in the first slot at the bar's left, and the minimize button after it,
    // or in the first slot when there's no close button.
    func buttonBounds(_ bounds: Rectangle, slot: Int) -> Rectangle {
        Rectangle(
            x: bounds.x + Float(Self.margin) - 2 + Float(slot * Self.buttonHit),
            y: bounds.y + Float((Self.titleHeight - Self.buttonHit) / 2),
            width: Float(Self.buttonHit),
            height: Float(Self.buttonHit)
        )
    }

    // The title sits between the buttons, if any, and the toolbar: centred in the window when it
    // fits there, as macOS has it, and otherwise in all the room between them.
    func titleBounds(_ bounds: Rectangle) -> Rectangle {
        let buttonCount = (showsCloseButton ? 1 : 0) + (showsMinimizeButton ? 1 : 0)
        let buttonRoom = buttonCount > 0 ? Float(buttonCount * WindowFrame.buttonHit) + Float(WindowFrame.margin) : 0.0
        let left = bounds.x + Float(WindowFrame.margin) + buttonRoom
        let right = itemTitles.count > 0 ? toolBounds(bounds, 0).x - Float(WindowFrame.margin) : bounds.x + bounds.width - Float(WindowFrame.margin)
        let between = max(0.0, right - left)
        let side = max(left - bounds.x, bounds.x + bounds.width - right)
        let centred = max(0.0, bounds.width - (side * 2))
        let wanted = isEditingTitle ? WindowFrame.editWidth : theme.titled.textWidth(of: displayedTitle.text, size: theme.textSizes.title)
        let (x, room) = centred >= Float(wanted) ? (bounds.x + ((bounds.width - centred) / 2), centred) : (left, between)
        return Rectangle(x: x, y: bounds.y + 3, width: room, height: Float(WindowFrame.titleHeight - 6))
    }

    /// How wide each item of a drawer's bar is: the same for all while that's enough for the widest, and otherwise by
    /// how much each one needs.
    ///
    /// - Parameters:
    ///   - wanted: What each item needs for its title.
    ///   - room: What they share.
    static func sharedWidths(of wanted: [Float], in room: Float) -> [Float] {
        let room = max(0, room)
        let total = wanted.reduce(0, +)
        let share = room / Float(max(1, wanted.count))
        guard total > 0, let widest = wanted.max(), widest > share else {
            return wanted.map { _ in share }
        }
        return wanted.map { $0 / total * room }
    }

    private func toolAt(_ point: Vector2, _ bounds: Rectangle) -> Int {
        for i in 0..<itemTitles.count {
            if CheckCollisionPointRec(point, toolBounds(bounds, i)) {
                return i
            }
        }
        return -1
    }

    // The items run leftward from the bar's right end, the last first, as the button row does. A drawer has no title
    // beside them, so there they fill the bar.
    func toolBounds(_ bounds: Rectangle, _ index: Int) -> Rectangle {
        let titles = itemTitles
        if isDrawer, titles.indices.contains(index) {
            let gaps = Float((titles.count - 1) * Self.toolbarGap)
            let widths = Self.sharedWidths(
                of: titles.map { Float(theme.textWidth(of: $0, size: theme.textSizes.body) + (Self.toolbarPadding * 2)) },
                in: bounds.width - Float(Self.toolbarGap * 2) - gaps
            )
            let before = widths[..<index].reduce(0, +) + Float((index + 1) * Self.toolbarGap)
            return Rectangle(x: bounds.x + before, y: bounds.y + 4, width: widths[index], height: Float(Self.titleHeight - 8))
        }
        var right = bounds.x + bounds.width - Float(WindowFrame.margin)
        for i in stride(from: titles.count - 1, through: 0, by: -1) {
            let width = theme.textWidth(of: titles[i], size: theme.textSizes.body) + (WindowFrame.toolbarPadding * 2)
            if i == index {
                return Rectangle(x: right - Float(width), y: bounds.y + 4, width: Float(width), height: Float(WindowFrame.titleHeight - 8))
            }
            right -= Float(width + WindowFrame.toolbarGap)
        }
        return Rectangle()
    }
}
