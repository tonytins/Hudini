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
