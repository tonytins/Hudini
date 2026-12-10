// Containers: grids, tabs, and panes, which hold controls and say where each goes. These read
// documents and run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String) throws -> UIScript {
    try UIScript(data: Data("<UIScript>\n<Window width='200' height='100'/>\n\(body)\n</UIScript>".utf8))
}

nonisolated private let body = """
<ToolbarItem name='aTab' title='A' tab='a'/>
<Tab name='a'>
  <Text name='label' x='4' y='4' width='40' height='12'/>
  <Grid name='g' x='10' y='20' width='100' height='24' cellWidth='28' cellHeight='24'>
    <Button name='one'/><Button name='two'/>
  </Grid>
</Tab>
<Sidebar name='s' width='60'/>
<Pane name='p' title='P'><Button name='inPane' x='0' y='60' width='20' height='20'/></Pane>
"""

@Test func aDocumentListsItsContainersByName() throws {
    let containers = try script(body).containers

    #expect(containers.keys.sorted() == ["a", "g", "p"])
    #expect(containers["a"]?.contents == ["label", "g"])
    #expect(containers["g"]?.contents == ["one", "two"])
    #expect(containers["p"]?.contents == ["inPane"])
}

@Test func tabsAndPanesLeaveTheirContentsWhereTheyAre() throws {
    let loaded = try script(body)
    let size = UIScript.Size(width: 200, height: 100)

    #expect(loaded.containers["a"]?.placement(ofContentAt: 0, in: size) == .own)
    #expect(loaded.containers["p"]?.placement(ofContentAt: 0, in: size) == .own)
}

@Test func aGridPlacesItsControlsInCellsOrHidesThem() {
    let grid = UIScript.Grid(cellSize: .init(width: 28, height: 24), spacing: 8, contents: ["a", "b", "c"])

    #expect(grid.placement(ofContentAt: 1, in: .init(width: 100, height: 24))
        == .at(Rectangle(x: 36, y: 0, width: 28, height: 24)))
    // Two cells fit across 70, so the third has no room.
    #expect(grid.placement(ofContentAt: 2, in: .init(width: 70, height: 24)) == .hidden)
}

@Test func aViewPlacesContentsThroughTheirContainers() throws {
    let view = UIView(script: try script(body))

    // A tab's content keeps its frame; a grid in the tab places its own.
    #expect(view.bounds(named: "label", at: Vector2(x: 1, y: 1)) == Rectangle(x: 5, y: 5, width: 40, height: 12))
    #expect(view.bounds(named: "two", at: .zero) == Rectangle(x: 46, y: 20, width: 28, height: 24))
}

@Test func hidingAContainerHidesWhatItHolds() throws {
    let view = UIView(script: try script(body))
    #expect(view.isShown("label") && view.isShown("one") && view.isShown("inPane"))

    view.setHidden(true, named: "a")
    #expect(!view.isShown("label"))
    // A grid in the tab goes with it, and so does what the grid holds.
    #expect(!view.isShown("g") && !view.isShown("one"))
    #expect(view.isShown("inPane"))
    #expect(!view.isHidden(named: "one"))

    view.setHidden(false, named: "a")
    #expect(view.isShown("one"))
}
