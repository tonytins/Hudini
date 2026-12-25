// Centering on an axis, and where a button's words start. These run without a window.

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

private func rectangle(_ x: Float, _ y: Float, _ width: Float, _ height: Float) -> Rectangle {
    Rectangle(x: x, y: y, width: width, height: height)
}

// MARK: Centering

@Test func somethingCenteredStaysInTheMiddleAsTheWindowGrows() throws {
    let view = try view("<Button name='b' x='1' y='2' width='100' height='20' centerOffsetX='0' centerOffsetY='0'/>")
    #expect(view.script.ignoredAttributes.isEmpty)
    #expect(view.bounds(named: "b", at: .zero) == rectangle(150, 140, 100, 20))
    view.setWindowSize(Vector2(x: 800, y: 600))
    #expect(view.bounds(named: "b", at: Vector2(x: 10, y: 20)) == rectangle(360, 310, 100, 20))
}

@Test func anOffsetMovesItFromTheMiddle() throws {
    let view = try view("<Region name='r' x='0' y='0' width='100' height='20' centerOffsetX='-30' centerOffsetY='40'/>")
    #expect(view.bounds(named: "r", at: .zero) == rectangle(120, 180, 100, 20))
}

@Test func eachAxisIsCenteredOnItsOwn() throws {
    let view = try view("""
        <Region name='across' x='0' y='7' width='100' height='20' centerOffsetX='0'/>
        <Region name='down' x='7' y='0' width='100' height='20' centerOffsetY='0' edgeOffsetRight='5'/>
        """)
    #expect(view.bounds(named: "across", at: .zero) == rectangle(150, 7, 100, 20))
    #expect(view.bounds(named: "down", at: .zero) == rectangle(295, 140, 100, 20))
}

@Test func anOddRoomStillGivesAWholePixel() throws {
    let view = try view("<Region name='r' x='0' y='0' width='101' height='21' centerOffsetX='0' centerOffsetY='0'/>")
    #expect(view.bounds(named: "r", at: .zero) == rectangle(149, 139, 101, 21))
}

@Test func somethingTooBigRunsPastBothEdgesAlike() throws {
    let view = try view("<Region name='r' x='0' y='0' width='500' height='400' centerOffsetX='0' centerOffsetY='0'/>")
    #expect(view.bounds(named: "r", at: .zero) == rectangle(-50, -50, 500, 400))
}

@Test func aCenteredStackIsPlacedByTheHeightOfWhatItHolds() throws {
    let view = try view("""
        <Box name='back' around='menu' padding='10'/>
        <VStack name='menu' x='0' y='0' width='100' spacing='10' centerOffsetX='0' centerOffsetY='0'>
          <Button name='first' height='20'/>
          <Button name='second' height='20'/>
        </VStack>
        """)
    #expect(view.bounds(named: "menu", at: .zero) == rectangle(150, 125, 100, 50))
    #expect(view.bounds(named: "second", at: .zero) == rectangle(150, 155, 100, 20))
    #expect(view.bounds(named: "back", at: .zero) == rectangle(140, 115, 120, 70))
    view.setHidden(true, named: "second")
    #expect(view.bounds(named: "menu", at: .zero) == rectangle(150, 140, 100, 20))
}

@Test func aPageCentersItsContentsAcrossIt() throws {
    let view = try view("""
        <Scroll name='page' x='100' y='0' width='200' height='300'>
          <Button name='b' x='0' y='10' width='50' height='20' centerOffsetX='0'/>
        </Scroll>
        """)
    #expect(view.bounds(named: "b", at: .zero) == rectangle(175, 10, 50, 20))
}

@Test func aPageHasNoMiddleDownIt() {
    for contents in [
        "<Button name='b' x='0' y='0' width='10' height='10' centerOffsetY='0'/>",
        "<VStack name='b' x='0' y='0' width='10' centerOffsetY='0'/>",
    ] {
        #expect(throws: UIScriptError.centerOffsetInScroll(owner: "b", line: 4)) {
            try script("<Scroll name='page' x='0' y='0' width='100' height='100'>\n\(contents)\n</Scroll>")
        }
    }
}

@Test(arguments: [
    ("centerOffsetX", "edgeOffsetLeft"), ("centerOffsetX", "edgeOffsetRight"),
    ("centerOffsetY", "edgeOffsetTop"), ("centerOffsetY", "edgeOffsetBottom"),
])
func anAxisIsCenteredOrHeldToAnEdge(center: String, edge: String) {
    for (element, rest) in [("Region", "width='9' height='9'"), ("VStack", "width='9'")] {
        #expect(throws: UIScriptError.conflictingAttributes(element: element, first: center, second: edge, line: 3)) {
            try script("<\(element) name='a' x='0' y='0' \(rest) \(center)='0' \(edge)='0'/>")
        }
    }
}

@Test func aBoxAroundAStackIsNotCenteredItself() {
    #expect(throws: UIScriptError.conflictingAttributes(element: "Box", first: "around", second: "centerOffsetX", line: 3)) {
        try script("<Box name='b' around='s' centerOffsetX='0'/><VStack name='s' x='0' y='0' width='9'/>")
    }
}

@Test func whatsCenteredDownDoesNotDecideTheFittingHeight() throws {
    let view = try view("""
        <Region name='top' x='0' y='0' width='10' height='40'/>
        <Region name='middle' x='0' y='0' width='10' height='20' centerOffsetY='0'/>
        <VStack name='stack' x='0' y='0' width='10' centerOffsetY='0'><Button name='in' height='20'/></VStack>
        """)
    #expect(view.fittingHeight(margin: 5) == 45)
}

@Test func aPlaceFromTheHostReplacesCentering() throws {
    let view = try view("<Region name='r' x='0' y='0' width='10' height='10' centerOffsetX='0' centerOffsetY='0'/>")
    view.setBounds(rectangle(3, 4, 5, 6), named: "r")
    #expect(view.bounds(named: "r", at: .zero) == rectangle(3, 4, 5, 6))
}

// MARK: A button's words

@Test func aButtonsWordsAreCenteredUnlessItSaysOtherwise() throws {
    let place = "x='0' y='0' width='100' height='20'"
    let script = try script("""
        <Button name='plain' \(place)/>
        <Button name='left' \(place) alignment='left'/>
        <Button name='right' \(place) alignment='right'/>
        <Text name='text' \(place)/>
        """)
    #expect(script.controls.map(\.alignment) == [.center, .left, .right, .left])
    #expect(script.ignoredAttributes.isEmpty)
}

@Test func aButtonsWordsStartWhereTheirAlignmentSays() {
    let button = rectangle(10, 0, 100, 20)
    #expect(UIView.labelStart(ofWidth: 40, in: button, inset: 4, alignment: .left) == 14)
    #expect(UIView.labelStart(ofWidth: 40, in: button, inset: 4, alignment: .center) == 40)
    #expect(UIView.labelStart(ofWidth: 40, in: button, inset: 4, alignment: .right) == 66)
}

@Test func aButtonThatsOnlyWordsKeepsNoGap() throws {
    let place = "x='0' y='0' width='100' height='20'"
    let script = try script("""
        <Style name='words' backgroundColor='#00000000' borderColor='#00000000'/>
        <Style name='outlined' backgroundColor='#00000000'/>
        <Button name='words' \(place) alignment='left' style='words'/>
        <Button name='outlined' \(place) alignment='left' style='outlined'/>
        <Button name='plain' \(place) alignment='right'/>
        <Button name='centered' \(place) style='words'/>
        """)
    let insets = script.controls.map { control in
        UIView.labelInset(for: control, style: control.style.flatMap { script.styles[$0] }?.resolved(in: .standard))
    }
    #expect(insets == [0, 10, 10, 4])
}

@Test func aUISButtonsWordsAreCentered() throws {
    let source = """
        <Begin>
          <AddButton "go" id=1 position=(0,0) size=(50,20)>
          <AddText "words" id=2 position=(0,0) size=(50,20)>
        <End>
        """
    let script = try UIScript(uisData: Data(source.utf8))
    #expect(script.control(named: "go")?.alignment == .center)
    #expect(script.control(named: "words")?.alignment == .left)
}
