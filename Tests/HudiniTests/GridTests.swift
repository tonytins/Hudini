// Grids: controls laid out in cells of one size, in rows that wrap to the grid's width. These read
// documents and run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

nonisolated private let box = "x='0' y='0' width='100' height='60'"
nonisolated private let cells = "cellWidth='28' cellHeight='24'"

private func script(_ body: String, appearance: Appearance? = nil) throws -> UIScript {
    try UIScript(
        data: Data("<UIScript>\n<Window width='200' height='100'/>\n\(body)\n</UIScript>".utf8),
        appearance: appearance
    )
}

// MARK: Reading grids

@Test func aGridReadsItsCellsAndItsControlsInOrder() throws {
    let loaded = try script("""
    <Text name='before' \(box)/>
    <Grid name='g' \(box) cellWidth='40' cellHeight='20' spacing='4'>
      <Button name='one' text='One'/>
      <Text name='two' text='Two'/>
      <TextField name='three'/>
    </Grid>
    <Text name='after' \(box)/>
    """)

    let control = try #require(loaded.control(named: "g"))
    #expect(control.type == .grid)
    #expect(control.grid == UIScript.Grid(
        cellSize: .init(width: 40, height: 20),
        spacing: 4,
        contents: ["one", "two", "three"]
    ))
    // The grid comes before its controls, so they draw over it and take input first.
    #expect(loaded.controls.map(\.name) == ["before", "g", "one", "two", "three", "after"])
    let one = try #require(loaded.control(named: "one"))
    #expect(one.type == .button)
    #expect(one.frame.width == 40)
    #expect(one.frame.height == 20)
    #expect(loaded.ignoredAttributes.isEmpty)
}

@Test func aGridDefaultsToSpacingOf8() throws {
    let grid = try #require(try script("<Grid name='g' \(box) \(cells)/>").control(named: "g")?.grid)

    #expect(grid.spacing == 8)
    #expect(grid.contents.isEmpty)
}

@Test func onlyAGridReadsGridAttributes() throws {
    let loaded = try script("<List name='l' \(box) \(cells)/>")

    #expect(loaded.control(named: "l")?.grid == nil)
    #expect(loaded.ignoredAttributes.map(\.attribute) == ["cellHeight", "cellWidth"])
}

@Test func aControlInAGridListsItsUnknownAttributes() throws {
    let loaded = try script("<Grid name='g' \(box) \(cells)>\n<Button name='b' shape='star'/>\n</Grid>")

    #expect(loaded.ignoredAttributes == [.init(element: "Button", attribute: "shape", line: 4)])
}

@Test func aGridMayBeInATabOrAPane() throws {
    let loaded = try script("""
    <ToolbarItem name='a' title='A' tab='t'/>
    <Tab name='t'>
      <Grid name='inTab' \(box) \(cells)><Button name='one'/></Grid>
    </Tab>
    <Sidebar name='s' width='80'/>
    <Pane name='p' title='P'>
      <Grid name='inPane' \(box) \(cells)><Button name='two'/></Grid>
    </Pane>
    """)

    #expect(loaded.tabs.first?.contents == ["inTab"])
    #expect(loaded.sidebar?.panes.first?.contents == ["inPane"])
    #expect(loaded.control(named: "inTab")?.grid?.contents == ["one"])
    #expect(loaded.control(named: "inPane")?.grid?.contents == ["two"])
}

@Test func gridIsNotRetired() {
    #expect(!UIScript.retiredElements.contains("Grid"))
}

@Test func aGridsCellsRunFromTheLeftRowAfterRow() {
    let grid = UIScript.Grid(cellSize: .init(width: 28, height: 24), contents: [])

    // Five columns of 36 fit across 200, the last without spacing after it.
    #expect(grid.columns(across: 200) == 5)
    #expect(grid.columns(across: 27) == 0)
    #expect(grid.capacity(width: 200, height: 100) == 15)
    #expect(grid.capacity(width: 200, height: 23) == 0)
    #expect(grid.cell(at: 6, width: 200) == Rectangle(x: 36, y: 32, width: 28, height: 24))
}

// MARK: Refusing grids

@Test(arguments: [
    ("cellHeight='24'", "cellWidth"),
    ("cellWidth='28'", "cellHeight"),
])
func aGridNeedsItsCellSize(attributes: String, missing: String) {
    #expect(throws: UIScriptError.missingAttribute(element: "Grid", attribute: missing, line: 3)) {
        try script("<Grid name='g' \(box) \(attributes)/>")
    }
}

@Test(arguments: [
    ("cellWidth='0' cellHeight='24'", "cellWidth", "0"),
    ("cellWidth='28' cellHeight='-1'", "cellHeight", "-1"),
    ("\(cells) spacing='-2'", "spacing", "-2"),
])
func aGridRefusesValuesItCantUse(attributes: String, attribute: String, value: String) {
    #expect(throws: UIScriptError.invalidAttribute(element: "Grid", attribute: attribute, value: value, line: 3)) {
        try script("<Grid name='g' \(box) \(attributes)/>")
    }
}

@Test(arguments: ["<Visual name='v' image='i'/>", "<Grid name='inner' \(cells)/>", "<Item title='A'/>", "<Tab name='t'/>"])
func aGridHoldsOnlyControlsOtherThanGrids(child: String) throws {
    let name = String(child.dropFirst().prefix { $0 != " " })
    #expect(throws: UIScriptError.invalidChild(name, parent: "Grid", line: 5)) {
        try script("<Image name='i' path='i.png'/>\n<Grid name='g' \(box) \(cells)>\n\(child)\n</Grid>")
    }
}

@Test func anItemIsNoLongerPartOfTheFormat() {
    #expect(throws: UIScriptError.unknownElement("Item", line: 3)) {
        try script("<Item title='A'/>")
    }
}

@Test(arguments: ["x", "y", "width", "height", "edgeOffsetLeft", "edgeOffsetRight", "edgeOffsetTop", "edgeOffsetBottom", "centerOffsetX", "centerOffsetY"])
func aControlInAGridTakesNoPlaceOfItsOwn(attribute: String) {
    #expect(throws: UIScriptError.placedGridControl(owner: "b", attribute: attribute, line: 4)) {
        try script("<Grid name='g' \(box) \(cells)>\n<Button name='b' \(attribute)='4'/>\n</Grid>")
    }
}

@Test func aControlInAGridNamesNoTabOrPane() {
    #expect(throws: UIScriptError.containedControlNamesPane(owner: "b", line: 5)) {
        try script("<Sidebar name='s' width='9'/><Pane name='p' title='P'/>\n<Grid name='g' \(box) \(cells)>\n<Button name='b' pane='p'/>\n</Grid>")
    }
    #expect(throws: UIScriptError.tabAttributeOnControl(owner: "b", line: 4)) {
        try script("<Grid name='g' \(box) \(cells)>\n<Button name='b' tab='t'/>\n</Grid>")
    }
}

@Test func aControlInAGridHoldsNothing() {
    #expect(throws: UIScriptError.unexpectedNesting("Text", line: 5)) {
        try script("<Grid name='g' \(box) \(cells)>\n<Button name='b'>\n<Text name='t'/>\n</Button>\n</Grid>")
    }
}

@Test func aGridsControlsMustFitInIt() throws {
    // 28 by 24 cells, 8 apart, fit five across and three down a 200 by 100 grid.
    let buttons = (0..<16).map { "<Button name='b\($0)'/>" }
    let grid = "<Grid name='g' x='0' y='0' width='200' height='100' \(cells)>"

    #expect(throws: UIScriptError.gridOverflow(grid: "g", holds: 16, fits: 15)) {
        try script(grid + buttons.joined() + "</Grid>")
    }
    #expect(try script(grid + buttons.dropLast().joined() + "</Grid>").control(named: "g")?.grid?.contents.count == 15)
}

@Test func aGridsControlsFollowTheUsualRules() {
    #expect(throws: UIScriptError.duplicateName("blue")) {
        try script("<Text name='blue' \(box)/><Grid name='g' \(box) \(cells)><Button name='blue'/></Grid>")
    }
    #expect(throws: UIScriptError.unknownReference(owner: "b", property: "image", reference: "missing")) {
        try script("<Grid name='g' \(box) \(cells)><Button name='b' image='missing'/></Grid>")
    }
    #expect(throws: UIScriptError.missingAttribute(element: "Button", attribute: "name", line: 3)) {
        try script("<Grid name='g' \(box) \(cells)><Button/></Grid>")
    }
}

@Test func aGridNeedsASizeAndTakesNoImageOfItsOwn() {
    #expect(throws: UIScriptError.missingSize(owner: "g")) {
        try script("<Grid name='g' x='0' y='0' \(cells)/>")
    }
    #expect(throws: UIScriptError.invalidImage(owner: "g")) {
        try script("<Image name='i' path='i.png'/><Grid name='g' \(box) \(cells) image='i'/>")
    }
}

@Test func gridErrorsSayWhatAGridHolds() {
    #expect(UIScriptError.invalidChild("Visual", parent: "Grid", line: 4).errorDescription
        == "UIScript line 4: a 'Grid' holds controls other than grids, not 'Visual'.")
    #expect(UIScriptError.invalidChild("Image", parent: "Tab", line: 4).errorDescription
        == "UIScript line 4: a 'Tab' holds controls, visuals, stacks, forms, and a 'Scroll', not 'Image'.")
    #expect(UIScriptError.placedGridControl(owner: "b", attribute: "x", line: 2).errorDescription
        == "UIScript line 2: 'b' is in a grid, which places it in a cell, so it can't have 'x'.")
    #expect(UIScriptError.gridOverflow(grid: "g", holds: 16, fits: 15).errorDescription?
        .hasPrefix("Grid 'g' holds 16 controls, but its cells fit 15.") == true)
}

// MARK: Grids and appearances

@Test func aGridsControlsTakeImagesFromAnAppearance() throws {
    let shared = try Appearance(data: Data("""
    <Appearance>
      <Image name='earthset' path='earthset.png'/>
      <Image name='thumb' path='thumb.png'/>
      <ScrollBar thumb='thumb'/>
    </Appearance>
    """.utf8))

    let loaded = try script("<Grid name='g' \(box) \(cells)><Button name='b' image='earthset'/></Grid>", appearance: shared)

    #expect(loaded.resources.images["earthset"]?.path == "earthset.png")
    // A grid doesn't scroll, so it brings no scroll bar.
    #expect(loaded.scrollBar == nil)
}

// MARK: Grids in a view

// A grid at (10, 20) with 28 by 24 cells, 8 apart: five columns and three rows.
nonisolated private let viewBody = """
<String name='gridTip' table='1' index='1'/>
<String name='twoTip' table='1' index='2'/>
<Grid name='g' x='10' y='20' width='200' height='100' \(cells) tooltip='gridTip'>
  <Button name='one' text='One'/>
  <Button name='two' text='Two' tooltip='twoTip'/>
  <TextField name='field'/>
  <List name='list' selectable='true'/>
  <Slider name='slider'/>
  <Button name='six' text='Six'/>
</Grid>
"""

private func gridView(_ body: String = viewBody) throws -> UIView {
    UIView(script: try script(body), resolveString: { resource in
        ["1": "Pick one", "2": "The second"][String(resource.index)]
    })
}

// The middle of the cell at `index` in the grid at (10, 20), five columns across.
private func cellMiddle(_ index: Int) -> Vector2 {
    Vector2(x: 10 + Float(index % 5) * 36 + 14, y: 20 + Float(index / 5) * 32 + 12)
}

@Test func aViewPlacesAGridsControlsInItsCells() throws {
    let view = try gridView()
    let origin = Vector2(x: 100, y: 50)

    #expect(view.bounds(named: "one", at: origin) == Rectangle(x: 110, y: 70, width: 28, height: 24))
    #expect(view.bounds(named: "six", at: origin) == Rectangle(x: 110, y: 102, width: 28, height: 24))
    #expect(view.bounds(named: "field", at: .zero) == Rectangle(x: 82, y: 20, width: 28, height: 24))
}

@Test func aGridsControlsReportTheirOwnEvents() throws {
    let view = try gridView()

    #expect(view.pressButton(at: cellMiddle(1), origin: .zero) == .pressed(control: "two"))
    #expect(view.pressButton(at: cellMiddle(5), origin: .zero) == .pressed(control: "six"))
    // Between cells, nothing is pressed.
    #expect(view.pressButton(at: Vector2(x: 10 + 31, y: 30), origin: .zero) == nil)
    view.list(named: "list")?.items = ["Oak"]
    #expect(view.selectItem(at: Vector2(x: 10 + 108 + 4, y: 20 + 7), origin: .zero, time: 0)
        == .selected(control: "list", index: 0, item: nil))
    #expect(view.beginSliderDrag(at: cellMiddle(4), origin: .zero))
}

@Test func aGridsControlsShowWithItsGrid() throws {
    let view = try gridView()

    view.setHidden(true, named: "g")
    #expect(view.pressButton(at: cellMiddle(0), origin: .zero) == nil)
    #expect(!view.isShown("one"))
    // The host hid the grid, not its controls.
    #expect(!view.isHidden(named: "one"))
    view.setHidden(false, named: "g")
    #expect(view.pressButton(at: cellMiddle(0), origin: .zero) == .pressed(control: "one"))
}

@Test func aGridInATabThatIsntShowingHidesItsControls() throws {
    let view = try gridView("""
    <ToolbarItem name='aTab' title='A' tab='a'/>
    <ToolbarItem name='bTab' title='B' tab='b'/>
    <Tab name='a'/>
    <Tab name='b'><Grid name='g' x='10' y='20' width='200' height='100' \(cells)><Button name='one'/><TextField name='field'/></Grid></Tab>
    """)

    #expect(view.pressButton(at: cellMiddle(0), origin: .zero) == nil)
    view.setSelected(true, named: "bTab")
    #expect(view.pressButton(at: cellMiddle(0), origin: .zero) == .pressed(control: "one"))

    // Switching away takes the keyboard from a field in the grid.
    let field = try #require(view.textField(named: "field"))
    field.setFocused(true)
    view.setSelected(true, named: "aTab")
    #expect(!field.isFocused)
}

@Test func aGridsControlsThatNoLongerFitDontShow() throws {
    // A grid one row high that stretches with the window: five cells across 200, three across 100.
    let view = try gridView("""
    <Grid name='g' x='0' y='0' width='200' height='24' edgeOffsetLeft='0' edgeOffsetRight='0' \(cells)>
      <Button name='b0'/><Button name='b1'/><Button name='b2'/><Button name='b3'/><Button name='b4'/>
    </Grid>
    """)

    #expect(view.isShown("b4"))
    view.setWindowSize(Vector2(x: 100, y: 100))
    #expect(view.isShown("b2"))
    #expect(!view.isShown("b3"))
    #expect(view.pressButton(at: Vector2(x: 14, y: 36), origin: .zero) == nil)

    view.setBounds(Rectangle(x: 0, y: 0, width: 200, height: 56), named: "g")
    #expect(view.isShown("b4"))
    #expect(view.bounds(named: "b4", at: .zero) == Rectangle(x: 144, y: 0, width: 28, height: 24))
}

@Test func aGridsControlShowsItsOwnTooltipAndTheGridItsBetween() throws {
    let view = try gridView()

    view.updateTooltip(pointer: cellMiddle(1), origin: .zero, elapsed: 1)
    #expect(view.pendingTooltip == "two")

    // A control without one shows none; the grid's shows between cells.
    view.updateTooltip(pointer: cellMiddle(0), origin: .zero, elapsed: 1)
    #expect(view.pendingTooltip == nil)
    view.updateTooltip(pointer: Vector2(x: 10 + 31, y: 30), origin: .zero, elapsed: 1)
    #expect(view.pendingTooltip == "g")
}

// MARK: Buttons a host draws

@Test func aHostCanDrawSomeButtonsItself() throws {
    let view = try gridView("""
    <Grid name='swatches' x='0' y='0' width='200' height='100' \(cells)>
      <Button name='blue'/>
      <Button name='teal'/>
    </Grid>
    """)
    var drawn: [String: (bounds: Rectangle, state: UIScript.ButtonState)] = [:]
    view.drawButton = { name, bounds, state in
        drawn[name] = (bounds, state)
        return true
    }
    view.setSelected(true, named: "teal")
    view.setDisabled(true, named: "blue")

    view.draw(at: Vector2(x: 5, y: 5))

    #expect(drawn["blue"]?.bounds == Rectangle(x: 5, y: 5, width: 28, height: 24))
    #expect(drawn["blue"]?.state == .disabled)
    #expect(drawn["teal"]?.bounds == Rectangle(x: 41, y: 5, width: 28, height: 24))
    #expect(drawn["teal"]?.state == .pressed)
    // A button the host draws still reports its presses.
    #expect(view.pressButton(at: Vector2(x: 50, y: 15), origin: Vector2(x: 5, y: 5)) == .pressed(control: "teal"))
}

@Test func aHiddenButtonIsntOfferedToTheHost() throws {
    let view = try gridView("<Grid name='g' x='0' y='0' width='200' height='100' \(cells)><Button name='b'/></Grid>")
    var names: [String] = []
    view.drawButton = { name, _, _ in
        names.append(name)
        return true
    }
    view.setHidden(true, named: "g")

    view.draw(at: .zero)

    #expect(names.isEmpty)
}
