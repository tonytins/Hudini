// Scrolling pages: what a document may say about one, how long a page is, and where what's on it goes
// as it scrolls. These run without a window, where words measure as empty, so text is as tall as its
// line breaks make it: 14 pixels a line, with 4 between. The classic scroll bar is 15 wide.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String, root: String = "<Window width='400' height='300'/>") throws -> UIScript {
    try UIScript(data: Data("<UIScript version='1'>\n\(root)\n\(body)\n</UIScript>".utf8))
}

private func view(_ body: String) throws -> UIView {
    UIView(script: try script(body))
}

private func scroll(_ contents: String, _ frame: String = "x='10' y='20' width='200' height='100'") -> String {
    "<Scroll name='page' \(frame)>\(contents)</Scroll>"
}

private func button(_ name: String, y: Int, height: Int = 20) -> String {
    "<Button name='\(name)' x='5' y='\(y)' width='40' height='\(height)'/>"
}

private func rectangle(_ x: Float, _ y: Float, _ width: Float, _ height: Float) -> Rectangle {
    Rectangle(x: x, y: y, width: width, height: height)
}

private func bounds(_ view: UIView, _ name: String) -> Rectangle? {
    view.bounds(named: name, at: .zero)
}

// MARK: Reading

@Test func aDocumentListsItsScrollingPages() throws {
    let script = try script(scroll("""
        <VStack name='rows' x='0' y='0' width='100'><Button name='inStack' height='20'/></VStack>
        <Form name='form'>\(button("inForm", y: 0))</Form>
        <Grid name='grid' x='0' y='0' width='100' height='20' cellWidth='20' cellHeight='20'><Button name='inGrid'/></Grid>
        <Box name='behind' around='rows'/>
        <Visual name='picture' x='0' y='0' width='10' height='10'/>
        """))
    let page = try #require(script.scroll(named: "page"))
    #expect(page.contents == ["rows", "form", "grid", "behind", "picture"])
    #expect(Set(script.scrollsAround.keys) == ["rows", "inStack", "form", "inForm", "grid", "inGrid", "behind", "picture"])
    #expect(script.containers["page"] != nil && script.ignoredAttributes.isEmpty)
}

@Test func aFormFindsItsButtonsOnAPage() throws {
    let script = try script("<Form name='f' submit='go' default='go'>\(scroll(button("go", y: 0)))</Form>")
    #expect(script.forms.first?.controlNames(in: script) == ["page", "go"])
}

@Test func aPageGoesInATabOrPanel() throws {
    _ = try script("<ToolbarItem name='item' title='A' tab='a'/><Tab name='a'>\(scroll(""))</Tab>")
    _ = try script(scroll(""), root: "<Panel width='400' height='300' edge='bottom'/>")
}

@Test(arguments: [
    "<Scroll name='inner' x='0' y='0' width='10' height='10'/>",
    "<Form name='f'><Scroll name='inner' x='0' y='0' width='10' height='10'/></Form>",
])
func aPageOnAPageIsRefused(contents: String) {
    #expect(throws: UIScriptError.nestedScroll(line: 3)) { try script(scroll(contents)) }
}

@Test func whatAPageCantHoldOrBeInIsRefused() {
    #expect(throws: UIScriptError.invalidChild("Form", parent: "Scroll", line: 3)) {
        try script("<Form name='outer'>\(scroll("<Form name='inner'/>"))</Form>")
    }
    #expect(throws: UIScriptError.invalidChild("Menu", parent: "Scroll", line: 3)) {
        try script(scroll("<Menu name='m' title='M'/>"))
    }
    #expect(throws: UIScriptError.invalidChild("Scroll", parent: "Grid", line: 3)) {
        try script("<Grid name='g' x='0' y='0' width='100' height='20' cellWidth='20' cellHeight='20'><Scroll name='s'/></Grid>")
    }
    #expect(throws: UIScriptError.invalidChild("Scroll", parent: "VStack", line: 3)) {
        try script("<VStack name='v' x='0' y='0' width='100'><Scroll name='s' width='10' height='10'/></VStack>")
    }
}

@Test func aPageNeedsRoom() throws {
    for frame in ["x='0' y='0' width='10'", "x='0' y='0' height='10'", "x='0' y='0' width='10' edgeOffsetBottom='4'"] {
        #expect(throws: UIScriptError.missingSize(owner: "page")) { try script(scroll("", frame)) }
    }
    _ = try script(scroll("", "x='0' y='0' edgeOffsetLeft='0' edgeOffsetRight='0' edgeOffsetTop='0' edgeOffsetBottom='40'"))
}

@Test func nothingOnAPageHangsFromItsBottom() {
    for contents in [
        "<Button name='b' x='0' y='0' width='10' height='10' edgeOffsetBottom='0'/>",
        "<Form name='f'><Button name='b' x='0' y='0' width='10' height='10' edgeOffsetBottom='0'/></Form>",
        "<VStack name='b' x='0' y='0' width='10' edgeOffsetBottom='0'/>",
    ] {
        #expect(throws: UIScriptError.bottomOffsetInScroll(owner: "b", line: 3)) { try script(scroll(contents)) }
    }
}

@Test func aBoxAndItsStackShareAPage() {
    let stack = "<VStack name='rows' x='0' y='0' width='100'/>", box = "<Box name='behind' around='rows'/>"
    for body in [scroll(stack) + box, scroll(box) + stack] {
        #expect(throws: UIScriptError.boxAcrossScroll(box: "behind", stack: "rows")) { try script(body) }
    }
}

@Test func aPageTakesNoTabOrPane() {
    #expect(throws: UIScriptError.tabAttributeOnControl(owner: "page", line: 3)) {
        try script(scroll("", "x='0' y='0' width='10' height='10' tab='a'"))
    }
    #expect(throws: UIScriptError.paneAttributeOnForm(form: "page", line: 3)) {
        try script(scroll("", "x='0' y='0' width='10' height='10' pane='a'"))
    }
}

// MARK: Layout

@Test func positionsAreMeasuredFromThePage() throws {
    let view = try view(scroll(button("direct", y: 8) + "<Form name='f'>\(button("inForm", y: 40))</Form>"))
    #expect(bounds(view, "page") == rectangle(10, 20, 200, 100))
    #expect(bounds(view, "direct") == rectangle(15, 28, 40, 20))
    #expect(bounds(view, "inForm") == rectangle(15, 60, 40, 20))
    #expect(view.bounds(named: "direct", at: Vector2(x: 100, y: 100)) == rectangle(115, 128, 40, 20))
}

@Test func whatAStackOrGridPlacesScrollsWithIt() throws {
    let view = try view(scroll("""
        <VStack name='rows' x='5' y='0' width='100'><HStack name='row'><Button name='a' width='40' height='20'/></HStack></VStack>
        <Grid name='grid' x='5' y='30' width='100' height='20' cellWidth='20' cellHeight='20'><Button name='cell'/></Grid>
        <Box name='behind' around='rows' padding='2'/>
        """ + button("end", y: 300)))
    #expect(bounds(view, "a") == rectangle(15, 20, 40, 20) && bounds(view, "cell") == rectangle(15, 50, 20, 20))
    view.scroll("page", to: 10)
    #expect(bounds(view, "a") == rectangle(15, 10, 40, 20) && bounds(view, "cell") == rectangle(15, 40, 20, 20))
    #expect(bounds(view, "behind") == rectangle(13, 8, 104, 24))
}

@Test func aPageThatFitsDoesntScroll() throws {
    // It ends 8 below the last button, as the first is 8 from the top: 100 in all.
    let view = try view(scroll(button("a", y: 8) + button("b", y: 72)))
    #expect(!view.isTooLong("page"))
    view.scroll("page", to: 50)
    #expect(view.scrollOffset(of: "page") == 0)
}

@Test func aLongPageScrollsAsFarAsItsEnd() throws {
    let view = try view(scroll(button("a", y: 8) + button("b", y: 172)))
    #expect(view.isTooLong("page"))
    view.scroll("page", to: 30)
    #expect(bounds(view, "a")?.y == -2 && bounds(view, "page")?.y == 20)
    view.scroll("page", to: 1000)
    #expect(view.scrollOffset(of: "page") == 100)
    // 8 pixels are left under the last button.
    #expect(bounds(view, "b") == rectangle(15, 92, 40, 20))
    view.scroll("page", to: -5)
    #expect(view.scrollOffset(of: "page") == 0)
    view.scroll("page", to: .nan)
    view.scroll("a", to: 10)
    #expect(view.scrollOffset(of: "page") == 0)
}

@Test func aLongPageMakesRoomForItsBar() throws {
    let wide = "edgeOffsetLeft='10' edgeOffsetRight='10'"
    func page(_ height: Int) throws -> UIView {
        try view(scroll("<VStack name='rows' x='0' y='0' \(wide)><Button name='a' height='\(height)'/></VStack>"
            + "<Button name='right' x='0' y='0' width='30' height='10' edgeOffsetRight='0'/>"))
    }
    let short = try page(100), long = try page(101)
    #expect(!short.isTooLong("page"))
    #expect(bounds(short, "a")?.width == 180)
    #expect(bounds(short, "right")?.x == 180)
    #expect(bounds(long, "a")?.width == 165 && bounds(long, "right")?.x == 165)
}

@Test func aPageGrowsWithItsWordsAndKeepsItsPlace() throws {
    let view = try view(scroll("<VStack name='rows' x='0' y='0' width='100' spacing='0'><Text name='words'/>"
        + "<Button name='after' height='20'/></VStack>"))
    #expect(!view.isTooLong("page"))
    view.setText(Array(repeating: "line", count: 10).joined(separator: "\n"), named: "words")
    // Ten lines are 176 tall, so 196 with the button.
    view.scroll("page", to: 90)
    #expect(view.scrollOffset(of: "page") == 90)
    view.setText("line", named: "words")
    #expect(view.scrollOffset(of: "page") == 0 && !view.isTooLong("page"))
    view.setText(Array(repeating: "line", count: 10).joined(separator: "\n"), named: "words")
    #expect(view.scrollOffset(of: "page") == 90)
    view.scrollToTop(named: "page")
    #expect(view.scrollOffset(of: "page") == 0)
}

@Test func whatsHiddenDoesntLengthenAPage() throws {
    let view = try view(scroll(button("a", y: 10) + button("b", y: 170)))
    view.setHidden(true, named: "b")
    #expect(!view.isTooLong("page"))
    // The room at the end is still 10, not the 170 above what's left.
    view.setHidden(false, named: "b")
    view.setHidden(true, named: "a")
    view.scroll("page", to: 1000)
    #expect(view.scrollOffset(of: "page") == 100)
}

@Test func eachTabsPageKeepsItsPlace() throws {
    let view = try view("""
        <ToolbarItem name='first' title='A' tab='a'/><ToolbarItem name='second' title='B' tab='b'/>
        <Tab name='a'>\(scroll(button("x", y: 200)))</Tab>
        <Tab name='b'><Scroll name='other' x='0' y='0' width='100' height='50'>\(button("y", y: 100))</Scroll></Tab>
        """)
    view.scroll("page", to: 60)
    view.setSelected(true, named: "second")
    #expect(!view.isShown("x") && view.isTooLong("other"))
    view.setWindowSize(Vector2(x: 500, y: 300))
    #expect(view.scrollOffset(of: "page") == 60)
    view.setSelected(true, named: "first")
    #expect(view.isShown("x") && view.scrollOffset(of: "page") == 60)
}

@Test func aStretchedPageFollowsTheWindow() throws {
    let view = try view(scroll(button("a", y: 0) + button("b", y: 380), "x='0' y='0' edgeOffsetLeft='0' edgeOffsetRight='0' edgeOffsetTop='0' edgeOffsetBottom='40'"))
    #expect(bounds(view, "page") == rectangle(0, 0, 400, 260) && view.isTooLong("page"))
    view.scroll("page", to: 140)
    view.setWindowSize(Vector2(x: 400, y: 400))
    #expect(view.scrollOffset(of: "page") == 40)
    view.setWindowSize(Vector2(x: 400, y: 440))
    #expect(!view.isTooLong("page"))
}

@Test func whatTheGamePlacesStaysOnThePage() throws {
    let view = try view(scroll("<VStack name='rows' x='0' y='0' width='100'><Button name='a' height='20'/></VStack>" + button("b", y: 300)))
    view.setBounds(rectangle(50, 60, 10, 10), named: "a")
    view.scroll("page", to: 25)
    #expect(bounds(view, "a") == rectangle(60, 55, 10, 10))
    view.setBounds(rectangle(0, 0, 100, 400), named: "page")
    #expect(!view.isTooLong("page") && bounds(view, "a") == rectangle(50, 60, 10, 10))
}

@Test func scrollIntoViewMovesNoFurtherThanItHasTo() throws {
    let view = try view(scroll(button("top", y: 0) + button("middle", y: 150) + button("tall", y: 200, height: 150) + button("end", y: 400)))
    func offset(showing name: String) -> Float {
        view.scrollIntoView(name)
        return view.scrollOffset(of: "page")
    }
    #expect(offset(showing: "top") == 0)
    // 150 + 20 + 8 is at the room's bottom, 100 down.
    #expect(offset(showing: "middle") == 78)
    #expect(offset(showing: "middle") == 78)
    // Taller than the room, so its top is what shows.
    #expect(offset(showing: "tall") == 192)
    #expect(offset(showing: "end") == 320)
    #expect(offset(showing: "middle") == 142)
    #expect(offset(showing: "page") == 142 && offset(showing: "nothing") == 142)
}

@Test func aPageCountsAsItsRoomInTheWindowsHeight() throws {
    let view = try view(scroll(button("a", y: 0) + button("b", y: 500)))
    #expect(view.fittingHeight(margin: 5) == 125)
}

@Test func anEmptyOrTinyPageIsHarmless() throws {
    let empty = try view(scroll(""))
    #expect(!empty.isTooLong("page"))
    let tiny = try view(scroll(button("a", y: 0), "x='0' y='0' width='0' height='0'"))
    tiny.scroll("page", to: 1000)
    #expect(tiny.scrollOffset(of: "page") == 20)
}

// MARK: Drawing

@Test func aPagesBarFillsTheWidthThePageGaveUp() throws {
    let view = try view(scroll("<Text name='wide' x='0' width='10' edgeOffsetLeft='0' edgeOffsetRight='0' y='0' height='20' text='A'/>" + button("low", y: 280)))
    let origin = Vector2(x: 100, y: 50)
    let bar = try #require(view.pageBar(of: "page", at: origin))
    let wide = try #require(view.bounds(named: "wide", at: origin))
    #expect(bar.geometry.bar == rectangle(295, 70, 15, 100))
    #expect(bar.geometry.bar.x == wide.x + wide.width)
    #expect(bar.position == ScrollBar.Position(first: 0, last: 200, shown: 100))
}

@Test func aPagesBarFollowsIt() throws {
    let view = try view(scroll(button("low", y: 280)))
    let top = try #require(view.pageBar(of: "page", at: .zero)).geometry
    view.scroll("page", to: 1000)
    let end = try #require(view.pageBar(of: "page", at: .zero))
    #expect(end.position.first == end.position.last)
    #expect(top.thumb.y == top.track.y)
    #expect(end.geometry.thumb.y + end.geometry.thumb.height == end.geometry.track.y + end.geometry.track.height)
}

@Test func aPageThatFitsHasNoBar() throws {
    #expect(try view(scroll(button("a", y: 0))).pageBar(of: "page", at: .zero) == nil)
}

@Test func clippingKeepsToWhatRoomsShare() {
    let page = rectangle(10, 20, 200, 100)
    #expect(Clip.shared(by: page, rectangle(20, 100, 50, 60)) == rectangle(20, 100, 50, 20))
    #expect(Clip.shared(by: page, rectangle(0, 0, 500, 500)) == page)
    let apart = Clip.shared(by: page, rectangle(20, 300, 50, 60))
    #expect(apart.width == 50 && apart.height == 0)
}
