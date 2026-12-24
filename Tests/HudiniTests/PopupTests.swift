// Popups: how they're read, what they hold, and where an open list goes. These run without a window,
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

@Test func aPopupBringsItsAppearancesStylesForItsFigures() throws {
    let appearance = try Appearance(data: Data("""
        <Appearance version='1'><Style name='cost' textColor='#FF0000'/></Appearance>
        """.utf8))
    #expect(try script(pick, appearance: appearance).styles["cost"] != nil)
    #expect(try script("", appearance: appearance).styles["cost"] == nil)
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
    // 100 for the longer line, 16 and 30 for the figure, and 24 for the edges.
    list.rows = [PopupRow(name: "a", title: "Low", detail: "Costs less", figure: "-$5"), PopupRow(name: "b", title: "High")]
    #expect(layout(list, by: rectangle(0, 0, 50, 20)).bounds.width == 170)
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

@Test func aListTallerThanItsAreaScrollsToItsPick() {
    var list = list(count: 50)
    list.pickedName = "20"
    list.prepareToOpen()
    let placed = layout(list, by: rectangle(50, 40, 20, 20))
    #expect(placed.isScrolling && placed.shownCount == 14)
    #expect(placed.visibleRows == 20..<34)
    #expect(placed.bounds.height == 288)
    // 30 for the words, 24 for the edges, and 15 for the scroll bar, which the rows stop short of.
    #expect(placed.bounds.width == 69)
    #expect(placed.rowBounds(20)?.width == 46)
    #expect(placed.rowBounds(19) == nil)

    list.pickedName = "49"
    list.prepareToOpen()
    #expect(layout(list, by: rectangle(50, 40, 20, 20)).visibleRows == 36..<50)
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
