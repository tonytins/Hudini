import Raylib

/// Something in a document that holds controls, and visuals where it allows them, and says where
/// each goes.
///
/// A ``UIScript/Grid`` places its controls in cells. A ``UIScript/Tab`` or ``UIScript/Pane`` leaves
/// them where the document puts them, and only switches whether they show, and a ``UIScript/Form``
/// leaves them too, and only groups them. ``UIView`` asks a
/// container where each of its contents goes, so a new kind of container, such as a stack, only
/// has to answer that.
public protocol Container: Sendable {
    /// The names of the controls and visuals it holds, in document order.
    var contents: [String] { get }

    /// Where the content at `index` goes.
    ///
    /// - Parameters:
    ///   - index: The content's place in ``contents``.
    ///   - size: The container's size. A tab, pane, or form has no bounds of its own, so it gets
    ///     the view's window size.
    func placement(ofContentAt index: Int, in size: UIScript.Size) -> ContentPlacement
}

/// Where a ``Container`` puts one of its contents.
public enum ContentPlacement: Sendable, Equatable {
    /// Where the content's own frame in the document says, as in a tab, pane, or form.
    case own

    /// At this rectangle, relative to the container's top-left corner, as a grid's cell.
    case at(Rectangle)

    /// Not shown, because it doesn't fit, as a grid's control whose cell falls outside a grid
    /// that shrank.
    case hidden
}

extension UIScript.Tab: Container {
    /// A tab's contents keep their own frames.
    public func placement(ofContentAt index: Int, in size: UIScript.Size) -> ContentPlacement {
        .own
    }
}

extension UIScript.Pane: Container {
    /// A pane's contents keep their own frames.
    public func placement(ofContentAt index: Int, in size: UIScript.Size) -> ContentPlacement {
        .own
    }
}

extension UIScript.Form: Container {
    /// A form's contents keep their own frames.
    public func placement(ofContentAt index: Int, in size: UIScript.Size) -> ContentPlacement {
        .own
    }
}

extension UIScript.Grid: Container {
    /// A grid's control goes in its cell, or is hidden when the cell doesn't fit in `size`.
    public func placement(ofContentAt index: Int, in size: UIScript.Size) -> ContentPlacement {
        guard index < capacity(width: size.width, height: size.height) else {
            return .hidden
        }
        return .at(cell(at: index, width: size.width))
    }
}

extension UIScript {
    /// Every container in the document, by name: its grids, by their controls' names, its tabs,
    /// its forms, and its panes.
    public var containers: [String: any Container] {
        var result: [String: any Container] = [:]
        for control in controls {
            if let grid = control.grid {
                result[control.name] = grid
            }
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
        return result
    }
}
