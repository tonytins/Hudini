// Stacks: what a document may say about one, how it shares out its room, and what moves when its
// contents change. These run without a window, where words measure as empty, so text is as tall as
// its line breaks make it: 14 pixels a line, with 4 between.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String) throws -> UIScript {
    try UIScript(data: Data("<UIScript version='1'>\n<Window width='400' height='300'/>\n\(body)\n</UIScript>".utf8))
}

private func view(_ body: String) throws -> UIView {
    UIView(script: try script(body))
}

private func button(_ name: String, _ width: Int = 40, _ height: Int = 20) -> String {
    "<Button name='\(name)' width='\(width)' height='\(height)'/>"
}

private func rectangle(_ x: Float, _ y: Float, _ width: Float, _ height: Float) -> Rectangle {
    Rectangle(x: x, y: y, width: width, height: height)
}

private func bounds(_ view: UIView, _ name: String) -> Rectangle? {
    view.bounds(named: name, at: .zero)
}

// MARK: Reading

@Test func aDocumentListsItsStacksOutermostFirst() throws {
    let script = try script("""
        <VStack name='page' x='1' y='2' width='100'>
          <HStack name='row' align='center' spacing='3'>\(button("a"))</HStack>
          <Text name='words'/>
        </VStack>
        """)
    #expect(script.stacks.map(\.name) == ["page", "row"])
    let page = try #require(script.stack(named: "page"))
    #expect((page.axis, page.spacing, page.alignment) == (.vertical, 8, .top))
    #expect(page.contents == ["row", "words"])
    let row = try #require(script.stack(named: "row"))
    #expect((row.axis, row.spacing, row.alignment) == (.horizontal, 3, .center))
    #expect(script.containers["row"]?.contents == ["a"])
    #expect(script.ignoredAttributes.isEmpty)
}

@Test(arguments: ["x", "y", "edgeOffsetLeft", "edgeOffsetRight", "edgeOffsetTop", "edgeOffsetBottom", "centerOffsetX", "centerOffsetY"])
func whatsInAStackTakesNoPosition(attribute: String) {
    for element in ["Text", "Visual", "VStack", "Grid"] {
        #expect(throws: UIScriptError.placedStackContent(owner: "a", attribute: attribute, line: 3)) {
            try script("<HStack name='s' x='0' y='0' width='9'><\(element) name='a' \(attribute)='1'/></HStack>")
        }
    }
}

@Test func aStackRefusesWhatItCannotHold() {
    #expect(throws: UIScriptError.invalidChild("Form", parent: "VStack", line: 3)) {
        try script("<VStack name='s' x='0' y='0' width='9'><Form name='f'/></VStack>")
    }
    #expect(throws: UIScriptError.invalidChild("Style", parent: "HStack", line: 3)) {
        try script("<HStack name='s' x='0' y='0' width='9'><Style name='f'/></HStack>")
    }
    #expect(throws: UIScriptError.invalidChild("VStack", parent: "Grid", line: 3)) {
        try script("<Grid name='g' x='0' y='0' width='90' height='90' cellWidth='9' cellHeight='9'><VStack name='s'/></Grid>")
    }
}

@Test func theOutermostStackNeedsAWidth() throws {
    #expect(throws: UIScriptError.missingStackWidth(owner: "s")) { try script("<VStack name='s' x='0' y='0'/>") }
    #expect(throws: UIScriptError.missingStackWidth(owner: "s")) {
        try script("<VStack name='s' x='0' y='0' edgeOffsetLeft='5'/>")
    }
    _ = try script("<VStack name='s' x='0' y='0' edgeOffsetLeft='5' edgeOffsetRight='5'/>")
}

@Test func whatHasNoHeightOfItsOwnNeedsOne() throws {
    for element in ["Button", "TextArea", "List", "Region", "Visual", "Checkbox"] {
        #expect(throws: UIScriptError.missingSize(owner: "a")) {
            try script("<VStack name='s' x='0' y='0' width='9'><\(element) name='a'/></VStack>")
        }
    }
    _ = try script("""
        <VStack name='s' x='0' y='0' width='9'>
          <Text name='a'/><FormattedText name='b'/><Grid name='c' cellWidth='5' cellHeight='5'/><Region name='d' height='4'/>
        </VStack>
        """)
}

@Test func badAttributesRefuseTheDocumentAndAHeightIsListed() throws {
    for attributes in ["width='9' spacing='-1'", "width='9' align='middle'", "width='-5'", "width='9' pane='p'", "width='9' tab='t'"] {
        #expect(throws: UIScriptError.self) { try script("<HStack name='s' x='0' y='0' \(attributes)/>") }
    }
    let ignored = try script("<VStack name='s' x='0' y='0' width='9' height='9' align='center'/>").ignoredAttributes
    #expect(ignored.map(\.attribute).sorted() == ["align", "height"])
}

@Test func stacksNestSixteenDeepAndNoMore() throws {
    func nested(_ depth: Int) -> String {
        (1...depth).map { "<VStack name='s\($0)' \($0 == 1 ? "x='0' y='0' width='9'" : "")>" }.joined()
            + "<Text name='words'/>" + String(repeating: "</VStack>", count: depth)
    }
    let view = try view(nested(16))
    #expect(bounds(view, "words") == rectangle(0, 0, 9, 14))
    #expect(throws: UIScriptError.stacksTooDeep(name: "s17", line: 3)) { try script(nested(17)) }
}

// MARK: Placing

@Test func aColumnPlacesItsContentsByTheirHeights() throws {
    let view = try view("""
        <VStack name='page' x='10' y='20' width='200' spacing='5'>
          <Text name='words' text='one&#10;two'/>\(button("go"))<FormattedText name='note' text='x'/>
        </VStack>
        """)
    #expect(bounds(view, "words") == rectangle(10, 20, 200, 32))
    #expect(bounds(view, "go") == rectangle(10, 57, 40, 20))
    #expect(bounds(view, "note") == rectangle(10, 82, 200, 26))
    #expect(bounds(view, "page") == rectangle(10, 20, 200, 88))
    #expect(view.bounds(named: "go", at: Vector2(x: 100, y: 100)) == rectangle(110, 157, 40, 20))
}

@Test func aRowSharesWhatsLeftEquallyAndEndsAtItsEdge() throws {
    let view = try view("""
        <HStack name='row' x='0' y='0' width='201' spacing='10'>
          \(button("a", 50))<Text name='b'/><Text name='c'/>
        </HStack>
        """)
    // 201 less 50 and two gaps leaves 131: 65 and 66.
    #expect(bounds(view, "b") == rectangle(60, 0, 65, 14))
    #expect(bounds(view, "c") == rectangle(135, 0, 66, 14))
}

@Test(arguments: [("top", Float(0)), ("center", 3), ("bottom", 6)])
func aRowLinesUpItsShorterContents(align: String, y: Float) throws {
    let view = try view("<HStack name='row' x='0' y='0' width='200' align='\(align)'>\(button("a"))<Text name='b'/></HStack>")
    #expect(bounds(view, "b")?.y == y)
    #expect(bounds(view, "a")?.y == 0)
}

@Test func anEmptyStackPushesWhatFollowsToTheEnd() throws {
    let view = try view("<HStack name='row' x='0' y='0' width='200'>\(button("a"))<HStack name='gap'/>\(button("b"))</HStack>")
    #expect(bounds(view, "b") == rectangle(160, 0, 40, 20))
}

@Test func aRowTooNarrowForItsContentsRunsPastItsEdge() throws {
    let view = try view("<HStack name='row' x='0' y='0' width='50'>\(button("a"))<Text name='b'/>\(button("c"))</HStack>")
    #expect(bounds(view, "b") == rectangle(48, 0, 0, 14))
    #expect(bounds(view, "c") == rectangle(56, 0, 40, 20))
}

@Test func aStackMayFollowTheWindowsEdges() throws {
    let view = try view("""
        <VStack name='low' x='0' y='0' edgeOffsetLeft='10' edgeOffsetRight='20' edgeOffsetBottom='5'><Text name='a'/></VStack>
        <VStack name='both' x='0' y='0' width='9' edgeOffsetTop='7' edgeOffsetBottom='5'><Text name='b'/></VStack>
        """)
    #expect(bounds(view, "a") == rectangle(10, 281, 370, 14))
    #expect(bounds(view, "b")?.y == 7)
    view.setWindowSize(Vector2(x: 200, y: 100))
    #expect(bounds(view, "a") == rectangle(10, 81, 170, 14))
}

@Test func aGridInAStackIsAsTallAsItsRows() throws {
    let view = try view("""
        <VStack name='page' x='0' y='0' width='108'>
          <Grid name='g' cellWidth='50' cellHeight='30'><Button name='a'/><Button name='b'/><Button name='c'/></Grid>
          \(button("after"))
        </VStack>
        """)
    #expect(bounds(view, "c") == rectangle(0, 38, 50, 30))
    #expect(bounds(view, "after")?.y == 76)
    #expect(view.isShown("c"))
    view.setHidden(true, named: "c")
    #expect(bounds(view, "after")?.y == 38)
    view.setHidden(true, named: "a")
    #expect(bounds(view, "b")?.x == 58)
}

// MARK: Changing

@Test func hidingGivesUpTheRoomAndShowingTakesItBack() throws {
    let view = try view("""
        <VStack name='page' x='0' y='0' width='100' spacing='10'>
          \(button("a"))<HStack name='row'>\(button("b"))\(button("c"))</HStack>\(button("d"))
        </VStack>
        """)
    #expect(bounds(view, "d")?.y == 60)
    view.setHidden(true, named: "a")
    #expect(bounds(view, "d")?.y == 30)
    // A row with everything in it hidden goes, with its spacing.
    view.setHidden(true, named: "b")
    view.setHidden(true, named: "c")
    #expect(bounds(view, "d")?.y == 0)
    #expect(!view.isShown("row"))
    view.setHidden(true, named: "d")
    #expect(bounds(view, "page")?.height == 0)
    for name in ["a", "b", "c", "d"] {
        view.setHidden(false, named: name)
    }
    #expect(bounds(view, "d")?.y == 60)
}

@Test func hidingAStackHidesWhatItHolds() throws {
    let view = try view("<VStack name='page' x='0' y='0' width='100'><HStack name='row'>\(button("a"))</HStack>\(button("b"))</VStack>")
    view.setHidden(true, named: "row")
    #expect(!view.isShown("a"))
    #expect(!view.isHidden(named: "a"))
    #expect(bounds(view, "b")?.y == 0)
    #expect(view.pressButton(at: Vector2(x: 5, y: 5), origin: .zero) == .pressed(control: "b"))
}

@Test func longerWordsMoveWhatFollowsAndTheWindowCanFitThem() throws {
    let view = try view("""
        <VStack name='page' x='12' y='12' width='100'><Text name='words'/>\(button("go"))</VStack>
        <Button name='corner' x='0' y='0' width='10' height='10' edgeOffsetBottom='4'/>
        """)
    view.setText("one", named: "words")
    #expect(view.fittingHeight(margin: 12) == 66)
    view.setText("one\ntwo\nthree", named: "words")
    #expect(bounds(view, "go")?.y == 70)
    #expect(view.fittingHeight(margin: 12) == 102)
    view.setWindowSize(Vector2(x: 124, y: view.fittingHeight(margin: 12)))
    // What's anchored to the bottom doesn't push the window down.
    #expect(view.fittingHeight(margin: 12) == 102)
    view.theme = InterfaceTheme(textSizes: .init(body: 20))
    #expect(bounds(view, "go")?.y == 88)
}

@Test func aWindowWithNothingShownFitsItsMargin() throws {
    let view = try view("<VStack name='page' x='12' y='12' width='100'><Text name='words'/></VStack>")
    view.setHidden(true, named: "page")
    #expect(view.fittingHeight(margin: 5) == 5)
}

@Test func placingSomethingTakesItOutOfItsStack() throws {
    let view = try view("""
        <VStack name='page' x='0' y='0' width='100'>
          \(button("a"))<HStack name='row'><Text name='words'/></HStack>\(button("b"))
        </VStack>
        """)
    view.setBounds(rectangle(300, 200, 30, 30), named: "a")
    #expect(bounds(view, "a") == rectangle(300, 200, 30, 30))
    #expect(view.isShown("a"))
    #expect(bounds(view, "b")?.y == 22)
    // A stack takes the place and width, and keeps its own height.
    view.setBounds(rectangle(200, 100, 80, 999), named: "row")
    #expect(bounds(view, "row") == rectangle(200, 100, 80, 14))
    #expect(bounds(view, "words") == rectangle(200, 100, 80, 14))
    #expect(bounds(view, "b")?.y == 0)
}

@Test func aFormFindsItsControlsInItsStacks() throws {
    let view = try view("""
        <Form name='f' submit='go'>
          <VStack name='page' x='0' y='0' width='100'>
            <TextField name='field' height='20' text='hello'/>
            <HStack name='row'>\(button("go"))</HStack>
          </VStack>
        </Form>
        """)
    #expect(view.pressButton(at: Vector2(x: 5, y: 30), origin: .zero) == .submittedForm(form: "f", texts: ["field": "hello"]))
}

@Test func aStackInATabShowsWithIt() throws {
    let view = try view("""
        <ToolbarItem name='i' title='I' tab='one'/><ToolbarItem name='j' title='J' tab='two'/>
        <Tab name='one'/><Tab name='two'><VStack name='page' x='5' y='5' width='100'>\(button("a"))</VStack></Tab>
        """)
    #expect(!view.isShown("a"))
    view.setSelected(true, named: "j")
    #expect(view.isShown("a"))
    #expect(bounds(view, "a") == rectangle(5, 5, 40, 20))
}

@Test func anAppearanceKeepsADocumentsStacks() throws {
    let appearance = try Appearance(data: Data("<Appearance version='1'/>".utf8))
    let data = Data("<UIScript><Window width='9' height='9'/><VStack name='s' x='0' y='0' width='9'/></UIScript>".utf8)
    #expect(try UIScript(data: data, appearance: appearance).stacks.map(\.name) == ["s"])
}

@Test func aSnapshotListsWhatsInAStackWhereItIs() throws {
    let view = try view("<VStack name='page' x='5' y='5' width='100'>\(button("a"))\(button("b"))</VStack>")
    let snapshot = view.snapshot(at: Vector2(x: 10, y: 10))
    #expect(snapshot.map(\.name) == ["a", "b"])
    #expect(snapshot.last?.bounds == rectangle(15, 43, 40, 20))
}
