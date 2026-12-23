// Text wider than its control: what a document may say about it, and what the control shows.
// These run without a window, so a character stands in for a pixel.

import Foundation
@testable import Hudini
import Testing

private func script(_ body: String) throws -> UIScript {
    try UIScript(data: Data("<UIScript version='1'><Window width='400' height='300'/>\(body)</UIScript>".utf8))
}

nonisolated private func control(_ element: String, _ overflow: String) -> String {
    "<\(element) name='a' x='0' y='0' width='90' height='20' overflow='\(overflow)'/>"
}

// MARK: Reading

@Test func textWrapsOrShortensAndAButtonShortens() throws {
    for element in ["Text", "FormattedText"] {
        #expect(try script(control(element, "wrap")).control(named: "a")?.overflow == .wrap)
        #expect(try script(control(element, "shorten")).control(named: "a")?.overflow == .shorten)
    }
    let button = try script(control("Button", "shorten"))
    #expect(button.control(named: "a")?.overflow == .shorten)
    #expect(button.ignoredAttributes.isEmpty)
}

@Test(arguments: [("Button", "wrap"), ("List", "wrap"), ("Checkbox", "shorten"), ("TextField", "shorten")])
func otherOverflowsRefuseTheDocument(element: String, overflow: String) {
    #expect(throws: UIScriptError.invalidOverflow(owner: "a", value: overflow)) {
        try script(control(element, overflow))
    }
}

@Test func anUnknownOverflowRefusesTheDocument() {
    #expect(throws: UIScriptError.self) { try script(control("Text", "scroll")) }
}

// MARK: Wrapping and shortening

@Test func wrappingKeepsLineBreaksAndEmptyLines() {
    let lines = TextWrapper.linesKeepingBreaks(for: "one two three\n\nfour", maximumWidth: 7) { $0.count }
    #expect(lines == ["one two", "three", "", "four"])
    #expect(TextWrapper.linesKeepingBreaks(for: "", maximumWidth: 7) { $0.count } == [""])
}

@Test(arguments: [
    ("Millbrook", 9, "Millbrook"), ("Millbrook", 8, "Millb..."), ("Millbrook", 4, "M..."),
    ("Millbrook", 3, "..."), ("Millbrook", 0, "..."), ("Millbrook", -8, "..."), ("", 0, ""),
])
func shorteningKeepsWhatFitsBeforeTheDots(text: String, room: Int, expected: String) {
    #expect(TextWrapper.shortened(text, maximumWidth: room) { $0.count } == expected)
}

@Test func shorteningALongNameMeasuresLittleMoreThanFits() {
    let name = String(repeating: "x", count: 100_000)
    var measured = 0
    let shown = TextWrapper.shortened(name, maximumWidth: 40) { text in
        measured += text.count
        return text.count
    }
    #expect(shown.count == 40)
    #expect(measured < name.count + 1_000)
}

// MARK: In a view

@Test func aViewMeasuresAgainOnlyWhenSomethingChanges() throws {
    let view = UIView(script: try script(control("Text", "wrap")))
    let text = try #require(view.script.control(named: "a"))
    var measured = 0
    func lines(_ label: String, in room: Int, fontSize: Int = 14) -> [String] {
        view.shownLines(of: text, label: label, in: room, fontSize: fontSize) { line in
            measured += 1
            return line.count
        }
    }
    func isMeasured(_ body: () -> Void) -> Bool {
        let before = measured
        body()
        return measured > before
    }

    #expect(lines("one two", in: 3) == ["one", "two"])
    #expect(!isMeasured { _ = lines("one two", in: 3) })
    #expect(lines("one two", in: 7) == ["one two"])
    #expect(lines("six ten", in: 3) == ["six", "ten"])
    #expect(isMeasured { _ = lines("six ten", in: 3, fontSize: 20) })
    view.theme = .depot
    #expect(isMeasured { _ = lines("six ten", in: 3, fontSize: 20) })
}

@Test func aViewStillReturnsTheWholeText() throws {
    let view = UIView(script: try script(control("Button", "shorten")))
    view.setText("A name too long for it", named: "a")
    let button = try #require(view.script.control(named: "a"))

    #expect(view.shownLines(of: button, label: "A name too long for it", in: 9, fontSize: 14) { $0.count } == ["A name..."])
    #expect(view.text(named: "a") == "A name too long for it")
}

@Test func aControlWithoutAnOverflowKeepsItsLines() throws {
    let view = UIView(script: try script("<Text name='a' x='0' y='0' width='9' height='20'/>"))
    let text = try #require(view.script.control(named: "a"))
    #expect(view.shownLines(of: text, label: "one two\nthree", in: 1, fontSize: 14) { $0.count } == ["one two", "three"])
}
