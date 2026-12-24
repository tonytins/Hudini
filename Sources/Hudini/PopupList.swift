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
    /// The room above a row's words and below them.
    private static let rowMargin: Float = 4
    private static let detailGap: Float = 2

    /// The sizes the list is laid out with.
    struct Metrics {
        var titleSize: Int
        var detailSize: Int
        var barWidth: Float
        /// Returns a text's width at a size.
        var width: (_ text: String, _ size: Int) -> Int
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

    /// Readies the list to open: the picked row is highlighted and in view, or the first.
    mutating func prepareToOpen() {
        highlighted = pickedIndex
        firstRow = pickedIndex ?? 0
    }

    /// Forgets the highlight once the list closes.
    mutating func close() {
        highlighted = nil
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
        return widest + (Self.rowPadding * 2) + (Self.padding * 2)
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
        var fitting = rows.count
        if let area {
            fitting = max(1, Int(clamping: ((area.height - edges) / rowHeight).rounded(.down)))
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
