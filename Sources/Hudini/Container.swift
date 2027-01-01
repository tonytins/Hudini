import Raylib

/// Something in a document that holds controls, and visuals where it allows them, and says where
/// each goes.
///
/// A ``UIScript/Grid`` places its controls in cells, and a ``UIScript/Stack`` places its contents in
/// a row or column. A ``UIScript/Tab`` or ``UIScript/Pane`` leaves them where the document puts them,
/// and only switches whether they show, a ``UIScript/Form`` leaves them too, and only groups
/// them, and a ``UIScript/Scroll`` moves them all together, as a ``UIScript/Instance`` does. ``UIView`` asks a container to lay out what it holds, so a new kind of container only has
/// to answer that.
public protocol Container: Sendable {
    /// The names of the controls, visuals, and other containers it holds, in document order.
    var contents: [String] { get }

    /// Says where everything it holds goes.
    ///
    /// - Parameters:
    ///   - items: What's known of each of ``contents``, in the same order.
    ///   - width: How wide the container is. A tab, pane, or form has no bounds of its own, so it
    ///     gets the view's window size.
    ///   - height: How tall it is, or `nil` to take what its contents need.
    func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout
}

/// What a ``Container`` needs to know of something it holds to give it a place.
public struct ContainerItem {
    /// Its own width, or `nil` when it takes what the container gives it.
    public let width: Float?

    /// Whether it takes any room. One the host hid doesn't.
    public let isShown: Bool

    /// Works out how tall it is at a width, such as text that wraps.
    public let height: (_ width: Float) -> Float

    /// Creates an item. Each parameter sets the property of the same name.
    ///
    /// - Parameters:
    ///   - width: Its own width, or `nil` for the container's choice.
    ///   - isShown: Whether it takes any room.
    ///   - height: Works out how tall it is at a width.
    public init(width: Float? = nil, isShown: Bool = true, height: @escaping (_ width: Float) -> Float) {
        self.width = width
        self.isShown = isShown
        self.height = height
    }
}

/// Where a ``Container`` puts everything it holds.
public struct ContainerLayout: Sendable, Equatable {
    /// The container's size, with the height its contents need when it was given none.
    public let size: UIScript.Size

    /// Where each of its contents goes, in order.
    public let placements: [ContentPlacement]

    /// Creates a layout. Each parameter sets the property of the same name.
    ///
    /// - Parameters:
    ///   - size: The container's size.
    ///   - placements: Where each of its contents goes.
    public init(size: UIScript.Size, placements: [ContentPlacement]) {
        self.size = size
        self.placements = placements
    }
}

/// Where a ``Container`` puts one of its contents.
public enum ContentPlacement: Sendable, Equatable {
    /// Where the content's own frame in the document says, as in a tab, pane, or form.
    case own

    /// At this rectangle, relative to the container's top-left corner, as a grid's cell.
    case at(Rectangle)

    /// Not shown, because the host hid it, or because it doesn't fit, as a grid's control whose cell
    /// falls outside a grid that shrank.
    case hidden
}

/// A container that only groups what it holds, whose contents keep their own frames.
private func ownLayout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
    ContainerLayout(
        size: UIScript.Size(width: width, height: height ?? 0),
        placements: Array(repeating: .own, count: items.count)
    )
}

extension UIScript.Tab: Container {
    /// A tab's contents keep their own frames.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        ownLayout(items, width: width, height: height)
    }
}

extension UIScript.Pane: Container {
    /// A pane's contents keep their own frames.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        ownLayout(items, width: width, height: height)
    }
}

extension UIScript.Form: Container {
    /// A form's contents keep their own frames.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        ownLayout(items, width: width, height: height)
    }
}

extension UIScript.Scroll: Container {
    /// A page's contents keep their own frames, which the view measures from the page's corner.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        ownLayout(items, width: width, height: height)
    }
}

extension UIScript.Instance: Container {
    /// A scene's contents keep their own frames, which the view measures from the instance's corner.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        ownLayout(items, width: width, height: height)
    }
}

extension UIScript.Grid: Container {
    /// A grid's controls go in their cells, and one whose cell doesn't fit is hidden. A control the
    /// host hid keeps its cell, so the rest stay put. Without a height, the grid ends at the row of
    /// the last one shown.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        let lastShown = items.lastIndex { $0.isShown }
        let needed = lastShown.map { index in
            columns(across: width) > 0 ? cell(at: index, width: width).y + cellSize.height : 0
        }
        let size = UIScript.Size(width: width, height: height ?? needed ?? 0)
        let fits = capacity(width: size.width, height: size.height)
        return ContainerLayout(
            size: size,
            placements: items.indices.map { $0 < fits ? .at(cell(at: $0, width: width)) : .hidden }
        )
    }
}

extension UIScript.Stack: Container {
    /// A stack's contents go one after another, and a hidden one leaves no gap. The stack is as tall
    /// as they need, whatever `height` says.
    public func layout(_ items: [ContainerItem], width: Float, height: Float?) -> ContainerLayout {
        switch axis {
        case .vertical: column(items, width: width)
        case .horizontal: row(items, width: width)
        }
    }

    private func column(_ items: [ContainerItem], width: Float) -> ContainerLayout {
        var bottom: Float = 0
        var isFirst = true
        let placements = items.map { item -> ContentPlacement in
            guard item.isShown else {
                return .hidden
            }
            let y = isFirst ? 0 : bottom + spacing
            let itemWidth = item.width ?? width
            let itemHeight = max(0, item.height(itemWidth))
            (bottom, isFirst) = (y + itemHeight, false)
            return .at(Rectangle(x: 0, y: y, width: itemWidth, height: itemHeight))
        }
        return ContainerLayout(size: UIScript.Size(width: width, height: bottom), placements: placements)
    }

    private func row(_ items: [ContainerItem], width: Float) -> ContainerLayout {
        let shown = items.filter(\.isShown)
        let taken = shown.compactMap(\.width).reduce(0, +) + (spacing * Float(max(0, shown.count - 1)))
        let sharers = shown.count { $0.width == nil }
        let left = max(0, width - taken)
        // Whole pixels each, with what's over going to the last, so the row ends at its edge.
        let share = sharers > 0 ? (left / Float(sharers)).rounded(.down) : 0
        var sharersLeft = sharers
        var x: Float = 0
        let sized = items.map { item -> Rectangle? in
            guard item.isShown else {
                return nil
            }
            var itemWidth = share
            if let own = item.width {
                itemWidth = own
            } else {
                sharersLeft -= 1
                if sharersLeft == 0 {
                    itemWidth = left - (share * Float(sharers - 1))
                }
            }
            defer { x += itemWidth + spacing }
            return Rectangle(x: x, y: 0, width: itemWidth, height: max(0, item.height(itemWidth)))
        }
        let tallest = sized.compactMap { $0?.height }.max() ?? 0
        let placements = sized.map { place -> ContentPlacement in
            guard var place else {
                return .hidden
            }
            place.y = switch alignment {
            case .top: 0
            case .center: ((tallest - place.height) / 2).rounded(.down)
            case .bottom: tallest - place.height
            }
            return .at(place)
        }
        return ContainerLayout(size: UIScript.Size(width: width, height: tallest), placements: placements)
    }
}

extension UIScript {
    /// Every container in the document, by name: its grids, by their controls' names, its stacks,
    /// its scrolling pages, its tabs, its forms, its panes, and its instances.
    public var containers: [String: any Container] {
        var result: [String: any Container] = [:]
        for control in controls {
            if let grid = control.grid {
                result[control.name] = grid
            }
        }
        for stack in stacks {
            result[stack.name] = stack
        }
        for scroll in scrolls {
            result[scroll.name] = scroll
        }
        for tab in tabs {
            result[tab.name] = tab
        }
        for form in forms {
            result[form.name] = form
        }
        for pane in sidebar?.panes ?? [] {
            result[pane.name] = pane
        }
        for instance in instances {
            result[instance.name] = instance
        }
        return result
    }
}
