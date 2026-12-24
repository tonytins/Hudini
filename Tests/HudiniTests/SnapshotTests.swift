// Snapshots of views, windows, and a window manager: what a tool reading the screen sees. These run
// without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func view(_ body: String, width: Int = 200, height: Int = 100) throws -> UIView {
    let document = "<UIScript>\n<Window width='\(width)' height='\(height)'/>\n\(body)\n</UIScript>"
    return UIView(script: try UIScript(data: Data(document.utf8)))
}

private func control(_ name: String, in controls: [ControlSnapshot]) throws -> ControlSnapshot {
    try #require(controls.first { $0.name == name })
}

// MARK: A view

@Test func aViewListsItsControlsInOrderWhereTheyAreOnScreen() throws {
    let budget = try view("""
    <Text name='heading' x='10' y='5' width='80' height='20' text='Budget'/>
    <Button name='ok' x='120' y='70' width='60' height='20' text='OK'/>
    <Slider name='taxes' x='10' y='40' width='102' height='10' minValue='0' maxValue='20' step='1'/>
    """)
    budget.setValue(7, named: "taxes")

    let controls = budget.snapshot(at: Vector2(x: 300, y: 200))

    #expect(controls.map(\.name) == ["heading", "ok", "taxes"])
    #expect(controls.map(\.kind) == [.text, .button, .slider])
    #expect(try control("ok", in: controls).bounds == Rectangle(x: 420, y: 270, width: 60, height: 20))
    #expect(try control("heading", in: controls).text == "Budget")
    #expect(try control("ok", in: controls).text == "OK")
    #expect(try control("taxes", in: controls).value == 7)
    #expect(try control("heading", in: controls).value == nil)
}

@Test func aViewsSnapshotSaysWhatTheHostSet() throws {
    let settings = try view("""
    <Button name='on' x='0' y='0' width='40' height='20'/>
    <Button name='off' x='50' y='0' width='40' height='20'/>
    <Button name='apply' x='100' y='0' width='40' height='20'/>
    """)
    settings.setSelected(true, named: "on")
    settings.setDisabled(true, named: "apply")

    let controls = settings.snapshot(at: .zero)

    #expect(try control("on", in: controls).isSelected)
    #expect(try !control("off", in: controls).isSelected)
    #expect(try control("apply", in: controls).isDisabled)
    #expect(try !control("on", in: controls).isDisabled)
}

@Test func controlsThatArentShownAreStillListed() throws {
    let tabbed = try view("""
    <ToolbarItem name='cityTab' title='City' tab='city'/>
    <ToolbarItem name='lawsTab' title='Ordinances' tab='laws'/>
    <Text name='always' x='0' y='0' width='10' height='10'/>
    <Tab name='city'><Text name='population' x='0' y='0' width='10' height='10'/></Tab>
    <Tab name='laws'><Button name='curfew' x='0' y='0' width='10' height='10'/></Tab>
    """)
    tabbed.setHidden(true, named: "always")

    let controls = tabbed.snapshot(at: .zero)

    #expect(controls.map(\.name) == ["always", "population", "curfew"])
    #expect(try !control("always", in: controls).isShown)
    #expect(try control("population", in: controls).isShown)
    // In the tab that isn't selected.
    #expect(try !control("curfew", in: controls).isShown)
}

@Test func aListGivesItsRowsAndItsChoice() throws {
    let saves = try view("<List name='saves' x='0' y='0' width='200' height='100' selectable='true'/>")
    let list = try #require(saves.list(named: "saves"))
    list.items = ["Joffburg", "Harbour", "Pinecrest"]
    list.selectedIndex = 1

    let snapshot = try control("saves", in: saves.snapshot(at: .zero))

    #expect(snapshot.kind == .list)
    #expect(snapshot.rows == ["Joffburg", "Harbour", "Pinecrest"])
    #expect(snapshot.rowCount == 3)
    #expect(snapshot.selectedRow == 1)
    #expect(snapshot.text == nil)
}

@Test func aLongListGivesItsFirstRowsAndHowManyThereAre() throws {
    let log = try view("<List name='log' x='0' y='0' width='200' height='100'/>")
    try #require(log.list(named: "log")).items = (1...250).map { "Line \($0)" }

    let snapshot = try control("log", in: log.snapshot(at: .zero))

    #expect(snapshot.rows.count == ControlSnapshot.maximumRows)
    #expect(snapshot.rows.last == "Line 100")
    #expect(snapshot.rowCount == 250)
}

@Test func aSecureFieldsTextIsNeverInItsSnapshot() throws {
    let login = try view("""
    <TextField name='user' x='0' y='0' width='100' height='20'/>
    <TextField name='key' x='0' y='30' width='100' height='20' secure='true'/>
    """)
    login.setText("mayor", named: "user")
    login.setText("hunter2", named: "key")
    try #require(login.textField(named: "user")).setFocused(true)

    let controls = login.snapshot(at: .zero)

    #expect(try control("user", in: controls).text == "mayor")
    #expect(try control("user", in: controls).isFocused)
    #expect(try control("key", in: controls).text == nil)
    #expect(try !control("key", in: controls).isFocused)
}

// MARK: A window

@Test func aWindowListsItsFrameThenItsView() throws {
    let budget = try view("""
    <ToolbarItem name='refresh' title='Refresh'/>
    <Button name='ok' x='10' y='10' width='60' height='20' text='OK'/>
    """)
    let frame = WindowFrame(view: budget, title: "Budget")
    frame.showsMinimizeButton = true
    let bounds = Rectangle(x: 100, y: 50, width: 200, height: 130)

    let snapshot = frame.snapshot(in: bounds)

    #expect(snapshot.title == "Budget")
    #expect(snapshot.bounds == bounds)
    #expect(snapshot.controls.map(\.kind) == [.closeButton, .minimizeButton, .title, .toolbarItem, .button])
    #expect(snapshot.controls.map(\.name) == ["closeButton", "minimizeButton", "title", "refresh", "ok"])
    let close = try control("closeButton", in: snapshot.controls)
    #expect(frame.isCloseButton(at: Vector2(x: close.bounds.x + 1, y: close.bounds.y + 1), in: bounds))
    let minimize = try control("minimizeButton", in: snapshot.controls)
    #expect(frame.isMinimizeButton(at: Vector2(x: minimize.bounds.x + 1, y: minimize.bounds.y + 1), in: bounds))
    #expect(try control("refresh", in: snapshot.controls).bounds == frame.toolBounds(bounds, 0))
    #expect(try control("refresh", in: snapshot.controls).text == "Refresh")
    // The view starts under the title bar.
    let ok = try control("ok", in: snapshot.controls)
    #expect(ok.bounds == Rectangle(x: 110, y: 50 + Float(WindowFrame.titleHeight) + 10, width: 60, height: 20))
}

@Test func aWindowWithoutButtonsListsNone() throws {
    let frame = WindowFrame(view: try view(""), title: "Notice")
    frame.showsCloseButton = false

    let snapshot = frame.snapshot(in: Rectangle(x: 0, y: 0, width: 200, height: 130))

    #expect(snapshot.controls.map(\.kind) == [.title])
}

@Test func aWindowsTitleFieldIsListedWithItsText() throws {
    let browser = try view("<TitleField name='address' placeholder='Where to?'/>")
    let frame = WindowFrame(view: browser)
    let bounds = Rectangle(x: 0, y: 0, width: 200, height: 130)

    let empty = frame.snapshot(in: bounds)
    #expect(empty.title == "Where to?")
    #expect(try control("address", in: empty.controls).kind == .titleField)
    #expect(try control("address", in: empty.controls).text == "")

    browser.setText("citylimits://region", named: "address")
    let typed = frame.snapshot(in: bounds)
    #expect(typed.title == "citylimits://region")
    #expect(try control("address", in: typed.controls).text == "citylimits://region")
}

@Test func aWindowsSidebarRowsAreListedAndTheViewSitsBesideThem() throws {
    let preferences = try view("""
    <Sidebar name='places' width='120'/>
    <Pane name='general' title='General'><Button name='reset' x='0' y='0' width='40' height='20'/></Pane>
    <Pane name='advanced' title='Advanced'/>
    """)
    let frame = WindowFrame(view: preferences, title: "Preferences")
    let bounds = Rectangle(x: 0, y: 0, width: 320, height: 130)

    let controls = frame.snapshot(in: bounds).controls

    let general = try control("general", in: controls)
    #expect(general.kind == .sidebarRow)
    #expect(general.text == "General")
    #expect(general.isSelected)
    #expect(general.bounds == frame.sidebarRowBounds(in: bounds, 0))
    #expect(try !control("advanced", in: controls).isSelected)
    #expect(try control("reset", in: controls).bounds.x == 120)
}

@Test func aSidebarRowPastTheBottomIsntShown() throws {
    let cramped = try view("""
    <Sidebar name='places' width='120'/>
    <Pane name='one' title='One'/>
    <Pane name='two' title='Two'/>
    <Pane name='three' title='Three'/>
    """, height: 40)
    let frame = WindowFrame(view: cramped)

    let controls = frame.snapshot(in: Rectangle(x: 0, y: 0, width: 320, height: 70)).controls

    #expect(try control("one", in: controls).isShown)
    #expect(try !control("three", in: controls).isShown)
}

@Test func aWindowsOwnMenuBarListsItsMenus() throws {
    let editor = try view("""
    <Menu name='file' title='File'><MenuItem name='save' title='Save'/></Menu>
    <Menu name='edit' title='Edit'><MenuItem name='undo' title='Undo'/></Menu>
    """)
    let frame = WindowFrame(view: editor, title: "Editor")
    let bounds = Rectangle(x: 0, y: 0, width: 200, height: 154)

    #expect(frame.snapshot(in: bounds).controls.filter { $0.kind == .menu }.isEmpty)

    frame.showsMenuBar = true
    let menus = frame.snapshot(in: bounds).controls.filter { $0.kind == .menu }
    let bar = try #require(frame.menuBarBounds(in: bounds))
    #expect(menus.map(\.name) == ["file", "edit"])
    #expect(menus.map(\.text) == ["File", "Edit"])
    #expect(menus.first?.bounds == frame.menuBar?.titleBounds(0, in: bar))
}

// MARK: A window manager

@Test func aManagerListsItsWindowsBackToFront() throws {
    let manager = WindowManager()
    let back = WindowFrame(view: try view(""), title: "Back")
    let tucked = WindowFrame(view: try view("<Button name='ok' x='0' y='0' width='10' height='10'/>"), title: "Tucked")
    tucked.showsMinimizeButton = true
    let front = WindowFrame(view: try view(""), title: "Front")
    manager.open(back, at: Vector2(x: 10, y: 10))
    manager.open(tucked)
    manager.open(front, at: Vector2(x: 40, y: 40), modal: true)
    _ = manager.minimize(tucked)

    let windows = manager.snapshot()

    #expect(windows.map(\.title) == ["Back", "Tucked", "Front"])
    #expect(windows.map(\.isFront) == [false, false, true])
    #expect(windows.map(\.isModal) == [false, false, true])
    #expect(windows.map(\.isMinimized) == [false, true, false])
    #expect(windows[0].bounds == manager.bounds(of: back))
    // Nothing of a minimized window can be clicked.
    #expect(windows[1].controls.isEmpty)
    #expect(windows[2].controls.map(\.kind) == [.closeButton, .title])
}

@Test func aManagerWithNoWindowsListsNone() {
    #expect(WindowManager().snapshot().isEmpty)
}

// MARK: A list's rows

private func listView(height: Int, items: [String]) throws -> (view: UIView, list: TextList) {
    let script = try UIScript(data: Data("""
        <UIScript><Window width='200' height='200'/>
        <List name='l' x='10' y='20' width='100' height='\(height)' selectable='true'/></UIScript>
        """.utf8))
    let view = UIView(script: script)
    let list = try #require(view.list(named: "l"))
    list.items = items
    return (view, list)
}

private func rows(_ view: UIView) -> [ControlSnapshot.Row] {
    view.snapshot(at: Vector2(x: 5, y: 5)).first?.visibleRows ?? []
}

@Test func aListsSnapshotSaysWhereItsRowsInViewAre() throws {
    // Three lines of 16 fit in 60, with 6 above.
    let (view, list) = try listView(height: 60, items: (0..<250).map { "Row \($0)" })
    #expect(rows(view).map(\.index) == [0, 1, 2])
    #expect(rows(view).first?.text == "Row 0")
    // The scroll bar takes 10 from the right.
    #expect(rows(view).first?.bounds == Rectangle(x: 15, y: 31, width: 90, height: 16))

    // Rows past the hundredth are still found.
    list.scroll(byLines: -200)
    #expect(rows(view).map(\.text) == ["Row 200", "Row 201", "Row 202"])
}

@Test func aClickWhereARowIsLandsOnIt() throws {
    let (view, list) = try listView(height: 92, items: ["one", "two\nlines", "three", "four\nmore\nlines", "five"])
    #expect(rows(view).map(\.index) == [0, 1, 2, 3])
    list.scroll(byLines: -2)
    let shown = rows(view)
    let place = Rectangle(x: 15, y: 25, width: 100, height: 92)
    #expect(shown.map(\.index) == [1, 2, 3])
    // Only one of the second row's two lines is in view.
    #expect(shown.map(\.bounds.height) == [16, 16, 48])
    for row in shown {
        let middle = Vector2(x: row.bounds.x + (row.bounds.width / 2), y: row.bounds.y + (row.bounds.height / 2))
        #expect(list.itemIndex(at: middle, in: place) == row.index)
    }
}

@Test func aListWithNothingToShowHasNoRowsInView() throws {
    #expect(rows(try listView(height: 60, items: []).view).isEmpty)
    #expect(rows(try listView(height: 0, items: ["one"]).view).isEmpty)
    let (view, _) = try listView(height: 60, items: ["one"])
    view.setHidden(true, named: "l")
    #expect(rows(view).isEmpty)
    #expect(view.snapshot(at: .zero).first?.rowCount == 1)
}
