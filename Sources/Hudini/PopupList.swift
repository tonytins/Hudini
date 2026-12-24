import Raylib

/// A choice in a `<Popup>`'s list, which the host supplies with ``UIView/setRows(_:named:)``.
public struct PopupRow: Equatable, Sendable {
    /// What a pick reports, unique in its list. The player never sees it.
    public var name: String

    /// The row's text, which the button also shows while the row is picked.
    public var title: String

    /// A smaller second line, such as what the choice does or why it's disabled, or `nil` for none.
    public var detail: String?

    /// Text at the row's right, such as a price, or `nil` for none.
    public var figure: String?

    /// The name of a style whose text color the figure takes, from the document or its appearance, or
    /// `nil` for the popup's own.
    public var figureStyle: String?

    /// Whether the row is shown but can't be picked.
    public var isDisabled: Bool

    /// Creates a row. Each parameter sets the property of the same name.
    ///
    /// - Parameters:
    ///   - name: What a pick reports.
    ///   - title: The row's text.
    ///   - detail: A smaller second line.
    ///   - figure: Text at the row's right.
    ///   - figureStyle: The name of a style for the figure's color.
    ///   - isDisabled: Whether the row can't be picked.
    public init(
        name: String,
        title: String,
        detail: String? = nil,
        figure: String? = nil,
        figureStyle: String? = nil,
        isDisabled: Bool = false
    ) {
        self.name = name
        self.title = title
        self.detail = detail
        self.figure = figure
        self.figureStyle = figureStyle
        self.isDisabled = isDisabled
    }
}

/// A `<Popup>`'s rows, which one is picked, and where its open list and its rows go.
///
/// It measures through a closure and is given the area to stay in, so it works without a window.
struct PopupList {
    /// The room between the list's edge and its rows.
    static let padding: Float = 4
    /// The room at each end of a row.
    static let rowPadding: Float = 8
    /// The least room between a row's words and its figure.
    static let figureGap: Float = 16
    /// The room between the picked row's tick and the words.
    static let tickGap: Float = 6
    /// The room above a row's words and below them.
    static let rowMargin: Float = 4
    static let detailGap: Float = 2

    /// The most rows shown at once. A longer list scrolls, rather than filling the screen and covering
    /// its own button.
    static let maximumShownRows = 12

    /// The sizes the list is laid out with.
    struct Metrics {
        var titleSize: Int
        var detailSize: Int
        var barWidth: Float
        /// Returns a text's width at a size.
        var width: (_ text: String, _ size: Int) -> Int

        /// The room at a row's left for the picked row's tick.
        var tickRoom: Float {
            Float(titleSize) + PopupList.tickGap
        }
    }

    /// Where an open list is, and how much of it shows.
    struct Layout: Equatable {
        var bounds: Rectangle
        var rowHeight: Float
        /// How many rows fit at once.
        var shownCount: Int
        /// The first row in view.
        var first: Int
        /// Whether some rows don't fit, so the list has a scroll bar.
        var isScrolling: Bool
        var barWidth: Float
        var rowCount: Int

        /// Where the rows are scrolled to, for the scroll bar.
        var position: ScrollBar.Position {
            ScrollBar.Position(first: first, last: rowCount - shownCount, shown: shownCount)
        }

        /// The row under a point, or `nil` for none.
        func row(at point: Vector2) -> Int? {
            visibleRows.first { rowBounds($0).map { CheckCollisionPointRec(point, $0) } ?? false }
        }

        /// The rows in view.
        var visibleRows: Range<Int> {
            first..<min(rowCount, first + shownCount)
        }

        /// Where a row is, or `nil` when it's scrolled out of view.
        func rowBounds(_ index: Int) -> Rectangle? {
            guard visibleRows.contains(index) else {
                return nil
            }
            return Rectangle(
                x: bounds.x + PopupList.padding,
                y: bounds.y + PopupList.padding + (Float(index - first) * rowHeight),
                width: max(0, bounds.width - (PopupList.padding * 2) - (isScrolling ? barWidth : 0)),
                height: rowHeight
            )
        }
    }

    /// The rows, top to bottom. New ones keep the highlight on the row with the same name.
    var rows: [PopupRow] = [] {
        didSet {
            let name = highlighted.flatMap { oldValue.indices.contains($0) ? oldValue[$0].name : nil }
            highlighted = name.flatMap { name in rows.firstIndex { $0.name == name } }
        }
    }

    /// The name of the picked row. It's kept while no row has it, so it can be set before the rows.
    var pickedName: String?

    /// The row the keys and pointer are on while the list is open.
    private(set) var highlighted: Int?

    // The first row in view, before it's held to what the list's size allows.
    private var firstRow = 0

    /// The picked row's place, or `nil` when nothing's picked or no row has its name.
    var pickedIndex: Int? {
        pickedName.flatMap { name in rows.firstIndex { $0.name == name } }
    }

    // The part of a row the wheel has turned past, so a trackpad's small steps add up.
    private var pendingWheelRows: Float = 0
    private static let rowsPerWheelNotch: Float = 2

    /// Readies the list to open with the picked row highlighted and in view.
    ///
    /// - Parameter highlightsFirst: Whether the first row is highlighted when nothing's picked, for a
    ///   list opened from the keyboard.
    mutating func prepareToOpen(highlightsFirst: Bool = false) {
        highlighted = pickedIndex ?? (highlightsFirst ? 0 : nil)
        firstRow = pickedIndex ?? 0
        pendingWheelRows = 0
    }

    /// Forgets the highlight once the list closes.
    mutating func close() {
        highlighted = nil
    }

    /// Highlights a row, scrolling the list just far enough to show it.
    mutating func highlight(_ index: Int, in layout: Layout) {
        guard rows.indices.contains(index) else {
            return
        }
        highlighted = index
        firstRow = min(max(layout.first, index - layout.shownCount + 1), index)
    }

    /// Scrolls to put a row at the top, or as near as the list's end allows.
    mutating func scroll(toRow row: Int) {
        firstRow = max(0, row)
    }

    /// Scrolls by a wheel reading. Positive values go up, as raylib's do.
    mutating func scroll(byWheel movement: Float, in layout: Layout) {
        guard movement.isFinite else {
            return
        }
        pendingWheelRows += movement * Self.rowsPerWheelNotch
        let whole = pendingWheelRows.rounded(.towardZero)
        pendingWheelRows -= whole
        firstRow = max(0, min(layout.first - Int(clamping: whole), layout.position.last))
    }

    /// Moves the highlight for a key: a row, a page, to an end, or to the next row whose title starts
    /// with a letter. It stops at the ends, and disabled rows take it too, so their reason can be read.
    mutating func move(_ key: PopupInput.Key, in layout: Layout) {
        let last = rows.count - 1
        let page = max(1, layout.shownCount - 1)
        let target: Int? = switch key {
        case .up: (highlighted ?? rows.count) - 1
        case .down: (highlighted ?? -1) + 1
        case .pageUp: (highlighted ?? 0) - page
        case .pageDown: (highlighted ?? 0) + page
        case .home: 0
        case .end: last
        case let .character(character): next(startingWith: character)
        case .pick, .close: nil
        }
        if let target {
            highlight(max(0, min(target, last)), in: layout)
        }
    }

    private func next(startingWith character: Character) -> Int? {
        let start = (highlighted ?? -1) + 1
        let letter = character.lowercased()
        return rows.indices.map { (start + $0) % rows.count }.first { rows[$0].title.lowercased().hasPrefix(letter) }
    }

    /// How tall every row is: two lines when any row has a detail, or one.
    func rowHeight(_ metrics: Metrics) -> Float {
        let hasDetail = rows.contains { $0.detail != nil }
        return Float(metrics.titleSize) + (hasDetail ? Self.detailGap + Float(metrics.detailSize) : 0) + (Self.rowMargin * 2)
    }

    /// How wide the list is with every row's words shown whole, leaving out a scroll bar.
    func naturalWidth(_ metrics: Metrics) -> Float {
        let widest = rows.map { row -> Float in
            let title = metrics.width(row.title, metrics.titleSize)
            let detail = row.detail.map { metrics.width($0, metrics.detailSize) } ?? 0
            let figure = row.figure.map { Self.figureGap + Float(metrics.width($0, metrics.titleSize)) } ?? 0
            return Float(max(title, detail)) + figure
        }.max() ?? 0
        return widest + metrics.tickRoom + (Self.rowPadding * 2) + (Self.padding * 2)
    }

    /// Places the open list by its button: under it, above it when there's only room there, or as near
    /// to under it as fits when there's room for neither.
    ///
    /// - Parameters:
    ///   - button: Where the button is on the screen.
    ///   - area: The part of the screen to stay in, or `nil` for no limit.
    ///   - naturalWidth: What ``naturalWidth(_:)`` returned, which a caller keeps, since it measures.
    ///   - metrics: The sizes to lay it out with.
    func layout(by button: Rectangle, in area: Rectangle?, naturalWidth: Float, metrics: Metrics) -> Layout {
        let rowHeight = rowHeight(metrics)
        let edges = Self.padding * 2
        // Even an area too short for one row shows one, so the list can still be used.
        var fitting = Self.maximumShownRows
        if let area {
            fitting = max(1, min(fitting, Int(clamping: ((area.height - edges) / rowHeight).rounded(.down))))
        }
        let shownCount = min(rows.count, fitting)
        let isScrolling = shownCount < rows.count
        let height = (Float(shownCount) * rowHeight) + edges
        var width = max(button.width, naturalWidth + (isScrolling ? metrics.barWidth : 0))
        var x = button.x
        var y = button.y + button.height
        if let area {
            width = min(width, area.width)
            x = max(area.x, min(x, area.x + area.width - width))
            let bottom = area.y + area.height
            if y + height > bottom || y < area.y {
                let above = button.y - height
                let fitsAbove = above >= area.y && button.y <= bottom
                y = fitsAbove ? above : max(area.y, min(y, bottom - height))
            }
        }
        return Layout(
            bounds: Rectangle(x: x, y: y, width: width, height: height),
            rowHeight: rowHeight,
            shownCount: shownCount,
            first: max(0, min(firstRow, rows.count - shownCount)),
            isScrolling: isScrolling,
            barWidth: metrics.barWidth,
            rowCount: rows.count
        )
    }
}

/// One frame of input for an open popup list, read from raylib by ``current()`` or made by a test.
struct PopupInput {
    enum Key: Equatable {
        case up, down, pageUp, pageDown, home, end
        /// Enter or Space.
        case pick
        /// Escape or Tab.
        case close
        case character(Character)
    }

    var pointer = Vector2.zero
    var isPressed = false
    var isDown = false
    var wheel: Float = 0
    var time: Double = 0
    var keys: [Key] = []

    private static let namedKeys: [(KeyboardKey, Key)] = [
        (.up, .up), (.down, .down), (.pageUp, .pageUp), (.pageDown, .pageDown), (.home, .home), (.end, .end),
        (.enter, .pick), (.kpEnter, .pick), (.space, .pick), (.escape, .close), (.tab, .close),
    ]

    /// Reads this frame's input. It empties raylib's queue of typed characters, so what's typed at the
    /// list never lands in a text field afterward.
    @MainActor
    static func current() -> PopupInput {
        var input = PopupInput(
            pointer: InterfaceScale.current.pointer,
            isPressed: IsMouseButtonPressed(.left),
            isDown: IsMouseButtonDown(.left),
            wheel: GetMouseWheelMove(),
            time: GetTime()
        )
        for (key, named) in namedKeys {
            let repeats = named != .pick && named != .close
            if IsKeyPressed(key) || (repeats && IsKeyPressedRepeat(key)) {
                input.keys.append(named)
            }
        }
        while let character = GetCharPressed() {
            if character != " " {
                input.keys.append(.character(Character(character)))
            }
        }
        return input
    }
}
