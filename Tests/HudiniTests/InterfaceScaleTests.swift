// Drawing the interface larger. These run without a window, so the screen and the pointer are at zero;
// what's drawn, and where clicks land, are checked in a real one.

@testable import Hudini
import Raylib
import Testing

@Test(arguments: [(1.25, 1.25), (0, 1), (-2, 1), (0.99, 1), (3, 3), (40, 3), (.infinity, 3), (-.infinity, 1), (.nan, 1)] as [(Float, Float)])
func aScaleStaysInRange(asked: Float, used: Float) {
    #expect(InterfaceScale(asked).factor == used)
}

@Test func anUnscaledRectangleIsLeftAlone() {
    let bounds = Rectangle(x: 10.5, y: 3.25, width: 7.75, height: 0)
    #expect(InterfaceScale.normal.pixels(under: bounds) == bounds)
}

@Test func aRectanglesEdgesLandOnWholePixels() {
    // At 125%, 3 to 6 covers 3.75 to 7.5, and 6 to 9 covers 7.5 to 11.25.
    let scale = InterfaceScale(1.25)
    let first = scale.pixels(under: Rectangle(x: 3, y: 3, width: 3, height: 3))
    let next = scale.pixels(under: Rectangle(x: 6, y: 6, width: 3, height: 3))
    #expect(first == Rectangle(x: 4, y: 4, width: 4, height: 4))
    // Neighbours neither overlap nor leave a gap.
    #expect(next.x == first.x + first.width && next.y == first.y + first.height)
    // One with no size, such as one scrolled away, still has none.
    let empty = scale.pixels(under: Rectangle(x: 3, y: 3, width: 0, height: 0))
    #expect(empty.width == 0 && empty.height == 0)
}

@Test func aScaleHoldsUntilItReturns() {
    #expect(InterfaceScale.current == .normal)
    let answer = InterfaceScale(1.5).apply {
        #expect(InterfaceScale.current.factor == 1.5)
        // The inner one replaces the outer one, and gives it back.
        InterfaceScale(2).apply {
            #expect(InterfaceScale.current.factor == 2)
        }
        #expect(InterfaceScale.current.factor == 1.5)
        return "done"
    }
    #expect(answer == "done")
    #expect(InterfaceScale.current == .normal)
}

@Test func aScaleEndsWhenItsBodyThrows() {
    struct Oops: Error {}
    #expect(throws: Oops.self) {
        try InterfaceScale(2).apply { throw Oops() }
    }
    #expect(InterfaceScale.current == .normal)
}

// MARK: Sharp edges

@Test func linesOfOneThicknessComeOutTheSameWhereverTheyFall() {
    for factor in [1.25, 1.5, 1.75, 2.25, 3] as [Float] {
        let scale = InterfaceScale(factor)
        let heights = Set((0..<40).map { y in
            let strip = scale.strip(Rectangle(x: 0, y: Float(y), width: 50, height: 1), keepsFarSide: false)
            return (strip.height * factor).rounded()
        })
        #expect(heights == [(factor).rounded()])
    }
}

@Test func aStripKeepsTheSideItIsAgainst() {
    // A bar from 0 to 42 is 53 pixels tall at 125%, so its bottom line is the 53rd.
    let scale = InterfaceScale(1.25)
    let line = scale.pixels(under: scale.strip(Rectangle(x: 0, y: 41, width: 80, height: 1), keepsFarSide: true))
    #expect(line.y == 52 && line.height == 1)
    let side = scale.pixels(under: scale.strip(Rectangle(x: 41, y: 0, width: 1, height: 80), keepsFarSide: true))
    #expect(side.x == 52 && side.width == 1)
}

@Test func nothingMovesAtItsOwnSize() {
    let bounds = Rectangle(x: 10.5, y: 3.25, width: 7.75, height: 0.5)
    let scale = InterfaceScale.normal
    #expect(scale.onPixels(bounds) == bounds)
    #expect(scale.strip(bounds, keepsFarSide: true) == bounds)
    #expect(scale.lineWidth(0.5) == 0.5)
    #expect(scale.source(Rectangle(x: 0, y: 0, width: 8, height: 8), drawnIn: bounds) == Rectangle(x: 0, y: 0, width: 8, height: 8))
}

@Test func anEnlargedPictureLeavesOutItsNeighbor() {
    // The second of four 20-pixel slices, at twice its size: the first pixel drawn is the middle of a
    // half pixel in, so smoothing has nothing of the slices beside it to mix in.
    let slice = Rectangle(x: 20, y: 0, width: 20, height: 10)
    let source = InterfaceScale(2).source(slice, drawnIn: Rectangle(x: 0, y: 0, width: 20, height: 10))
    #expect(source == Rectangle(x: 20.25, y: 0.25, width: 19.5, height: 9.5))
    // One drawn no larger than it is stays whole.
    #expect(InterfaceScale(2).source(slice, drawnIn: Rectangle(x: 0, y: 0, width: 10, height: 5)) == slice)
}
