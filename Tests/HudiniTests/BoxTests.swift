// Boxes and a panel's style: what a document may say about them, where a box goes, and that neither
// gets in the way of what's on it. These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

nonisolated private let window = "<Window width='400' height='300'/>"

private func script(_ body: String, root: String = window, appearance: Appearance? = nil) throws -> UIScript {
    try UIScript(data: Data("<UIScript version='1'>\n\(root)\n\(body)\n</UIScript>".utf8), appearance: appearance)
}

private func view(_ body: String, root: String = window) throws -> UIView {
    UIView(script: try script(body, root: root))
}

private func rectangle(_ x: Float, _ y: Float, _ width: Float, _ height: Float) -> Rectangle {
    Rectangle(x: x, y: y, width: width, height: height)
}

nonisolated private let placed = "x='10' y='20' width='100' height='50'"

// A column 100 wide with a 20-pixel button in it, and a box around it.
private let speech = """
    <Box name='speech' around='page' padding='6'/>
    <VStack name='page' x='20' y='30' width='100' spacing='10'>
      <Button name='first' height='20'/>
      <Button name='second' height='20'/>
    </VStack>
    """

// MARK: Reading

@Test func boxesAreReadInOrderAndApartFromControls() throws {
    let script = try script("""
        <Style name='pale' backgroundColor='#FFFFFF'/>
        <Box name='back' \(placed) style='pale'/>
        <Button name='go' \(placed)/>
        <Box name='front' \(placed)/>
        """)
    #expect(script.boxes.map(\.name) == ["back", "front"])
    #expect(script.boxes.map(\.style) == ["pale", nil])
    #expect(script.controls.map(\.name) == ["go"])
    #expect(script.ignoredAttributes.isEmpty)
}

@Test func aBoxCanSitInATabAPaneOrAForm() throws {
    let tabs = try view("""
        <ToolbarItem name='oneItem' title='One' tab='one'/><ToolbarItem name='twoItem' title='Two' tab='two'/>
        <Tab name='one'><Box name='a' \(placed)/></Tab>
        <Tab name='two'><Form name='form'><Box name='b' \(placed)/></Form></Tab>
        """)
    #expect(tabs.isShown("a") && !tabs.isShown("b"))
    tabs.setSelected(true, named: "twoItem")
    #expect(!tabs.isShown("a") && tabs.isShown("b"))

    let panes = try view("""
        <Sidebar name='side' width='100'/>
        <Pane name='one' title='One'><Box name='a' \(placed)/></Pane>
        <Pane name='two' title='Two'><Box name='b' \(placed)/></Pane>
        """)
    #expect(panes.isShown("a") && !panes.isShown("b"))
}

@Test(arguments: [
    "<Box \(placed)/>",
    "<Box name='a' x='1' y='2'/>",
    "<Box name='a' x='1' y='2' width='10'/>",
    "<Box name='a' x='1' y='2' width='-10' height='5'/>",
    "<Box name='a' \(placed) style='nowhere'/>",
    "<Box name='a' \(placed) padding='4'/>",
    "<Box name='a' \(placed)/><Button name='a' \(placed)/>",
    "<Box name='a' \(placed)><Button name='b' \(placed)/></Box>",
    "<Box name='a' \(placed) tab='one'/>",
    "<Box name='a' \(placed) pane='one'/>",
    "<Box name='a' around='nowhere'/>",
    "<Box name='a' around='go'/><Button name='go' \(placed)/>",
    "<Box name='a' around='page' padding='-1'/><VStack name='page' x='0' y='0' width='10'/>",
    "<Box name='a' around='page' width='10'/><VStack name='page' x='0' y='0' width='10'/>",
    "<Box name='a' around='page' edgeOffsetLeft='1'/><VStack name='page' x='0' y='0' width='10'/>",
    "<VStack name='page' x='0' y='0' width='10'><Box name='a' width='10' height='10'/></VStack>",
    "<Grid name='grid' \(placed) cellWidth='10' cellHeight='10'><Box name='a'/></Grid>",
])
func aBoxThatCantBeDrawnRefusesTheDocument(body: String) {
    #expect(throws: UIScriptError.self) {
        try script(body)
    }
}

// MARK: Where it goes

@Test func aBoxFollowsItsEdgeOffsetsAndTheHost() throws {
    let view = try view("<Box name='a' x='0' y='5' width='10' height='20' edgeOffsetLeft='10' edgeOffsetRight='30'/>")
    #expect(view.bounds(named: "a", at: .zero) == rectangle(10, 5, 360, 20))
    view.setWindowSize(Vector2(x: 500, y: 300))
    #expect(view.bounds(named: "a", at: .zero) == rectangle(10, 5, 460, 20))
    view.setBounds(rectangle(1, 2, 3, 4), named: "a")
    #expect(view.bounds(named: "a", at: Vector2(x: 10, y: 10)) == rectangle(11, 12, 3, 4))
}

@Test func aBoxAroundAStackFollowsItsSize() throws {
    let view = try view(speech)
    #expect(view.bounds(named: "speech", at: .zero) == rectangle(14, 24, 112, 62))
    #expect(view.fittingHeight(margin: 4) == 90)

    view.setHidden(true, named: "second")
    #expect(view.bounds(named: "speech", at: .zero) == rectangle(14, 24, 112, 32))

    view.setBounds(rectangle(0, 0, 200, 0), named: "page")
    #expect(view.bounds(named: "speech", at: .zero) == rectangle(-6, -6, 212, 32))
}

@Test func aBoxAroundNothingShownIsHidden() throws {
    let view = try view(speech)
    #expect(view.isShown("speech"))
    view.setHidden(true, named: "first")
    view.setHidden(true, named: "second")
    #expect(!view.isShown("speech"))
    view.setHidden(false, named: "first")
    #expect(view.isShown("speech"))
    view.setHidden(true, named: "page")
    #expect(!view.isShown("speech"))
}

@Test func aBoxAroundWhatHangsFromTheBottomDoesntStretchTheWindow() throws {
    let view = try view("""
        <Box name='a' around='page' padding='6'/>
        <VStack name='page' x='0' y='0' edgeOffsetBottom='10' width='100'><Button name='b' height='20'/></VStack>
        <Button name='c' x='0' y='0' width='10' height='40'/>
        """)
    #expect(view.fittingHeight() == 40)
}

// MARK: Input

@Test func aBoxLeavesClicksToWhatsOnItWhereverItsWritten() throws {
    let view = try view("""
        <Button name='go' x='20' y='30' width='20' height='20'/>
        <List name='list' x='50' y='30' width='50' height='30' selectable='true'/>
        <Box name='a' \(placed)/>
        """)
    #expect(view.pressButton(at: Vector2(x: 25, y: 35), origin: .zero) == .pressed(control: "go"))
    view.list(named: "list")?.items = ["One"]
    #expect(view.selectItem(at: Vector2(x: 60, y: 40), origin: .zero, time: 0) == .selected(control: "list", index: 0, item: nil))
}

@Test func aBoxKeepsClicksFromTheGameUnlessItsHidden() throws {
    let view = try view("<Box name='a' \(placed)/>")
    let inside = Vector2(x: 15, y: 25)
    #expect(view.containsPoint(inside, origin: .zero))
    #expect(!view.containsPoint(Vector2(x: 5, y: 5), origin: .zero))
    view.setHidden(true, named: "a")
    #expect(!view.containsPoint(inside, origin: .zero))
}

// MARK: A panel's style

private func panel(_ attributes: String) -> String {
    "<Panel width='200' height='40' \(attributes)/>"
}

@Test func aPanelTakesAStyleAndAWindowIgnoresOne() throws {
    let bar = "<Style name='bar' backgroundColor='panel'/>"
    #expect(try script(bar, root: panel("edge='bottom' style='bar'")).panelStyle == "bar")
    #expect(try script(bar, root: panel("edge='bottom'")).panelStyle == nil)
    #expect(throws: UIScriptError.self) {
        try script("", root: panel("edge='bottom' style='bar'"))
    }
    let window = try script(bar, root: "<Window width='10' height='10' style='bar'/>")
    #expect(window.panelStyle == nil)
    #expect(window.ignoredAttributes.map(\.attribute) == ["style"])
}

@Test func aStyledPanelIsAllPartOfTheInterface() throws {
    let empty = Vector2(x: 199, y: 39)
    let bar = "<Style name='bar' backgroundColor='panel'/>"
    #expect(try view(bar, root: panel("edge='top' style='bar'")).containsPoint(empty, origin: .zero))
    #expect(try !view(bar, root: panel("edge='top'")).containsPoint(empty, origin: .zero))
}

@Test func aPanelsLineFacesTheGame() {
    let bounds = rectangle(5, 100, 200, 40)
    #expect(UIView.panelLine(of: bounds, edge: .bottom) == rectangle(5, 100, 200, 1))
    #expect(UIView.panelLine(of: bounds, edge: .top) == rectangle(5, 139, 200, 1))
}

@Test func boxesAndPanelsTakeStylesFromAnAppearance() throws {
    let appearance = try Appearance(data: Data("""
        <Appearance version='1'><Style name='pale' backgroundColor='#FFFFFF'/><Style name='bar' backgroundColor='#000000'/></Appearance>
        """.utf8))
    let script = try script("<Box name='a' \(placed) style='pale'/>", root: panel("edge='top' style='bar'"), appearance: appearance)
    #expect(Set(script.styles.keys).isSuperset(of: ["pale", "bar"]))
}
