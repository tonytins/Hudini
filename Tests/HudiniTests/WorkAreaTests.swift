// Keeping windows in the room a host's panels leave. These run without a window, so with no
// work area the screen measures as empty. Every window here is 100 by 80 under a 30-pixel title
// bar, so 100 by 110.

import Foundation
@testable import Hudini
import Raylib
import Testing

// A desktop's 800 by 600 screen under a 30-pixel menu bar.
nonisolated private let belowMenuBar = Rectangle(x: 0, y: 30, width: 800, height: 570)

private func window() throws -> WindowFrame {
    let script = try UIScript(data: Data("<UIScript><Window width='100' height='80'/></UIScript>".utf8))
    return WindowFrame(view: UIView(script: script))
}

private func corner(_ bounds: Rectangle) -> Vector2 {
    Vector2(x: bounds.x, y: bounds.y)
}

// MARK: Placing

@Test func aWindowsTitleBarStaysInsideTheWorkArea() throws {
    let frame = try window()
    frame.workArea = belowMenuBar

    // Above the area, it moves down to its top.
    #expect(corner(frame.place(at: Vector2(x: 10, y: 0))) == Vector2(x: 10, y: 30))
    // Past the bottom, the title bar still shows at the bottom edge.
    #expect(corner(frame.place(at: Vector2(x: 10, y: 900))) == Vector2(x: 10, y: 600 - 30))
}

@Test func aWindowMayHangPastTheSidesWithSomeOfItsTitleBarShowing() throws {
    let frame = try window()
    frame.workArea = belowMenuBar

    #expect(frame.place(at: Vector2(x: -500, y: 100)).x == 40 - 100)
    #expect(frame.place(at: Vector2(x: 2000, y: 100)).x == 800 - 40)
}

@Test func anAreaTooSmallForTheRulesPinsTheWindowToItsCorner() throws {
    let frame = try window()
    frame.workArea = Rectangle(x: 10, y: 20, width: 20, height: 10)

    #expect(corner(frame.place(at: Vector2(x: 500, y: 500))) == Vector2(x: 10, y: 20))
}

@Test func draggingStopsTheTitleBarAtTheWorkArea() throws {
    let frame = try window()
    frame.workArea = belowMenuBar
    let bounds = frame.place(at: Vector2(x: 100, y: 100))
    let size = Vector2(x: bounds.width, y: bounds.height)

    // Grabbed 50 in and 15 down, and pulled up over the menu bar.
    #expect(frame.beginDragging(at: Vector2(x: 150, y: 115), within: bounds))
    frame.drag(to: Vector2(x: 250, y: 5), isHeld: false, windowSize: size)
    #expect(!frame.isDragging)
    #expect(corner(frame.place(at: .zero)) == Vector2(x: 200, y: 30))
}

@Test func aNewWorkAreaMovesAWindowThatsAlreadyPlaced() throws {
    let frame = try window()
    let bounds = frame.place(at: .zero)
    let size = Vector2(x: bounds.width, y: bounds.height)
    #expect(frame.beginDragging(at: Vector2(x: 50, y: 15), within: bounds))
    frame.drag(to: Vector2(x: 50, y: 15), isHeld: false, windowSize: size)

    frame.workArea = belowMenuBar
    #expect(frame.place(at: .zero).y == 30)
}

@Test func aResizeStopsAtTheWorkAreasEdges() throws {
    let script = try UIScript(data: Data("<UIScript><Window width='100' height='80' resizable='true'/></UIScript>".utf8))
    let view = UIView(script: script)
    let frame = WindowFrame(view: view)
    frame.workArea = belowMenuBar
    let bounds = frame.place(at: Vector2(x: 100, y: 100))

    #expect(frame.beginResizing(at: Vector2(x: 195, y: 205), in: bounds))
    frame.resize(to: Vector2(x: 2000, y: 2000), isHeld: false, in: bounds)
    #expect(view.windowSize == Vector2(x: 800 - 100, y: 600 - 100 - Float(WindowFrame.titleHeight)))
}

// MARK: The window manager

@Test func windowsOpenCenteredInTheManagersWorkArea() throws {
    let manager = WindowManager()
    manager.workArea = belowMenuBar
    let first = try window()
    let second = try window()

    manager.open(first)
    manager.open(second)
    // Centered in the area, a cascade step up, then each later window a step down and right.
    #expect(manager.bounds(of: first).map(corner) == Vector2(x: 350, y: 30 + 230 - 24))
    #expect(manager.bounds(of: second).map(corner) == Vector2(x: 374, y: 30 + 230))
    #expect(first.workArea == belowMenuBar)
}

@Test func aWindowOpenedAtAStartStillStaysInTheWorkArea() throws {
    let manager = WindowManager()
    manager.workArea = belowMenuBar
    let frame = try window()

    manager.open(frame, at: Vector2(x: 20, y: 0))
    #expect(manager.bounds(of: frame).map(corner) == Vector2(x: 20, y: 30))
}

@Test func settingTheWorkAreaReachesTheOpenWindows() throws {
    let manager = WindowManager()
    let frame = try window()
    manager.open(frame)
    #expect(manager.bounds(of: frame)?.y == 0)

    manager.workArea = belowMenuBar
    #expect(frame.workArea == belowMenuBar)
    #expect(manager.bounds(of: frame)?.y == 30)
    manager.workArea = nil
    #expect(frame.workArea == nil)
}

// MARK: Staying wholly inside

@Test func aWindowCanBeKeptWhollyInsideTheWorkArea() throws {
    let frame = try window()
    frame.workArea = belowMenuBar
    frame.staysInWorkArea = true

    #expect(corner(frame.place(at: Vector2(x: -500, y: 0))) == Vector2(x: 0, y: 30))
    #expect(corner(frame.place(at: Vector2(x: 2000, y: 900))) == Vector2(x: 800 - 100, y: 600 - 110))
}

@Test func aWindowTooLargeToStayInsideShowsItsTopLeft() throws {
    let frame = try window()
    frame.workArea = Rectangle(x: 10, y: 20, width: 50, height: 60)
    frame.staysInWorkArea = true

    #expect(corner(frame.place(at: Vector2(x: 500, y: 500))) == Vector2(x: 10, y: 20))
}

@Test func aManagerKeepsItsWindowsInside() throws {
    let manager = WindowManager()
    manager.workArea = belowMenuBar
    let open = try window()
    manager.open(open, at: Vector2(x: 780, y: 100))
    #expect(manager.bounds(of: open)?.x == 760)

    manager.keepsWindowsInWorkArea = true
    #expect(manager.bounds(of: open)?.x == 700)
    let later = try window()
    manager.open(later, at: Vector2(x: 780, y: 100))
    #expect(manager.bounds(of: later)?.x == 700)

    manager.keepsWindowsInWorkArea = false
    #expect(!open.staysInWorkArea && !later.staysInWorkArea)
}
