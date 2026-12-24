// Popups: how they're read, what they hold, where an open list goes, and what it does with input. These run without a window,
// so text measures as nothing in a view, and the layout tests measure 10 pixels a character.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String, appearance: Appearance? = nil) throws -> UIScript {
    let document = "<UIScript version='1'>\n<Window width='400' height='300'/>\n\(body)\n</UIScript>"
    return try UIScript(data: Data(document.utf8), appearance: appearance)
}

private func view(_ body: String) throws -> UIView {
    UIView(script: try script(body))
}

private let pick = "<Popup name='pick' x='10' y='20' width='100' height='20' placeholder='None'/>"

private func rows(_ names: String...) -> [PopupRow] {
    names.map { PopupRow(name: $0, title: $0.capitalized) }
}

private func pickView(_ names: String...) throws -> UIView {
    let view = try view(pick)
    view.setRows(names.map { PopupRow(name: $0, title: $0.capitalized) }, named: "pick")
    return view
}

private func rectangle(_ x: Float, _ y: Float, _ width: Float, _ height: Float) -> Rectangle {
    Rectangle(x: x, y: y, width: width, height: height)
}

private let metrics = PopupList.Metrics(titleSize: 12, detailSize: 8, barWidth: 15) { text, _ in text.count * 10 }

private let area = rectangle(0, 0, 400, 300)

// Rows are 20 tall, with 4 above and below them all.
private func layout(_ list: PopupList, by button: Rectangle, in area: Rectangle? = area) -> PopupList.Layout {
    list.layout(by: button, in: area, naturalWidth: list.naturalWidth(metrics), metrics: metrics)
}

private func list(count: Int) -> PopupList {
    var list = PopupList()
    list.rows = (0..<count).map { PopupRow(name: "\($0)", title: "Row") }
    return list
}

// MARK: Reading

@Test func aPopupIsReadAsAControl() throws {
    let script = try script("<String name='none' table='1' index='2'/>\n" + pick)
    let control = try #require(script.control(named: "pick"))
    #expect(control.type == .popup)
    #expect(control.placeholder == .literal("None"))
    #expect(script.ignoredAttributes.isEmpty)
}

@Test func aPopupNeedsASizeAndHoldsNothing() {
    #expect(throws: UIScriptError.missingSize(owner: "a")) {
        try script("<Popup name='a' x='0' y='0' width='100'/>")
    }
    #expect(throws: UIScriptError.unexpectedNesting("Text", line: 3)) {
        try script("<Popup name='a' x='0' y='0' width='100' height='20'><Text name='b'/></Popup>")
    }
    #expect(throws: UIScriptError.self) {
        try script("<Popup name='a' x='0' y='0' width='100' height='20' overflow='wrap'/>")
    }
}

@Test func aPopupGoesInAStackAndAGrid() throws {
    let view = try view("""
        <VStack name='page' x='20' y='30' width='100'><Popup name='a' height='20'/></VStack>
        <Grid name='grid' x='200' y='0' width='100' height='50' cellWidth='90' cellHeight='20'><Popup name='b'/></Grid>
        """)
    #expect(view.bounds(named: "a", at: .zero) == rectangle(20, 30, 100, 20))
    #expect(view.bounds(named: "b", at: .zero)?.height == 20)
}

@Test func aDocumentBringsAllItsAppearancesStyles() throws {
    let appearance = try Appearance(data: Data("""
        <Appearance version='1'><Style name='cost' textColor='#FF0000'/></Appearance>
        """.utf8))
    #expect(try script(pick, appearance: appearance).styles["cost"] != nil)
    #expect(try script("", appearance: appearance).styles["cost"] != nil)
}

// MARK: Rows and the pick

@Test func aPopupShowsItsPickOrItsPlaceholder() throws {
    let view = try pickView("low", "high")
    #expect(view.text(named: "pick") == "None")
    view.setPicked("high", named: "pick")
    #expect(view.picked(named: "pick") == "high")
    #expect(view.text(named: "pick") == "High")
    view.setPicked(nil, named: "pick")
    #expect(view.text(named: "pick") == "None")
}

@Test func aPickOutlastsItsRow() throws {
    let view = try view(pick)
    view.setPicked("high", named: "pick")
    #expect(view.text(named: "pick") == "None")
    view.setRows(rows("low", "high"), named: "pick")
    #expect(view.text(named: "pick") == "High")
    view.setRows(rows("low"), named: "pick")
    #expect(view.text(named: "pick") == "None")
    #expect(view.picked(named: "pick") == "high")
}

@Test func onlyAPopupTakesRows() throws {
    let view = try view("<List name='list' x='0' y='0' width='10' height='10'/>")
    view.setRows(rows("a"), named: "list")
    view.setRows(rows("a"), named: "nothing")
    view.setPicked("a", named: "list")
    #expect(view.rows(named: "list") == nil && view.picked(named: "list") == nil)
}

// MARK: Opening and closing

@Test func aPopupOpensOnlyWhenItCanBeUsed() throws {
    let view = try view(pick)
    view.open(popupNamed: "pick")
    #expect(view.openPopup == nil)
    view.setRows(rows("a"), named: "pick")
    view.setDisabled(true, named: "pick")
    view.open(popupNamed: "pick")
    view.open(popupNamed: "nothing")
    #expect(view.openPopup == nil)
    view.setDisabled(false, named: "pick")
    view.open(popupNamed: "pick")
    #expect(view.openPopup == "pick")
}

@Test func openingOnePopupClosesAnother() throws {
    let view = try view(pick + "<Popup name='other' x='200' y='20' width='100' height='20'/>")
    view.setRows(rows("a"), named: "pick")
    view.setRows(rows("a"), named: "other")
    view.open(popupNamed: "pick")
    view.open(popupNamed: "other")
    #expect(view.openPopup == "other")
}

@Test func anOpenListClosesWhenItsButtonGoes() throws {
    let changes: [(UIView) -> Void] = [
        { $0.setHidden(true, named: "pick") },
        { $0.setDisabled(true, named: "pick") },
        { $0.setRows([], named: "pick") },
        { $0.clearFocus() },
    ]
    for change in changes {
        let view = try pickView("a", "b")
        view.open(popupNamed: "pick")
        change(view)
        #expect(view.openPopup == nil)
    }
}

@Test func anOpenListClosesWithItsTab() throws {
    let view = try view("""
        <ToolbarItem name='oneItem' title='One' tab='one'/><ToolbarItem name='twoItem' title='Two' tab='two'/>
        <Tab name='one'>\(pick)</Tab><Tab name='two'/>
        """)
    view.setRows(rows("a"), named: "pick")
    view.open(popupNamed: "pick")
    view.setSelected(true, named: "twoItem")
    #expect(view.openPopup == nil)
    view.setSelected(true, named: "oneItem")
    #expect(view.openPopup == nil)
}

@Test func newRowsLeaveTheListOpenOnTheSameRow() throws {
    let view = try pickView("a", "b")
    view.open(popupNamed: "pick")
    view.setRows(rows("z", "a", "b"), named: "pick")
    #expect(view.openPopup == "pick")

    var list = PopupList()
    list.rows = rows("a", "b")
    list.pickedName = "b"
    list.prepareToOpen()
    #expect(list.highlighted == 1)
    list.rows = rows("b", "c")
    #expect(list.highlighted == 0)
    list.rows = rows("c")
    #expect(list.highlighted == nil)
}

// MARK: Where the list goes

@Test func theListOpensUnderItsButton() {
    let placed = layout(list(count: 3), by: rectangle(50, 40, 120, 20))
    #expect(placed.bounds == rectangle(50, 60, 120, 68))
    #expect(placed.rowBounds(1) == rectangle(54, 84, 112, 20))
    #expect(!placed.isScrolling)
}

@Test func theListOpensAboveWithoutRoomBelow() {
    #expect(layout(list(count: 3), by: rectangle(50, 250, 120, 20)).bounds.y == 250 - 68)
}

@Test func theListGoesAsNearAsFitsWithoutRoomOnEitherSide() {
    let placed = layout(list(count: 10), by: rectangle(50, 140, 120, 20))
    #expect(placed.bounds.y == 300 - 208)
    #expect(placed.shownCount == 10)
}

@Test func theListStaysInItsAreaForAButtonOutsideIt() {
    let work = rectangle(0, 40, 400, 200)
    for y: Float in [-100, 0, 30, 235, 500] {
        for x: Float in [-80, 0, 390] {
            let bounds = layout(list(count: 3), by: rectangle(x, y, 120, 20), in: work).bounds
            #expect(bounds.x >= 0 && bounds.x + bounds.width <= 400)
            #expect(bounds.y >= 40 && bounds.y + bounds.height <= 240)
        }
    }
}

@Test func theListIsAsWideAsItsWidestRowWithinItsArea() {
    var list = PopupList()
    // 100 for the longer line, 16 and 30 for the figure, 18 for the tick, and 24 for the edges.
    list.rows = [PopupRow(name: "a", title: "Low", detail: "Costs less", figure: "-$5"), PopupRow(name: "b", title: "High")]
    #expect(layout(list, by: rectangle(0, 0, 50, 20)).bounds.width == 188)
    #expect(layout(list, by: rectangle(0, 0, 200, 20)).bounds.width == 200)
    #expect(layout(list, by: rectangle(0, 0, 50, 20), in: rectangle(0, 0, 90, 300)).bounds.width == 90)
}

@Test func rowsAreTallerOnlyWithADetail() {
    var list = PopupList()
    list.rows = [PopupRow(name: "a", title: "A", figure: "$1")]
    #expect(list.rowHeight(metrics) == 20)
    list.rows.append(PopupRow(name: "b", title: "B", detail: "Why"))
    #expect(list.rowHeight(metrics) == 30)
}

@Test func aLongListShowsTwelveRowsAndScrollsToItsPick() {
    var list = list(count: 50)
    list.pickedName = "20"
    list.prepareToOpen()
    let placed = layout(list, by: rectangle(50, 40, 20, 20))
    #expect(placed.isScrolling && placed.shownCount == 12)
    #expect(placed.visibleRows == 20..<32)
    #expect(placed.bounds.height == 248)
    // 30 for the words, 18 for the tick, 24 for the edges, and 15 for the scroll bar, which the rows stop short of.
    #expect(placed.bounds.width == 87)
    #expect(placed.rowBounds(20)?.width == 64)
    #expect(placed.rowBounds(19) == nil)

    list.pickedName = "49"
    list.prepareToOpen()
    #expect(layout(list, by: rectangle(50, 40, 20, 20)).visibleRows == 38..<50)
}

@Test func onlyAListPastTwelveRowsIsCapped() {
    let button = rectangle(50, 0, 20, 20)
    #expect(!layout(list(count: 12), by: button, in: nil).isScrolling)
    #expect(layout(list(count: 13), by: button, in: nil).isScrolling)
}

@Test func aShortAreaShowsFewerThanTwelve() {
    // Five rows and the edges fill 108.
    let placed = layout(list(count: 50), by: rectangle(50, 0, 20, 20), in: rectangle(0, 0, 400, 110))
    #expect(placed.shownCount == 5 && placed.bounds.height == 108)
}

@Test func aTinyAreaStillShowsARow() {
    let placed = layout(list(count: 3), by: rectangle(0, 0, 50, 20), in: rectangle(0, 0, 5, 5))
    #expect(placed.shownCount == 1)
    #expect(placed.rowBounds(0)?.width == 0)
    #expect(layout(list(count: 3), by: rectangle(0, 0, 50, 20), in: nil).shownCount == 3)
}

// MARK: Snapshots

@Test func aSnapshotListsAPopupsRowsAndWhereTheyAreWhileItsOpen() throws {
    let view = try pickView("low", "high")
    view.setPicked("high", named: "pick")
    let origin = Vector2(x: 100, y: 200)

    let closed = try #require(view.snapshot(at: origin).first)
    #expect(closed.kind == .popup && closed.text == "High")
    #expect(closed.rows == ["Low", "High"] && closed.rowCount == 2 && closed.selectedRow == 1)
    #expect(closed.visibleRows.isEmpty && !closed.isDisabled)

    view.open(popupNamed: "pick")
    let open = try #require(view.snapshot(at: origin).first)
    #expect(open.visibleRows.map(\.text) == ["Low", "High"])
    #expect(open.visibleRows.first?.bounds.x == 114)
    #expect(open.visibleRows.first?.bounds.y == 244)
}

@Test func aPopupWithNoRowsIsDisabledInASnapshot() throws {
    #expect(try #require(view(pick).snapshot(at: .zero).first).isDisabled)
}

// MARK: Input

// The view's list opens at 10, 40, and is 14 for its text and 8 around it, so rows are 22 tall from 44.
private func rowCenter(_ index: Int) -> Vector2 {
    Vector2(x: 50, y: 44 + (Float(index) * 22) + 11)
}

private let onButton = Vector2(x: 50, y: 30)
private let elsewhere = Vector2(x: 300, y: 250)

private func press(_ point: Vector2) -> PopupInput {
    PopupInput(pointer: point, isPressed: true, isDown: true)
}

private func openView(_ names: String...) throws -> UIView {
    let view = try view(pick)
    view.setRows(names.map { PopupRow(name: $0, title: $0.capitalized) }, named: "pick")
    #expect(view.pressButton(at: onButton, origin: .zero) == nil)
    #expect(view.openPopup == "pick" && view.focusedPopup == "pick")
    return view
}

@Test func pressingARowPicksItAndClosesTheList() throws {
    let view = try openView("low", "high")
    #expect(view.updatePopup(press(rowCenter(1)), at: .zero) == [.selected(control: "pick", index: 1, item: "high")])
    #expect(view.picked(named: "pick") == "high" && view.openPopup == nil)
    #expect(view.focusedPopup == "pick")
}

@Test func pickingTheSameRowReportsNothing() throws {
    let view = try openView("low", "high")
    view.setPicked("low", named: "pick")
    #expect(view.updatePopup(press(rowCenter(0)), at: .zero).isEmpty)
    #expect(view.openPopup == nil)
}

@Test func aDisabledRowCantBePickedButTakesTheHighlight() throws {
    let view = try view(pick)
    view.setRows([PopupRow(name: "a", title: "A", isDisabled: true), PopupRow(name: "b", title: "B")], named: "pick")
    view.open(popupNamed: "pick", fromKeyboard: true)
    #expect(view.updatePopup(PopupInput(keys: [.pick]), at: .zero).isEmpty)
    #expect(view.updatePopup(press(rowCenter(0)), at: .zero).isEmpty)
    #expect(view.openPopup == "pick" && view.picked(named: "pick") == nil)
}

@Test func aPressBesideTheListOnlyClosesIt() throws {
    let beside = try openView("low", "high")
    #expect(beside.updatePopup(press(elsewhere), at: .zero).isEmpty)
    #expect(beside.openPopup == nil && beside.focusedPopup == nil)

    let button = try openView("low", "high")
    #expect(button.updatePopup(press(onButton), at: .zero).isEmpty)
    #expect(button.openPopup == nil && button.focusedPopup == "pick")

    // The list's own edge isn't a row, and isn't beside it.
    let edge = try openView("low", "high")
    _ = edge.updatePopup(press(Vector2(x: 50, y: 42)), at: .zero)
    #expect(edge.openPopup == "pick")
}

@Test func theKeysMoveAndPick() throws {
    let view = try openView("low", "middle", "high")
    let events = view.updatePopup(PopupInput(keys: [.down, .down, .pick]), at: .zero)
    #expect(events == [.selected(control: "pick", index: 1, item: "middle")])

    view.openFocusedPopup()
    #expect(view.openPopup == "pick")
    #expect(view.updatePopup(PopupInput(keys: [.close, .down, .pick]), at: .zero).isEmpty)
    #expect(view.openPopup == nil && view.focusedPopup == "pick" && view.picked(named: "pick") == "middle")
}

@Test func enterWithNothingHighlightedPicksNothing() throws {
    let view = try openView("low", "high")
    #expect(view.updatePopup(PopupInput(keys: [.pick]), at: .zero).isEmpty)
    #expect(view.openPopup == "pick")
}

@Test func onlyAPointerThatMovesTakesTheHighlight() throws {
    let view = try openView("low", "middle", "high")
    _ = view.updatePopup(PopupInput(pointer: rowCenter(2)), at: .zero)
    // It was there when the list opened, so the keys start from the top.
    _ = view.updatePopup(PopupInput(pointer: rowCenter(2), keys: [.down]), at: .zero)
    let events = view.updatePopup(PopupInput(pointer: rowCenter(2), keys: [.pick]), at: .zero)
    #expect(events == [.selected(control: "pick", index: 0, item: "low")])

    view.openFocusedPopup()
    _ = view.updatePopup(PopupInput(pointer: rowCenter(1)), at: .zero)
    let moved = view.updatePopup(PopupInput(pointer: rowCenter(2), keys: [.pick]), at: .zero)
    #expect(moved == [.selected(control: "pick", index: 2, item: "high")])
}

@Test func aDisabledOrEmptyPopupTakesThePressAndStaysClosed() throws {
    let view = try view("<Button name='under' x='10' y='20' width='100' height='20'/>" + pick)
    #expect(view.pressButton(at: onButton, origin: .zero) == nil)
    view.setRows(rows("a"), named: "pick")
    view.setDisabled(true, named: "pick")
    #expect(view.pressButton(at: onButton, origin: .zero) == nil)
    #expect(view.openPopup == nil)
}

@Test func oneListIsOpenAcrossEveryView() throws {
    let first = try openView("a")
    let second = try openView("b")
    #expect(first.openPopup == nil && second.openPopup == "pick")
}

// MARK: Moving through a long list

private func moved(_ list: PopupList, _ keys: PopupInput.Key...) -> (highlighted: Int?, visible: Range<Int>) {
    var list = list
    let button = rectangle(50, 40, 20, 20)
    for key in keys {
        list.move(key, in: layout(list, by: button))
    }
    return (list.highlighted, layout(list, by: button).visibleRows)
}

@Test func theHighlightStopsAtTheEndsAndStaysInView() {
    let long = list(count: 50)
    #expect(moved(long, .up) == (49, 38..<50))
    #expect(moved(long, .down, .up) == (0, 0..<12))
    #expect(moved(long, .home, .pageDown) == (11, 0..<12))
    #expect(moved(long, .home, .pageDown, .down) == (12, 1..<13))
    #expect(moved(long, .end, .down) == (49, 38..<50))
    #expect(moved(long, .end, .pageUp, .up) == (37, 37..<49))
}

@Test func aLetterGoesToTheNextRowThatStartsWithIt() {
    var list = PopupList()
    list.rows = rows("painted", "kerbed", "patrols", "école")
    #expect(moved(list, .character("p")).highlighted == 0)
    #expect(moved(list, .character("p"), .character("P")).highlighted == 2)
    #expect(moved(list, .character("p"), .character("p"), .character("p")).highlighted == 0)
    #expect(moved(list, .character("É")).highlighted == 3)
    #expect(moved(list, .home, .character("x")).highlighted == 0)
}

@Test func theWheelScrollsAndStopsAtTheEnds() {
    var list = list(count: 50)
    let button = rectangle(50, 40, 20, 20)
    func turn(_ movement: Float) -> Int {
        list.scroll(byWheel: movement, in: layout(list, by: button))
        return layout(list, by: button).first
    }
    #expect(turn(-1) == 2)
    #expect(turn(-0.25) == 2)
    #expect(turn(-0.25) == 3)
    #expect(turn(-1000) == 38)
    #expect(turn(1) == 36)
    #expect(turn(1000) == 0)
    #expect(turn(.nan) == 0)
}

@Test func theScrollBarTakesItsPressesAndScrolls() throws {
    let view = try view(pick)
    view.popupArea = area
    view.setRows((0..<50).map { PopupRow(name: "\($0)", title: "Row") }, named: "pick")
    view.open(popupNamed: "pick")
    let layout = try #require(view.openPopupLayout(at: .zero))
    #expect(layout.isScrolling)
    let belowThumb = Vector2(x: layout.bounds.x + layout.bounds.width - 5, y: layout.bounds.y + layout.bounds.height - 5)
    #expect(view.updatePopup(press(belowThumb), at: .zero).isEmpty)
    #expect(view.openPopup == "pick")
    // A page, less a row.
    #expect(view.openPopupLayout(at: .zero)?.first == layout.visibleRows.count - 1)
}

// MARK: Windows

@Test func anOpenListHoldsAWindowManagersInputAndKeepsToItsWorkArea() throws {
    let windows = WindowManager()
    windows.workArea = rectangle(0, 0, 800, 200)
    let (view, other) = (try pickView("a", "b"), try pickView("a"))
    let (frame, otherFrame) = (WindowFrame(view: view), WindowFrame(view: other))
    windows.open(otherFrame, at: Vector2(x: 400, y: 0))
    windows.open(frame, at: .zero)
    #expect(view.popupArea == windows.workArea)
    #expect(!windows.contains(Vector2(x: 790, y: 590)))

    view.open(popupNamed: "pick")
    #expect(windows.hasOpenPopup && windows.contains(Vector2(x: 790, y: 590)))
    windows.bringToFront(otherFrame)
    #expect(!windows.hasOpenPopup && view.openPopup == nil)

    windows.workArea = nil
    #expect(view.popupArea == nil)
}
