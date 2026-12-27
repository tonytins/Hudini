// The keyboard on a row of tabs and on a sidebar: where Tab stops, which page a key goes to, and what it
// reports. These run without a window, so they drive the view's handling directly.

import Foundation
@testable import Hudini
import Testing

private func frame(_ body: String, root: String = "<Window width='300' height='200'/>") throws -> (WindowFrame, UIView) {
    let view = UIView(script: try UIScript(data: Data("<UIScript>\(root)\(body)</UIScript>".utf8)))
    return (WindowFrame(view: view), view)
}

private func tabbing(_ view: UIView, _ direction: UIView.FocusDirection = .forward, count: Int) -> [String?] {
    (0..<count).map { _ in
        _ = view.moveFocus(direction)
        return view.focusedControl
    }
}

nonisolated private let box = "x='0' y='0' width='40' height='16'"

nonisolated private let tabs = """
    <Button name='always' \(box)/>
    <ToolbarItem name='cityTab' title='City' tab='city'/>
    <ToolbarItem name='refresh' title='Refresh'/>
    <ToolbarItem name='lawsTab' title='Laws' tab='laws'/>
    <ToolbarItem name='newsTab' title='News' tab='news'/>
    <Tab name='city'><Button name='mayor' \(box)/></Tab>
    <Tab name='laws'><Button name='curfew' \(box)/></Tab>
    <Tab name='news'/>
    """

nonisolated private let panes = """
    <Sidebar name='places' width='120'/>
    <Pane name='sound' title='Sound'><Checkbox name='music' \(box)/></Pane>
    <Pane name='keys' title='Keys'><Checkbox name='invert' \(box)/></Pane>
    <Pane name='about' title='About'/>
    """

// MARK: The rule

@Test func aRowStopsAtItsEndsAndPassesOverWhatIsDisabled() {
    let row = PageRow(names: ["a", "b", "c", "d"], disabled: ["b", "d"], selected: "a")

    #expect(row.page(.next) == "c")
    #expect(row.page(.last) == "c")
    #expect(row.page(.previous) == nil)
    #expect(row.page(.first) == nil)
    let onward = PageRow(names: ["a", "b", "c", "d"], disabled: ["b", "d"], selected: "c")
    #expect(onward.page(.next) == nil)
    #expect(onward.page(.previous) == "a")
}

@Test func aRowWithNothingSelectedStartsAtEitherEnd() {
    let row = PageRow(names: ["a", "b", "c"], selected: nil)

    #expect(row.place == "a")
    #expect(row.page(.next) == "a")
    #expect(row.page(.previous) == "c")
}

@Test func anEmptyRowHasNowhereToGo() {
    let row = PageRow(names: [], selected: nil)

    #expect(row.place == nil)
    #expect(!row.hasOthers)
    #expect(row.page(.next) == nil)
    #expect(row.page(.last) == nil)
}

// MARK: Where Tab stops

@Test(arguments: ["<Window width='300' height='200'/>", "<Shell width='300' height='200'/>", "<Drawer width='240' height='200' edge='left'/>"])
func tabStopsAtTheTabsOnceBeforeTheControls(root: String) throws {
    let (_, view) = try frame(tabs, root: root)

    #expect(tabbing(view, count: 4) == ["cityTab", "always", "mayor", "cityTab"])
    #expect(tabbing(view, .backward, count: 2) == ["mayor", "always"])
    #expect(tabbing(view, .backward, count: 1) == ["cityTab"])
}

@Test func tabStopsAtTheTabsAndThenTheSidebar() throws {
    let (_, view) = try frame(tabs + panes)

    #expect(tabbing(view, count: 5) == ["cityTab", "sound", "always", "mayor", "music"])
}

@Test func aViewWithNoFrameHasNoRows() throws {
    let view = UIView(script: try UIScript(data: Data("<UIScript><Window width='300' height='200'/>\(tabs)</UIScript>".utf8)))

    #expect(tabbing(view, count: 3) == ["always", "mayor", "always"])
    #expect(!view.focus(named: "cityTab"))
}

@Test func tabPassesByARowWithNowhereElseToGo() throws {
    let (_, view) = try frame("""
        <ToolbarItem name='onlyTab' title='Only' tab='only'/>
        <Tab name='only'><Button name='go' \(box)/></Tab>
        """)
    #expect(tabbing(view, count: 2) == ["go", "go"])

    let (_, closed) = try frame(tabs)
    closed.setDisabled(true, named: "lawsTab")
    closed.setDisabled(true, named: "newsTab")
    #expect(tabbing(closed, count: 2) == ["always", "mayor"])
}

// MARK: Switching

@Test func arrowsSwitchTabsAndKeepTheKeyboardOnThem() throws {
    let (_, view) = try frame(tabs)
    #expect(view.focus(named: "cityTab"))

    #expect(view.pressPageKey(.next) == .pressed(control: "lawsTab"))
    #expect(view.selectedTab == "laws")
    #expect(view.focusedControl == "lawsTab")
    #expect(view.ringedControl == "lawsTab")
    #expect(view.pressPageKey(.last) == .pressed(control: "newsTab"))
    #expect(view.pressPageKey(.next) == nil)
    #expect(view.focusedControl == "newsTab")
    #expect(view.pressPageKey(.first) == .pressed(control: "cityTab"))

    _ = view.pressPageKey(.next)
    #expect(tabbing(view, count: 2) == ["always", "curfew"])
}

@Test func arrowsSwitchPanesAsAClickDoes() throws {
    let (_, view) = try frame(panes)
    #expect(view.focus(named: "sound"))

    #expect(view.pressPageKey(.next) == .selected(control: "places", index: 1, item: "keys"))
    #expect(view.selectedPane == "keys")
    #expect(view.focusedControl == "keys")
    #expect(tabbing(view, count: 1) == ["invert"])
}

@Test func aSidebarWithNoRowSelectedStartsAtItsFirst() throws {
    let (_, view) = try frame(panes)
    view.setSelected(false, named: "sound")

    #expect(tabbing(view, count: 1) == ["sound"])
    #expect(view.selectedPane == nil)
    #expect(view.pressPageKey(.next) == .selected(control: "places", index: 0, item: "sound"))
}

@Test func pageKeysDoNothingUntilARowHasTheKeyboard() throws {
    let (_, view) = try frame(tabs)

    #expect(view.pressPageKey(.next) == nil)
    _ = view.focus(named: "always")
    #expect(view.pressPageKey(.next) == nil)
    #expect(view.selectedTab == "city")
}

// MARK: Keeping and giving up the keyboard

@Test func onlyTheTabThatShowsTakesTheKeyboardByName() throws {
    let (_, view) = try frame(tabs)

    #expect(!view.focus(named: "lawsTab"))
    #expect(!view.focus(named: "refresh"))
    #expect(view.focusedControl == nil)
}

@Test func theKeyboardFollowsATabTheGameSwitches() throws {
    let (_, view) = try frame(tabs)
    _ = view.focus(named: "cityTab")

    view.setSelected(true, named: "newsTab")
    #expect(view.focusedControl == "newsTab")
    #expect(view.ringedControl == "newsTab")

    view.setFocusAside()
    #expect(view.focusedControl == nil)
    view.setSelected(true, named: "lawsTab")
    view.takeBackFocus()
    #expect(view.focusedControl == "lawsTab")
}

@Test func escapeGivesTheKeyboardBackFromTheTabs() throws {
    let (_, view) = try frame(tabs)
    _ = view.focus(named: "cityTab")

    #expect(view.takesTab(.normal))
    #expect(view.leaveByKeyboard())
    #expect(view.focusedControl == nil)
    #expect(view.selectedTab == "city")
}

@Test func aSnapshotMarksTheRowWithTheKeyboard() throws {
    let (frame, view) = try frame(tabs + panes)
    let bounds = frame.place(at: .zero)
    func focused() -> [String] {
        frame.snapshot(in: bounds).controls.filter(\.isFocused).map(\.name)
    }

    _ = view.focus(named: "cityTab")
    #expect(focused() == ["cityTab"])
    _ = view.focus(named: "sound")
    #expect(focused() == ["sound"])
}
