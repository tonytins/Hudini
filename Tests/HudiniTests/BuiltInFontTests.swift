// The font Hudini carries. Drawing with it needs a window, which the demo has.

import Foundation
@testable import Hudini
import Testing

@Test(arguments: [(BuiltInFont.text, 57_316), (.title, 57_672)])
func theBuiltInFontsAreWholeTrueTypeFiles(font: BuiltInFont, byteCount: Int) {
    let data = font.data

    #expect(data.count == byteCount)
    // How every TrueType file starts.
    #expect(data.prefix(4) == Data([0, 1, 0, 0]))
}

@Test func theBuiltInFontNeedsAWindow() {
    #expect(BuiltInFont.text.load() == nil)
    #expect(BuiltInFont.title.load(size: 0) == nil)
}
