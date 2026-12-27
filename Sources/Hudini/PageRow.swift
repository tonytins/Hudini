import Raylib

/// The tabs on a bar, or the rows of a sidebar, as the keyboard goes along them: Tab stops at the row once, at
/// the page that shows, and other keys switch pages.
struct PageRow: Equatable {
    /// Which row it is. A document can have both.
    enum Kind {
        case tabs, panes
    }

    /// Which way a key goes.
    enum Step {
        case previous, next, first, last
    }

    /// The toolbar items' names, or the panes', in order.
    let names: [String]
    /// Those that can't be switched to.
    var disabled: Set<String> = []
    /// The one that shows, or `nil` for none, which only panes allow.
    let selected: String?

    /// Where the keyboard is on the row: at the page that shows, or the first without one.
    var place: String? {
        selected ?? names.first
    }

    /// The page a key goes to, or `nil` when there's none that way. It stops at the ends, as a list does.
    /// With nothing selected, `next` starts at the first and `previous` at the last.
    func page(_ step: Step) -> String? {
        let place = selected.flatMap(names.firstIndex)
        let page = switch step {
        case .previous: names[..<(place ?? names.count)].last(where: canShow)
        case .next: names[(place.map { $0 + 1 } ?? 0)...].first(where: canShow)
        case .first: names.first(where: canShow)
        case .last: names.last(where: canShow)
        }
        return page == selected ? nil : page
    }

    /// Whether there's another page to go to, without which Tab passes the row by.
    var hasOthers: Bool {
        names.contains { $0 != selected && canShow($0) }
    }

    private func canShow(_ name: String) -> Bool {
        !disabled.contains(name)
    }
}

extension UIView {
    /// The document's tabs or panes as a row.
    func pageRow(_ kind: PageRow.Kind) -> PageRow {
        switch kind {
        case .tabs:
            let names = script.toolbarItems.filter { $0.tab != nil }.map(\.name)
            return PageRow(names: names, disabled: Set(names.filter(isDisabled)), selected: pagePlace(on: .tabs))
        case .panes:
            return PageRow(names: script.sidebar?.panes.map(\.name) ?? [], selected: selectedPane)
        }
    }

    /// Where the keyboard is on a row, as ``PageRow/place`` says, without building one.
    func pagePlace(on kind: PageRow.Kind) -> String? {
        switch kind {
        case .tabs: script.toolbarItems.first { $0.tab != nil && $0.tab == selectedTab }?.name
        case .panes: selectedPane ?? script.sidebar?.panes.first?.name
        }
    }

    /// The row a name is on, for a tab's toolbar item or a pane.
    func rowKind(of name: String) -> PageRow.Kind? {
        if script.toolbarItems.contains(where: { $0.name == name && $0.tab != nil }) {
            return .tabs
        }
        return script.sidebar?.panes.contains { $0.name == name } == true ? .panes : nil
    }

    /// Shows the page a tab's toolbar item or a pane is for, as the player chose it, and reports it: `.pressed`
    /// for a tab, and `.selected` for a pane. The one that shows already reports nothing.
    func choosePage(_ name: String) -> Event? {
        guard let kind = rowKind(of: name), !isSelected(named: name) else {
            return nil
        }
        setSelected(true, named: name)
        switch kind {
        case .tabs:
            return .pressed(control: name)
        case .panes:
            guard let sidebar = script.sidebar, let index = sidebar.panes.firstIndex(where: { $0.name == name }) else {
                return nil
            }
            return .selected(control: sidebar.name, index: index, item: name)
        }
    }

    /// Switches pages on the row with the keyboard, reporting it as a click does.
    func pressPageKey(_ step: PageRow.Step) -> Event? {
        focusedRow.flatMap { pageRow($0).page(step) }.flatMap(choosePage)
    }

    /// This frame's keys for a row: the arrows that go along it, which repeat while held, and Home and End.
    static func pressedPageKeys(on kind: PageRow.Kind) -> [PageRow.Step] {
        let (back, onward): (KeyboardKey, KeyboardKey) = kind == .tabs ? (.left, .right) : (.up, .down)
        var steps: [PageRow.Step] = []
        if IsKeyPressed(back) || IsKeyPressedRepeat(back) {
            steps.append(.previous)
        }
        if IsKeyPressed(onward) || IsKeyPressedRepeat(onward) {
            steps.append(.next)
        }
        if IsKeyPressed(.home) {
            steps.append(.first)
        }
        if IsKeyPressed(.end) {
            steps.append(.last)
        }
        return steps
    }
}
