// A drawer on its way in and out: how far along it is, what it keeps from the game, its handle, and one drawer
// taking another's place. These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private let area = Rectangle(x: 0, y: 40, width: 800, height: 500)
private let onHandle = Vector2(x: 310, y: 70)
private let onDrawer = Vector2(x: 150, y: 300)

private func drawer(edge: String = "left") throws -> WindowFrame {
    WindowFrame(view: UIView(script: try UIScript(data: Data("""
        <UIScript><Drawer width='300' height='500' edge='\(edge)'/>
        <Button name='b' x='10' y='10' width='50' height='20'/></UIScript>
        """.utf8))))
}

// Moves a layer on by frames of a tenth of a second's slide, as many as it's given.
private func advance(_ layer: inout DrawerLayer, frames: Int) {
    for _ in 0..<frames {
        layer.advance(by: 0.02, over: 0.2)
    }
}

// MARK: The slide

@Test func aSlideStartsAndEndsSlowlyAndArrives() {
    var slide = DrawerSlide()
    var steps: [Float] = [slide.progress]
    for _ in 0..<12 {
        slide.advance(isEntering: true, by: 0.02, over: 0.2)
        steps.append(slide.progress)
    }
    #expect(steps.first == 0 && steps.last == 1)
    #expect(steps == steps.sorted())
    #expect(steps[1] - steps[0] < steps[5] - steps[4])
    for _ in 0..<12 {
        slide.advance(isEntering: false, by: 0.02, over: 0.2)
    }
    #expect(slide.progress == 0)
}

@Test func aSlideTurnsAroundWhereItIs() {
    var slide = DrawerSlide()
    slide.advance(isEntering: true, by: 0.04, over: 0.2)
    slide.advance(isEntering: true, by: 0.04, over: 0.2)
    let before = slide.progress
    slide.advance(isEntering: false, by: 0.001, over: 0.2)
    #expect(slide.progress < before && slide.progress > before - 0.05)
}

@Test(arguments: [0, -1, Float.nan, Float.infinity])
func aSlideWithNoTimeToTakeIsThereAtOnce(duration: Float) {
    var slide = DrawerSlide()
    slide.advance(isEntering: true, by: 0, over: duration)
    #expect(slide.progress == 1)
    slide.advance(isEntering: false, by: 0, over: duration)
    #expect(slide.progress == 0)
}

@Test func aFrameThatWasHeldUpDoesNotSkipTheSlide() {
    var slide = DrawerSlide()
    slide.advance(isEntering: true, by: 5, over: 0.2)
    #expect(slide.progress > 0 && slide.progress < 0.5)
    slide.advance(isEntering: true, by: -5, over: 0.2)
    #expect(slide.progress > 0)
}

// MARK: Coming and going

@Test(arguments: ["left", "right"])
func aDrawerStartsOutOfSightWithItsHandle(edge: String) throws {
    var layer = DrawerLayer()
    let drawer = try drawer(edge: edge)
    layer.open(drawer, handler: nil)
    let start = layer.bounds(of: drawer, in: area)
    let handle = try #require(drawer.handleBounds(in: start))
    for bounds in [start, handle] {
        #expect(bounds.x + bounds.width <= area.x || bounds.x >= area.x + area.width)
    }
    advance(&layer, frames: 10)
    #expect(layer.hasArrived && layer.progress == 1)
    let rest = layer.bounds(of: drawer, in: area)
    #expect(rest == Rectangle(x: edge == "left" ? 0 : 500, y: 40, width: 300, height: 500))
    #expect(drawer.handleBounds(in: rest) == Rectangle(x: edge == "left" ? 300 : 480, y: 54, width: 20, height: 40))
}

@Test func aDrawerKeepsItsPlaceFromTheGameUntilItHasGone() throws {
    var layer = DrawerLayer()
    layer.open(try drawer(), handler: nil)
    advance(&layer, frames: 1)
    #expect(layer.covers(onDrawer, in: area) && layer.covers(onHandle, in: area))
    #expect(!layer.covers(Vector2(x: 310, y: 300), in: area))
    advance(&layer, frames: 10)
    layer.close()
    advance(&layer, frames: 9)
    #expect(layer.frame == nil && layer.progress > 0)
    #expect(layer.covers(onDrawer, in: area) && layer.covers(onHandle, in: area))
    advance(&layer, frames: 2)
    #expect(layer.shown == nil && layer.progress == 0 && layer.coveredBounds(in: area) == nil)
    #expect(!layer.covers(onDrawer, in: area) && !layer.covers(onHandle, in: area))
}

@Test func aDrawerOnItsWayOutTurnsAround() throws {
    var layer = DrawerLayer()
    let drawer = try drawer()
    layer.open(drawer, handler: nil)
    advance(&layer, frames: 10)
    layer.close()
    advance(&layer, frames: 4)
    let halfway = layer.progress
    layer.open(drawer, handler: nil)
    #expect(layer.leaving == nil && layer.progress == halfway && drawer.isDrawer)
    advance(&layer, frames: 5)
    #expect(layer.hasArrived)
}

@Test func anotherDrawerWaitsForTheFirstToGo() throws {
    var layer = DrawerLayer()
    let (first, second, third) = (try drawer(), try drawer(edge: "right"), try drawer())
    layer.open(first, handler: nil)
    advance(&layer, frames: 10)
    layer.open(second, handler: nil)
    #expect(layer.frame === second && layer.shown === first && layer.progress == 0 && !layer.hasArrived)
    // One that never got to come in is dropped for the next.
    layer.open(third, handler: nil)
    #expect(!second.isDrawer && layer.shown === first)
    advance(&layer, frames: 11)
    #expect(layer.shown === third && layer.progress > 0 && !first.isDrawer)
    // Back to the first while it's leaving, and the one waiting is dropped.
    layer.open(first, handler: nil)
    layer.open(third, handler: nil)
    #expect(layer.shown === third && layer.leaving == nil && !first.isDrawer)
    // With motion off, both ways are over at once.
    layer.open(second, handler: nil)
    layer.advance(by: 0, over: 0)
    #expect(layer.shown === second && layer.hasArrived)
}

// MARK: Closing

@Test func aDrawersHandleAsksToClose() throws {
    let drawer = try drawer()
    drawer.isDrawer = true
    let bounds = Rectangle(x: 0, y: 40, width: 300, height: 500)
    #expect(drawer.press(at: onHandle, in: bounds) == [.closeRequested])
    #expect(drawer.press(at: onDrawer, in: bounds).isEmpty)
    #expect(drawer.snapshot(in: bounds).controls.map(\.name) == ["closeButton", "b"])
    drawer.showsCloseButton = false
    #expect(drawer.press(at: onHandle, in: bounds).isEmpty)
    #expect(drawer.snapshot(in: bounds).controls.map(\.name) == ["b"])
}

@Test func aDrawerOnItsWayInOnlyCloses() throws {
    var layer = DrawerLayer()
    layer.open(try drawer(), handler: nil)
    advance(&layer, frames: 3)
    let (events, tookInput) = layer.update(in: area, keys: .normal, hasPointer: true, isEscapePressed: true)
    #expect(events == [.closeRequested] && tookInput)
}

@Test func aDrawerClosedBeforeItWasSeenGoesAtOnce() throws {
    let (manager, drawer) = (WindowManager(), try drawer())
    manager.testScreen = Rectangle(x: 0, y: 0, width: 800, height: 600)
    manager.openDrawer(drawer)
    #expect(manager.drawer === drawer && manager.drawerProgress == 0)
    #expect(manager.closeDrawer() && !manager.closeDrawer())
    #expect(manager.drawer == nil && manager.drawerBounds == nil && !drawer.isDrawer)
    manager.open(drawer)
    #expect(manager.isOpen(drawer))
}

@Test func aDrawerOnItsWayOutCanGoAtOnceToBeSomethingElse() throws {
    var layer = DrawerLayer()
    let drawer = try drawer()
    layer.open(drawer, handler: nil)
    advance(&layer, frames: 10)
    layer.close()
    advance(&layer, frames: 2)
    #expect(layer.leaving === drawer && drawer.isDrawer)
    layer.finishLeaving()
    #expect(layer.shown == nil && layer.progress == 0 && !drawer.isDrawer)
}

// MARK: The tabs' bar

@Test func aDrawersTabsShareItsWidthEvenlyWhenTheyFit() {
    #expect(WindowFrame.sharedWidths(of: [60, 80, 40], in: 300) == [100, 100, 100])
    #expect(WindowFrame.sharedWidths(of: [150, 50, 100], in: 270) == [135, 45, 90])
    #expect(WindowFrame.sharedWidths(of: [60, 80], in: -5) == [0, 0])
    #expect(WindowFrame.sharedWidths(of: [0, 0], in: 100) == [50, 50])
}

@Test func aDrawersTabsFillItsBarAndAWindowsKeepToTheRight() throws {
    let items = "<ToolbarItem name='x' title='Here'/><ToolbarItem name='y' title='Looking'/>"
    let script = try UIScript(data: Data("<UIScript><Drawer width='300' height='500' edge='left'/>\(items)</UIScript>".utf8))
    let frame = WindowFrame(view: UIView(script: script))
    let bounds = Rectangle(x: 20, y: 0, width: 300, height: 500)
    #expect(frame.toolBounds(bounds, 0).x > 100)
    frame.isDrawer = true
    let (first, last) = (frame.toolBounds(bounds, 0), frame.toolBounds(bounds, 1))
    #expect(first.x == 24 && last.x + last.width == 316)
    #expect(first.width == last.width && last.x == first.x + first.width + 4)
}
