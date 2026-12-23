// Sheets: windows open over another, which waits for them. These run without a window, so they
// drive the manager's handling directly. A window is 200 by 130 with its title bar, and a sheet 100
// by 70.

import Foundation
@testable import Hudini
import Raylib
import Testing

private let area = Rectangle(x: 0, y: 0, width: 800, height: 600)

private func window(_ width: Int = 200, _ height: Int = 100, _ body: String = "") throws -> WindowFrame {
    let script = try UIScript(data: Data("<UIScript version='1'><Window width='\(width)' height='\(height)'/>\(body)</UIScript>".utf8))
    let frame = WindowFrame(view: UIView(script: script))
    frame.showsMinimizeButton = true
    return frame
}

private func sheet() throws -> WindowFrame {
    let frame = try window(100, 40)
    frame.showsMinimizeButton = false
    return frame
}

private func manager() -> WindowManager {
    let manager = WindowManager()
    manager.workArea = area
    return manager
}

private func isOrder(_ manager: WindowManager, _ windows: [WindowFrame]) -> Bool {
    manager.windows.map(ObjectIdentifier.init) == windows.map(ObjectIdentifier.init)
}

// MARK: Opening

@Test func aSheetOpensCenteredOverItsParentAndTheGameGoesOn() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent, at: Vector2(x: 100, y: 100))

    #expect(manager.open(sheet, over: parent))
    #expect(manager.bounds(of: sheet) == Rectangle(x: 150, y: 130, width: 100, height: 70))
    #expect(manager.frontWindow === sheet)
    #expect(manager.sheet(of: parent) === sheet)
    #expect(manager.parent(of: sheet) === parent)
    #expect(!manager.hasModal)
}

@Test func aSheetStaysInsideTheWorkAreaWhereverItsParentIs() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent, at: Vector2(x: 760, y: 570))
    manager.open(sheet, over: parent)
    #expect(manager.bounds(of: sheet) == Rectangle(x: 700, y: 530, width: 100, height: 70))

    let big = WindowManager.sheetBounds(size: Vector2(x: 900, y: 700), over: Rectangle(x: 10, y: 10, width: 200, height: 130), in: area)
    #expect((big.x, big.y) == (0, 0))
}

@Test func aSheetTallerThanItsParentLeavesTheTitleBarInReach() throws {
    let bounds = WindowManager.sheetBounds(size: Vector2(x: 100, y: 200), over: Rectangle(x: 100, y: 100, width: 200, height: 130), in: area)
    #expect(bounds.y == 130)
}

@Test func aSheetThatCannotOpenChangesNothing() throws {
    let (manager, parent, first, other) = (manager(), try window(), try sheet(), try window())
    #expect(!manager.open(first, over: parent))
    #expect(manager.windows.isEmpty)

    manager.open(parent)
    #expect(!manager.open(parent, over: parent))
    #expect(!manager.open(WindowFrame(title: "No view"), over: parent))
    #expect(manager.open(first, over: parent))
    #expect(!manager.open(try sheet(), over: first))
    manager.open(other)
    #expect(!manager.open(other, over: parent))
    #expect(!manager.open(first, over: other))
    #expect(isOrder(manager, [parent, first, other]))
}

@Test func anotherSheetReplacesTheFirstWhichHearsOfIt() throws {
    let (manager, parent, first, second) = (manager(), try window(), try sheet(), try sheet())
    var heard: [WindowFrame.Event] = []
    manager.open(parent)
    manager.open(first, over: parent) { heard.append($0) }
    manager.open(second, over: parent)

    #expect(heard == [.closeRequested])
    #expect(isOrder(manager, [parent, second]))
}

@Test func openingTheSameSheetAgainGivesItTheNewHandler() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    var heard: [String] = []
    manager.open(parent)
    manager.open(sheet, over: parent) { _ in heard.append("old") }
    #expect(manager.open(sheet, over: parent) { _ in heard.append("new") })

    #expect(heard.isEmpty)
    _ = manager.deliver([.closeRequested], from: sheet)
    #expect(heard == ["new"])
}

@Test func openingASheetBringsBackAMinimizedParent() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent)
    manager.minimize(parent)
    manager.open(sheet, over: parent)

    #expect(!manager.isMinimized(parent))
    #expect(!manager.isMinimized(sheet))
    #expect(manager.frontWindow === sheet)
}

// MARK: Order and input

@Test func pressingEitherBringsBothToTheFront() throws {
    let (manager, parent, sheet, other) = (manager(), try window(), try sheet(), try window())
    manager.open(parent, at: Vector2(x: 0, y: 0))
    manager.open(sheet, over: parent)
    manager.open(other, at: Vector2(x: 400, y: 300))
    #expect(manager.frontWindow === other)

    manager.focusWindow(at: Vector2(x: 5, y: 120)) // The parent, beside its sheet.
    #expect(isOrder(manager, [other, parent, sheet]))
    // Another window still comes forward with the sheet open, and takes the input.
    manager.focusWindow(at: Vector2(x: 410, y: 420))
    #expect(manager.frontWindow === other)
    manager.focusWindow(at: Vector2(x: 100, y: 60)) // The sheet.
    #expect(isOrder(manager, [other, parent, sheet]))
}

@Test func aSheetOverAModalWindowIsModalWithIt() throws {
    let (manager, other, modal, sheet, newer) = (manager(), try window(), try window(), try sheet(), try window())
    manager.open(other)
    manager.open(modal, modal: true)
    manager.open(sheet, over: modal)
    manager.open(newer)

    #expect(isOrder(manager, [other, newer, modal, sheet]))
    #expect(manager.hasModal)
    #expect(manager.snapshot().map(\.isModal) == [false, false, true, true])
    manager.close(sheet)
    #expect(manager.frontWindow === modal)
    #expect(manager.hasModal)
}

@Test func theParentsBarStillClosesAndMinimizesButItsContentsWait() throws {
    let toolbar = "<ToolbarItem name='go' title='Go'/><Button name='agree' x='0' y='0' width='200' height='100'/>"
    let (manager, parent, sheet) = (manager(), try window(200, 100, toolbar), try sheet())
    manager.open(parent, at: .zero)
    manager.open(sheet, over: parent)
    func press(_ point: Vector2) -> [WindowFrame.Event] {
        manager.pressBar(over: parent, sheet: sheet, at: point).map(\.event)
    }
    let bounds = try #require(manager.bounds(of: parent))
    func center(_ bounds: Rectangle) -> Vector2 {
        Vector2(x: bounds.x + (bounds.width / 2), y: bounds.y + (bounds.height / 2))
    }

    #expect(press(center(parent.buttonBounds(bounds, slot: 0))) == [.closeRequested])
    #expect(press(center(parent.buttonBounds(bounds, slot: 1))) == [.minimizeRequested])
    #expect(press(center(parent.toolBounds(bounds, 0))).isEmpty)
    #expect(press(Vector2(x: 5, y: 125)).isEmpty)
    #expect(!parent.isDragging)
}

@Test func openingASheetTakesTheKeyboardFromItsParent() throws {
    let (manager, sheet) = (manager(), try sheet())
    let parent = try window(200, 100, "<TextField name='field' x='0' y='0' width='90' height='20'/>")
    let field = try #require(parent.view?.textField(named: "field"))
    manager.open(parent)
    field.setFocused(true)
    manager.open(sheet, over: parent)
    #expect(!field.isFocused)
}

// MARK: Dragging

@Test(arguments: [Vector2(x: 190, y: 110), Vector2(x: 240, y: 145)])
func draggingEitherBarMovesBoth(press: Vector2) throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent, at: Vector2(x: 100, y: 100))
    manager.open(sheet, over: parent)

    _ = manager.pressBar(over: parent, sheet: sheet, at: press)
    manager.dragParent(parent, to: Vector2(x: press.x + 50, y: press.y + 20), isHeld: true)
    manager.dragParent(parent, to: Vector2(x: press.x + 50, y: press.y + 20), isHeld: false)

    #expect(manager.bounds(of: parent) == Rectangle(x: 150, y: 120, width: 200, height: 130))
    #expect(manager.bounds(of: sheet) == Rectangle(x: 200, y: 150, width: 100, height: 70))
    #expect(!parent.isDragging)
}

// MARK: Minimizing and closing

@Test func minimizingAndRestoringTheParentTakesTheSheetAlong() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent)
    manager.open(sheet, over: parent)
    #expect(!manager.minimize(sheet))

    #expect(manager.minimize(parent))
    #expect(manager.isMinimized(sheet))
    #expect(manager.frontWindow == nil)
    #expect(manager.minimizedWindows.map(ObjectIdentifier.init) == [ObjectIdentifier(parent)])

    manager.restore(parent)
    #expect(!manager.isMinimized(sheet))
    #expect(manager.frontWindow === sheet)
}

@Test func closingTheParentClosesTheSheetFirstAndItHears() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    var wasParentOpen: Bool?
    manager.open(parent)
    manager.open(sheet, over: parent) { event in
        #expect(event == .closeRequested)
        wasParentOpen = manager.isOpen(parent)
        // What a handler does for its own close button, and one that closes both.
        manager.close(sheet)
        manager.close(parent)
    }
    #expect(manager.close(parent))
    #expect(wasParentOpen == true)
    #expect(manager.windows.isEmpty)
}

@Test func aSheetThatReopensItselfStillCloses() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent)
    func open() {
        manager.open(sheet, over: parent) { _ in open() }
    }
    open()
    #expect(manager.close(parent))
    #expect(manager.windows.isEmpty)
}

@Test func aClosedSheetOpensAsAWindowOfItsOwn() throws {
    let (manager, parent, sheet) = (manager(), try window(), try sheet())
    manager.open(parent, at: .zero)
    manager.open(sheet, over: parent)
    manager.close(sheet)
    manager.open(sheet, at: Vector2(x: 300, y: 300))

    #expect(!sheet.isSheet)
    #expect(manager.parent(of: sheet) == nil)
    #expect(manager.bounds(of: sheet) == Rectangle(x: 300, y: 300, width: 100, height: 70))
}

@Test func aSnapshotSaysWhichWindowASheetIsOver() throws {
    let (manager, other, parent, sheet) = (manager(), try window(), try window(), try sheet())
    manager.open(other)
    manager.open(parent)
    manager.open(sheet, over: parent)
    #expect(manager.snapshot().map(\.parentIndex) == [nil, nil, 1])
}
