// Drawing the interface larger. These run without a window, so the screen and the pointer are at zero;
// what's drawn, and where clicks land, are checked in a real one.

import Foundation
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

@Test(arguments: [
    (1, 1024, 768, true), (1.25, 1024, 768, true), (1.5, 1024, 768, true), (2, 1024, 768, false),
    // Exactly enough, and a pixel short either way.
    (2, 1280, 840, true), (2, 1279, 840, false), (2, 1280, 839, false), (1.25, 800, 525, true),
    (1, 0, 0, false),
] as [(Float, Float, Float, Bool)])
func aScaleFitsWhereTheScreenHasRoom(factor: Float, width: Float, height: Float, fits: Bool) {
    #expect(InterfaceScale(factor).fits(Vector2(x: 640, y: 420), onScreen: Vector2(x: width, y: height)) == fits)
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

// MARK: Windows

// A window 100 by 110, in a work area as big as an 800 by 600 screen is at a scale.
private func workArea(at scale: InterfaceScale) -> Rectangle {
    Rectangle(x: 0, y: 0, width: 800 / scale.factor, height: 600 / scale.factor)
}

private func changeScale(of manager: WindowManager, to factor: Float) {
    let scale = InterfaceScale(factor)
    manager.workArea = workArea(at: scale)
    _ = scale.apply { manager.update() }
}

private func openWindow(at start: Vector2) throws -> (manager: WindowManager, frame: WindowFrame) {
    let script = try UIScript(data: Data("<UIScript version='1'><Window width='100' height='80'/></UIScript>".utf8))
    let frame = WindowFrame(view: UIView(script: script))
    let manager = WindowManager()
    manager.workArea = workArea(at: .normal)
    manager.open(frame, at: start)
    return (manager, frame)
}

@Test func windowsKeepTheirPlaceWhenTheScaleChanges() throws {
    // In the middle, against the bottom-right corner, and against the top-left one.
    for (start, there) in [
        (Vector2(x: 350, y: 245), Vector2(x: 150, y: 95)),
        (Vector2(x: 700, y: 490), Vector2(x: 300, y: 190)),
        (Vector2(x: 0, y: 0), Vector2(x: 0, y: 0)),
    ] {
        let (manager, frame) = try openWindow(at: start)
        changeScale(of: manager, to: 2)
        #expect(manager.bounds(of: frame) == Rectangle(x: there.x, y: there.y, width: 100, height: 110))
        // It stays put while the scale does.
        changeScale(of: manager, to: 2)
        #expect(manager.bounds(of: frame) == Rectangle(x: there.x, y: there.y, width: 100, height: 110))
    }
}

@Test func tryingEveryScaleBringsAWindowBackWhereItWas() throws {
    let start = Vector2(x: 617, y: 333)
    let (manager, frame) = try openWindow(at: start)
    for factor in [1.25, 1.5, 2, 3, 1.75, 1] as [Float] {
        changeScale(of: manager, to: factor)
        let bounds = try #require(manager.bounds(of: frame))
        let area = workArea(at: InterfaceScale(factor))
        #expect(bounds.x + bounds.width <= area.width && bounds.y + bounds.height <= area.height)
    }
    #expect(manager.bounds(of: frame) == Rectangle(x: start.x, y: start.y, width: 100, height: 110))
}

@Test func aWindowHangingPastAnEdgeStillDoes() throws {
    // 60 of it shows at the right, and 90 at the bottom.
    let (manager, frame) = try openWindow(at: Vector2(x: 740, y: 510))
    changeScale(of: manager, to: 2)
    #expect(manager.bounds(of: frame) == Rectangle(x: 340, y: 210, width: 100, height: 110))
}

@Test func aWindowWithNoRoomLeftStartsAtTheAreasCorner() {
    #expect(WindowPlacement.shifted(150, size: 300, from: (start: 30, length: 600), to: (start: 30, length: 280)) == 30)
    // One that had no room before stays as far in as it was.
    #expect(WindowPlacement.shifted(40, size: 300, from: (start: 30, length: 280), to: (start: 0, length: 600)) == 10)
}

@Test func aWindowClosedAtAnotherScaleOpensInItsPlace() throws {
    // Dragged to the bottom-right corner, since one that was never moved opens centered again.
    let (manager, frame) = try openWindow(at: .zero)
    let bounds = try #require(manager.bounds(of: frame))
    #expect(frame.beginDragging(at: Vector2(x: 50, y: 10), within: bounds))
    frame.drag(to: Vector2(x: 750, y: 500), isHeld: false, windowSize: Vector2(x: 100, y: 110))
    manager.close(frame)
    let scale = InterfaceScale(2)
    manager.workArea = workArea(at: scale)
    scale.apply { manager.open(frame) }
    #expect(manager.bounds(of: frame) == Rectangle(x: 300, y: 190, width: 100, height: 110))
}

// MARK: Snapshots

@Test func aSnapshotIsInTheScreensPixels() throws {
    let script = try UIScript(data: Data("""
        <UIScript version='1'><Window width='200' height='100'/>
        <Button name='go' x='10' y='20' width='50' height='22' text='Go'/>
        <Scroll name='page' x='100' y='0' width='100' height='40'>
        <Button name='half' x='0' y='30' width='50' height='20'/><Button name='away' x='0' y='60' width='50' height='20'/></Scroll>
        </UIScript>
        """.utf8))
    let view = UIView(script: script)
    let frame = WindowFrame(view: view)
    let manager = WindowManager()
    manager.workArea = Rectangle(x: 0, y: 0, width: 800, height: 600)
    let scale = InterfaceScale(1.5)

    let (window, alone) = scale.apply {
        manager.open(frame, at: Vector2(x: 20, y: 10))
        return (manager.snapshot()[0], view.snapshot(at: .zero))
    }
    #expect(window.bounds == Rectangle(x: 30, y: 15, width: 300, height: 195))
    let go = try #require(window.controls.first { $0.name == "go" })
    // Under a 30-unit title bar: (30, 60) for 50 by 22.
    #expect(go.bounds == Rectangle(x: 45, y: 90, width: 75, height: 33))
    let half = try #require(window.controls.first { $0.name == "half" })
    #expect(half.visibleBounds.height == 15 && half.bounds.height == 30)
    let away = try #require(window.controls.first { $0.name == "away" })
    #expect(away.visibleBounds.height == 0)
    // A view on its own, such as a panel, converts once as well.
    #expect(alone.first { $0.name == "go" }?.bounds == Rectangle(x: 15, y: 30, width: 75, height: 33))
}
