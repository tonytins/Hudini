import Raylib

/// One control as it stands at one moment: what it is, where it is on the screen, and its state.
///
/// A snapshot is for a tool that reads the screen, such as a script or an agent checking a game,
/// that needs to know what's shown and where to click without reading pixels. It's made from the
/// same reads a host uses, such as ``UIView/text(named:)`` and ``UIView/isDisabled(named:)``, so it
/// never disagrees with them. It also lists what's in an instance, which a host can't read by name. Hudini only makes it: writing it anywhere is the game's choice.
///
/// Its places are in the screen's pixels, where a click goes, even with the interface drawn larger. Take
/// it inside ``InterfaceScale/apply(_:)`` for that, and give one of your own
/// ``InterfaceScale/pixels(under:)``.
public struct ControlSnapshot: Equatable, Sendable {
    /// What a control is: one of a document's elements, written as its element is with a
    /// lowercase first letter, or a part of a window's frame.
    public enum Kind: String, Equatable, Sendable {
        /// A `<Text>`.
        case text
        /// A `<FormattedText>`.
        case formattedText
        /// A `<Button>`.
        case button
        /// A `<Checkbox>`.
        case checkbox
        /// A `<Popup>`: its button, whose list is open while ``ControlSnapshot/visibleRows`` has any.
        case popup
        /// A `<TextField>`.
        case textField
        /// A `<TextArea>`.
        case textArea
        /// A `<List>`.
        case list
        /// A `<Slider>`.
        case slider
        /// A `<ProgressBar>`.
        case progressBar
        /// A `<Region>`, which the host draws into.
        case region
        /// A `<Grid>`. Its controls follow it, each in its cell.
        case grid
        /// A window's close button.
        case closeButton
        /// A window's minimize button.
        case minimizeButton
        /// A window's title, where the title bar shows it.
        case title
        /// A document's `<TitleField>`, the title bar's editable title.
        case titleField
        /// A `<ToolbarItem>` on the title bar.
        case toolbarItem
        /// A `<Pane>`'s row in its window's sidebar.
        case sidebarRow
        /// A menu's title in a window's own menu bar.
        case menu
    }

    /// A row of a list, or of a popup's open list, that's in view.
    public struct Row: Equatable, Sendable {
        /// Its place in the list, from 0.
        public let index: Int
        /// The row's whole text, even when some of its lines are scrolled out of view.
        public let text: String
        /// Where its lines in view are on the screen. A click in the middle lands on the row.
        public let bounds: Rectangle

        /// Creates a row. Each parameter sets the property of the same name.
        ///
        /// - Parameters:
        ///   - index: Its place in the list.
        ///   - text: Its text.
        ///   - bounds: Where it is on the screen.
        public init(index: Int, text: String, bounds: Rectangle) {
            self.index = index
            self.text = text
            self.bounds = bounds
        }
    }

    /// The most rows a list's snapshot carries. ``rowCount`` says how many it has.
    public static let maximumRows = 100

    /// The control's name in its document. A part of a frame with no name of its own, such as the
    /// close button, is named after its kind.
    public let name: String
    /// What the control is.
    public let kind: Kind
    /// Where it is on the screen.
    public let bounds: Rectangle
    /// The part of ``bounds`` in view, where a click can reach it. It's all of it, except on a scrolling
    /// page, which cuts off what's past its edge. It has no size for a control that's scrolled away, which
    /// ``UIView/scrollIntoView(_:)`` brings back.
    public let visibleBounds: Rectangle
    /// The text it shows or holds, or `nil` for none. A secure text field's is always `nil`.
    public let text: String?
    /// A slider's or progress bar's value, or `nil` for any other control.
    public let value: Float?
    /// A list's or popup's first ``maximumRows`` rows, or none for any other control.
    public let rows: [String]
    /// The rows of a list that are in view, from the top, with where each is, or none for any other
    /// control or a list that isn't shown. A popup has them only while its list is open. They may be
    /// past the ones ``rows`` has room for.
    public let visibleRows: [Row]
    /// How many rows a list or popup has, or `nil` for any other control.
    public let rowCount: Int?
    /// The chosen row of a selectable list or a popup, from 0, or `nil` for none.
    public let selectedRow: Int?
    /// Whether it draws and takes input: the host hasn't hidden it, it's in the selected tab and
    /// pane, and its container has room for it. A control that isn't shown is still listed.
    public let isShown: Bool
    /// Whether the host disabled it. A popup with no rows counts as disabled.
    public let isDisabled: Bool
    /// Whether it's selected: a toggled button, a checked checkbox, the selected tab's toolbar item, or the selected
    /// pane's sidebar row.
    public let isSelected: Bool
    /// Whether it has the keyboard.
    public let isFocused: Bool

    /// Creates a snapshot of a control. Each parameter sets the property of the same name. Those after
    /// `bounds` can be left out.
    ///
    /// - Parameters:
    ///   - name: The control's name.
    ///   - kind: What the control is.
    ///   - bounds: Where it is on the screen.
    ///   - visibleBounds: The part of it in view, or `nil` for all of it.
    ///   - text: The text it shows or holds.
    ///   - value: A slider's or progress bar's value.
    ///   - rows: A list's rows, of which only the first ``maximumRows`` are kept.
    ///   - visibleRows: The rows of a list that are in view.
    ///   - rowCount: How many rows a list has.
    ///   - selectedRow: The chosen row of a selectable list.
    ///   - isShown: Whether it draws and takes input.
    ///   - isDisabled: Whether the host disabled it.
    ///   - isSelected: Whether it's selected.
    ///   - isFocused: Whether it has the keyboard.
    public init(
        name: String,
        kind: Kind,
        bounds: Rectangle,
        visibleBounds: Rectangle? = nil,
        text: String? = nil,
        value: Float? = nil,
        rows: [String] = [],
        visibleRows: [Row] = [],
        rowCount: Int? = nil,
        selectedRow: Int? = nil,
        isShown: Bool = true,
        isDisabled: Bool = false,
        isSelected: Bool = false,
        isFocused: Bool = false
    ) {
        self.name = name
        self.kind = kind
        self.bounds = bounds
        self.visibleBounds = visibleBounds ?? bounds
        self.text = text
        self.value = value
        self.rows = Array(rows.prefix(Self.maximumRows))
        self.visibleRows = visibleRows
        self.rowCount = rowCount
        self.selectedRow = selectedRow
        self.isShown = isShown
        self.isDisabled = isDisabled
        self.isSelected = isSelected
        self.isFocused = isFocused
    }
}

/// One window as it stands at one moment: its title, where it is, and its controls.
///
/// See ``ControlSnapshot`` for what a snapshot is for.
public struct WindowSnapshot: Equatable, Sendable {
    /// The title the title bar shows: the title field's text, or its placeholder while it's
    /// empty, in a document with one.
    public let title: String
    /// Where the window is on the screen, title bar included.
    public let bounds: Rectangle
    /// Whether it's the window in front, which takes the input.
    public let isFront: Bool
    /// Whether it's minimized, and so not drawn.
    public let isMinimized: Bool
    /// Whether it's modal, holding all input while it's open.
    public let isModal: Bool
    /// The place in the list of windows of the window this one is a sheet over, or `nil` when it's not
    /// a sheet. That window's controls take no input until the sheet closes.
    public let parentIndex: Int?
    /// The frame's parts, then the view's controls, in its document's order. A minimized window
    /// has none, since nothing of it can be clicked.
    public let controls: [ControlSnapshot]

    /// Creates a snapshot of a window. Each parameter sets the property of the same name.
    ///
    /// - Parameters:
    ///   - title: The title the title bar shows.
    ///   - bounds: Where the window is on the screen.
    ///   - isFront: Whether it's the window in front.
    ///   - isMinimized: Whether it's minimized.
    ///   - isModal: Whether it's modal.
    ///   - parentIndex: The place in the list of the window it's a sheet over.
    ///   - controls: The frame's parts and the view's controls.
    public init(
        title: String,
        bounds: Rectangle,
        isFront: Bool = false,
        isMinimized: Bool = false,
        isModal: Bool = false,
        parentIndex: Int? = nil,
        controls: [ControlSnapshot] = []
    ) {
        self.title = title
        self.bounds = bounds
        self.isFront = isFront
        self.isMinimized = isMinimized
        self.isModal = isModal
        self.parentIndex = parentIndex
        self.controls = controls
    }
}

extension UIView {
    /// Returns a snapshot of every control in the view, in its document's order, for a view whose
    /// corner is at `origin`.
    ///
    /// Controls that aren't shown are listed too, with ``ControlSnapshot/isShown`` off. Visuals
    /// aren't listed, since they take no input. What's in an instance has the name its events have, such as
    /// `mail/icon`. The title field is the frame's, so a
    /// ``WindowFrame`` lists it.
    public func snapshot(at origin: Vector2) -> [ControlSnapshot] {
        controlSnapshots(at: origin).map(\.inPixels)
    }

    // The same, in the interface's units.
    fileprivate func controlSnapshots(at origin: Vector2) -> [ControlSnapshot] {
        script.controls.map { control in
            snapshot(of: control, at: origin)
        }
    }

    private func snapshot(of control: UIScript.Control, at origin: Vector2) -> ControlSnapshot {
        let name = control.name
        let list = lists[name]
        let field = textFields[name]
        let isSecret = field?.isSecure == true
        let place = rectangle(of: name, at: origin) ?? Rectangle(x: origin.x, y: origin.y, width: 0, height: 0)
        let popupRows = control.type == .popup ? popups[name]?.rows : nil
        let openRows = popupRows == nil ? nil : openRowBounds(named: name, at: origin)
        let shownPart = visibleBounds(named: name, at: origin) ?? place
        // A list's rows are cut off with it on a scrolling page. A popup's open list isn't on the page.
        let listRows = list?.visibleItems(in: place)
            .map { (index: $0.index, bounds: Clip.shared(by: $0.bounds, shownPart)) }
            .filter { $0.bounds.height > 0 }
        let visibleRows = isShown(name) ? openRows ?? listRows ?? [] : []
        let titles = popupRows?.map(\.title) ?? list?.items
        return ControlSnapshot(
            name: name,
            kind: ControlSnapshot.Kind(control.type),
            bounds: place,
            visibleBounds: shownPart,
            text: isSecret || list != nil ? nil : shownText(of: name),
            value: values[name],
            rows: titles ?? [],
            visibleRows: visibleRows.map { row in
                ControlSnapshot.Row(index: row.index, text: titles?[row.index] ?? "", bounds: row.bounds)
            },
            rowCount: titles?.count,
            selectedRow: popupRows?.firstIndex { $0.name == popups[name]?.pickedName } ?? list?.selectedIndex,
            isShown: isShown(name),
            isDisabled: isOff(name) || popupRows?.isEmpty == true,
            isSelected: selectedNames.contains(name),
            isFocused: focusedControl == name
        )
    }
}

extension WindowFrame {
    /// Returns a snapshot of the window drawn at `bounds`: its close button, or a drawer's handle, its
    /// minimize button, its title or title field, its toolbar items, its sidebar's rows, its menu bar's menus, then its
    /// view's controls.
    ///
    /// ``WindowManager/snapshot()`` adds whether the window is in front, minimized, or modal.
    public func snapshot(in bounds: Rectangle) -> WindowSnapshot {
        let controls = frameSnapshot(in: bounds) + viewSnapshot(in: bounds)
        return WindowSnapshot(
            title: displayedTitle.text,
            bounds: InterfaceScale.current.pixels(under: bounds),
            controls: controls.map(\.inPixels)
        )
    }

    private func frameSnapshot(in bounds: Rectangle) -> [ControlSnapshot] {
        var parts: [ControlSnapshot] = []
        if let button = closeButtonBounds(in: bounds) {
            parts.append(ControlSnapshot(name: "closeButton", kind: .closeButton, bounds: button))
        }
        if showsMinimizeButton, !isUnframed {
            let slot = showsCloseButton ? 1 : 0
            parts.append(ControlSnapshot(name: "minimizeButton", kind: .minimizeButton, bounds: buttonBounds(bounds, slot: slot)))
        }
        if !isUnframed {
            parts.append(titleSnapshot(in: bounds))
        }
        parts += toolbarSnapshot(in: bounds)
        parts += sidebarSnapshot(in: bounds)
        parts += menuSnapshot(in: bounds)
        return parts
    }

    private func titleSnapshot(in bounds: Rectangle) -> ControlSnapshot {
        let area = titleBounds(bounds)
        guard let view, let field = view.script.titleField else {
            return ControlSnapshot(name: "title", kind: .title, bounds: area, text: title)
        }
        return ControlSnapshot(
            name: field.name,
            kind: .titleField,
            bounds: area,
            text: view.text(named: field.name) ?? "",
            isDisabled: view.isDisabled(named: field.name),
            isFocused: isEditingTitle
        )
    }

    private func toolbarSnapshot(in bounds: Rectangle) -> [ControlSnapshot] {
        guard let view else {
            return toolbarItems.indices.map { index in
                ControlSnapshot(
                    name: toolbarItems[index],
                    kind: .toolbarItem,
                    bounds: toolBounds(bounds, index),
                    text: toolbarItems[index],
                    isSelected: selectedToolbarIndex == index
                )
            }
        }
        return view.script.toolbarItems.enumerated().map { index, item in
            ControlSnapshot(
                name: item.name,
                kind: .toolbarItem,
                bounds: toolBounds(bounds, index),
                text: item.title,
                isDisabled: view.isDisabled(named: item.name),
                isSelected: view.isSelected(named: item.name),
                isFocused: view.focusedControl == item.name
            )
        }
    }

    // A row that runs past the sidebar's bottom isn't drawn in full, and takes no clicks.
    private func sidebarSnapshot(in bounds: Rectangle) -> [ControlSnapshot] {
        guard let view, let strip = sidebarBounds(in: bounds), let panes = view.script.sidebar?.panes else {
            return []
        }
        return panes.enumerated().compactMap { index, pane in
            guard let row = sidebarRowBounds(in: bounds, index) else {
                return nil
            }
            return ControlSnapshot(
                name: pane.name,
                kind: .sidebarRow,
                bounds: row,
                text: pane.title,
                isShown: row.y + row.height <= strip.y + strip.height,
                isSelected: view.isSelected(named: pane.name),
                isFocused: view.focusedControl == pane.name
            )
        }
    }

    private func menuSnapshot(in bounds: Rectangle) -> [ControlSnapshot] {
        guard let menuBar, let bar = menuBarBounds(in: bounds) else {
            return []
        }
        return menuBar.menus.enumerated().map { index, menu in
            ControlSnapshot(
                name: menu.name,
                kind: .menu,
                bounds: menuBar.titleBounds(index, in: bar),
                text: menu.title,
                isSelected: menuBar.openMenu == index
            )
        }
    }

    private func viewSnapshot(in bounds: Rectangle) -> [ControlSnapshot] {
        guard let view else {
            return []
        }
        let content = viewBounds(in: bounds)
        return view.controlSnapshots(at: Vector2(x: content.x, y: content.y))
    }
}

extension ControlSnapshot {
    /// This snapshot with its places in the screen's pixels rather than the interface's units.
    @MainActor
    fileprivate var inPixels: ControlSnapshot {
        let scale = InterfaceScale.current
        guard scale != .normal else {
            return self
        }
        return ControlSnapshot(
            name: name,
            kind: kind,
            bounds: scale.pixels(under: bounds),
            visibleBounds: scale.pixels(under: visibleBounds),
            text: text,
            value: value,
            rows: rows,
            visibleRows: visibleRows.map { Row(index: $0.index, text: $0.text, bounds: scale.pixels(under: $0.bounds)) },
            rowCount: rowCount,
            selectedRow: selectedRow,
            isShown: isShown,
            isDisabled: isDisabled,
            isSelected: isSelected,
            isFocused: isFocused
        )
    }
}

extension ControlSnapshot.Kind {
    init(_ type: UIScript.ControlType) {
        switch type {
        case .text: self = .text
        case .formattedText: self = .formattedText
        case .button: self = .button
        case .checkbox: self = .checkbox
        case .popup: self = .popup
        case .textField: self = .textField
        case .textArea: self = .textArea
        case .list: self = .list
        case .slider: self = .slider
        case .progressBar: self = .progressBar
        case .region: self = .region
        case .grid: self = .grid
        }
    }
}
