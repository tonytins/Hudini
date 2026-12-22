// Pasting, copying, and cutting in text fields and areas. The shortcuts are applied to a clipboard
// passed in, so these need no window and leave the system's clipboard alone.

@testable import Hudini
import Raylib
import Testing

// MARK: Pasting

@Test func pastingAddsWhatAFieldTakesAtTheEndOfItsText() {
    let field = TextField(text: "ID ", maximumLength: 10, accepting: { $0 != "-" })
    var clipboard: String? = "12-\n\t3\u{e9}4\r\n5678901"

    field.apply(.paste, clipboard: &clipboard)
    #expect(field.text == "ID 1234567")
    // Pasting leaves the clipboard as it was.
    #expect(clipboard == "12-\n\t3\u{e9}4\r\n5678901")
}

@Test func pastingWithNothingOnTheClipboardChangesNothing() {
    let field = TextField(text: "kept", maximumLength: 10)
    let area = TextArea(text: "kept", maximumLength: 10)
    var clipboard: String?

    field.apply(.paste, clipboard: &clipboard)
    area.apply(.paste, clipboard: &clipboard)
    #expect(field.text == "kept")
    #expect(area.text == "kept")
}

@Test func pastingInATextAreaKeepsLineBreaksAndShowsTheCaret() {
    let area = TextArea(text: "one", maximumLength: 17, fontSize: 20)
    let threeLines = Rectangle(x: 0, y: 0, width: 200, height: 80)
    area.prepareLines(for: threeLines)
    var clipboard: String? = "\r\ntwo\rthree\nfour and more"

    area.apply(.paste, clipboard: &clipboard)
    #expect(area.text == "one\ntwo\nthree\nfou")
    area.prepareLines(for: threeLines)
    #expect(area.firstVisibleLine == 1)
}

@Test func aLongPasteStopsAtTheMaximumLength() {
    let area = TextArea(maximumLength: 65_536)
    var clipboard: String? = String(repeating: "word ", count: 200_000)

    area.apply(.paste, clipboard: &clipboard)
    #expect(area.text.count == 65_536)
}

@Test func aLongUnbrokenPasteWrapsWithoutMeasuringItOverAndOver() {
    let word = String(repeating: "0123456789", count: 6_554)
    var measured = 0
    let lines = TextWrapper.lines(for: word, maximumWidth: 50) { text in
        measured += text.count
        return text.count
    }

    #expect(lines.joined() == word)
    #expect(lines.dropLast().allSatisfy { $0.count == 50 })
    // Measuring from the far end of the word took billions of characters for the first line.
    #expect(measured < word.count * 20)
}

// MARK: Copying and cutting

@Test func copyingTakesTheWholeTextAndCuttingEmptiesIt() {
    let field = TextField(text: "Hudini", maximumLength: 10)
    let area = TextArea(text: "two\nlines", maximumLength: 10)
    var clipboard: String?

    field.apply(.copy, clipboard: &clipboard)
    #expect(clipboard == "Hudini")
    #expect(field.text == "Hudini")
    area.apply(.copy, clipboard: &clipboard)
    #expect(clipboard == "two\nlines")
    #expect(area.text == "two\nlines")

    field.apply(.cut, clipboard: &clipboard)
    #expect(clipboard == "Hudini")
    #expect(field.text.isEmpty)
    area.apply(.cut, clipboard: &clipboard)
    #expect(clipboard == "two\nlines")
    #expect(area.text.isEmpty)
}

@Test func anEmptyControlLeavesTheClipboardAlone() {
    let field = TextField(maximumLength: 10)
    let area = TextArea(maximumLength: 10)
    var clipboard: String?

    for shortcut in [ClipboardShortcut.copy, .cut] {
        field.apply(shortcut, clipboard: &clipboard)
        area.apply(shortcut, clipboard: &clipboard)
    }
    #expect(clipboard == nil)
}

@Test func aSecureFieldPastesButNeverCopiesOrCuts() {
    let field = TextField(maximumLength: 10, isSecure: true)
    var clipboard: String? = "secret"
    field.apply(.paste, clipboard: &clipboard)
    #expect(field.text == "secret")

    clipboard = nil
    field.apply(.copy, clipboard: &clipboard)
    field.apply(.cut, clipboard: &clipboard)
    #expect(clipboard == nil)
    #expect(field.text == "secret")
}
