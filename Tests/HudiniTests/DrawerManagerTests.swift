// A drawer under a manager's windows: its place, whose the pointer and keyboard are, and closing it. These run
// without a window, on a pretend screen of 800 by 600.

import Foundation
@testable import Hudini
import Raylib
import Testing

private let screen = Rectangle(x: 0, y: 0, width: 800, height: 600)

private func frame(_ root: String, _ body: String = "") throws -> WindowFrame {
    let frame = WindowFrame(view: UIView(script: try UIScript(data: Data("<UIScript>\(root)\(body)</UIScript>".utf8))))
    frame.menuBar?.measure = { $0.count * 8 }
    return frame
}

private func drawer(_ body: String = "", edge: String = "left") throws -> WindowFrame {
    try frame("<Drawer width='300' height='500' edge='\(edge)'/>", body)
}

private func window(_ body: String = "") throws -> WindowFrame {
    try frame("<Window width='200' height='100'/>", body)
}

private func shell(_ body: String = "") throws -> WindowFrame {
    try frame("<Shell width='400' height='300'/>", body)
}

private func manager() -> WindowManager {
    let manager = WindowManager()
    manager.testScreen = screen
    // The slide has tests of its own.
    manager.drawerSlideTime = 0
    return manager
}

private let field = "<TextField name='field' x='10' y='40' width='100' height='20'/>"
private let page = "<List name='people' x='10' y='10' width='280' height='480' edgeOffsetTop='10' edgeOffsetBottom='10'/>"
private let onDrawer = Vector2(x: 250, y: 300)
private let besideDrawer = Vector2(x: 350, y: 300)

// MARK: Its place

@Test func aDrawerIsAsTallAsItsRoomAndAgainstItsEdge() throws {
    let (manager, left, right) = (manager(), try drawer(page), try drawer(edge: "right"))
    manager.workArea = Rectangle(x: 0, y: 40, width: 800, height: 460)
    #expect(manager.drawerSnapshot() == nil && manager.drawer == nil)
    #expect(manager.openDrawer(left))
    #expect(manager.drawer === left && manager.windows.isEmpty)
    #expect(manager.drawerSnapshot()?.bounds == Rectangle(x: 0, y: 40, width: 300, height: 460))
    #expect(left.view?.windowSize == Vector2(x: 300, y: 460))

    manager.workArea = nil
    _ = manager.update()
    #expect(manager.drawerSnapshot()?.controls.first { $0.name == "people" }?.bounds
        == Rectangle(x: 10, y: 10, width: 280, height: 580))

    #expect(manager.openDrawer(right))
    #expect(manager.drawer === right)
    #expect(manager.drawerSnapshot()?.bounds == Rectangle(x: 500, y: 0, width: 300, height: 600))
}

@Test func aDrawerKeepsClearOfAShellsBarAndSidebar() throws {
    let manager = manager()
    manager.showShell(try shell("""
        <ToolbarItem name='go' title='Go'/><Sidebar name='side' width='120'/><Pane name='one' title='One'/>
        """))
    manager.openDrawer(try drawer())
    #expect(manager.drawerSnapshot()?.bounds == Rectangle(x: 120, y: 30, width: 300, height: 570))
}

@Test func aDrawerFitsARoomTooSmallForIt() throws {
    let (manager, drawer) = (manager(), try drawer(page, edge: "right"))
    manager.workArea = Rectangle(x: 10, y: 0, width: 200, height: 0)
    manager.openDrawer(drawer)
    _ = manager.update()
    #expect(manager.drawerSnapshot()?.bounds == Rectangle(x: 30, y: 0, width: 180, height: 0))
}

@Test func aDrawersToolbarItemsTakeABarFromItsHeight() throws {
    let (manager, drawer) = (manager(), try drawer("""
        <ToolbarItem name='oneItem' title='One' tab='one'/><ToolbarItem name='twoItem' title='Two' tab='two'/>
        <Tab name='one'>\(page)</Tab><Tab name='two'>\(field)</Tab>
        """))
    manager.openDrawer(drawer)
    #expect(drawer.view?.windowSize == Vector2(x: 300, y: 570))
    let two = try #require(manager.drawerSnapshot()?.controls.first { $0.name == "twoItem" }?.bounds)
    let bounds = Rectangle(x: 0, y: 0, width: 300, height: 600)
    #expect(drawer.press(at: Vector2(x: two.x + 2, y: two.y + 2), in: bounds) == [.view(.pressed(control: "twoItem"))])
    #expect(drawer.view?.isShown("field") == true && drawer.view?.isShown("people") == false)
}

// MARK: Opening and closing

@Test func onlyADrawersDocumentOpensAsOne() throws {
    let (manager, window, shell, drawer) = (manager(), try window(), try shell(), try drawer())
    #expect(!manager.openDrawer(window) && !manager.openDrawer(shell))
    #expect(manager.openDrawer(drawer))
    // It's in one place at a time.
    manager.open(drawer)
    #expect(!manager.showShell(drawer) && !manager.isOpen(drawer))
    manager.closeDrawer()
    manager.open(drawer)
    #expect(manager.isOpen(drawer) && !manager.openDrawer(drawer))
}

@Test func closingADrawerSaysWhetherOneWasOpen() throws {
    let (manager, drawer) = (manager(), try drawer(field))
    #expect(!manager.closeDrawer())
    manager.openDrawer(drawer)
    drawer.view?.focus(named: "field")
    #expect(manager.closeDrawer() && manager.drawer == nil)
    #expect(drawer.view?.focusedControl == nil && !manager.contains(onDrawer))
}

@Test func escapeAsksToCloseADrawerWithTheKeyboard() throws {
    let area = screen
    var layer = DrawerLayer()
    let drawer = try drawer()
    layer.open(drawer, handler: nil)
    layer.advance(by: 0, over: 0)
    func escape(_ keys: UIView.KeyUse) -> [WindowFrame.Event] {
        let (events, usedInput) = layer.update(in: area, keys: keys, hasPointer: false, isEscapePressed: true)
        #expect(usedInput == !events.isEmpty)
        return events
    }
    #expect(escape(.normal) == [.closeRequested])
    #expect(escape(.none).isEmpty)
    drawer.showsCloseButton = false
    #expect(escape(.normal).isEmpty)
}

@Test func aDrawersEventsReachItsHandler() throws {
    let (manager, drawer) = (manager(), try drawer())
    var heard: [WindowFrame.Event] = []
    manager.openDrawer(drawer) { _ in heard.append(.minimizeRequested) }
    // Opened again, it has the new handler.
    manager.openDrawer(drawer) { heard.append($0) }
    let events = manager.deliver([.closeRequested], from: drawer)
    #expect(heard == [.closeRequested] && events.first?.window === drawer)
}

// MARK: Pointer and keyboard

@Test func aDrawerKeepsClicksFromTheGameAndTheShell() throws {
    let (manager, drawer) = (manager(), try drawer())
    #expect(!manager.contains(onDrawer))
    manager.openDrawer(drawer)
    #expect(manager.contains(onDrawer) && !manager.contains(besideDrawer))
    manager.showShell(try shell())
    #expect(!manager.isShellPointer(at: onDrawer) && manager.isShellPointer(at: besideDrawer))
}

@Test func theKeyboardGoesToTheDrawerBeforeTheShellAndAfterTheWindows() throws {
    let (manager, drawer, window) = (manager(), try drawer(field), try window())
    manager.showShell(try shell(field))
    manager.openDrawer(drawer)
    #expect(manager.drawerHasKeys && drawer.view?.hasKeys == true && manager.shell?.view?.hasKeys == false)
    manager.open(window)
    _ = manager.update()
    #expect(!manager.drawerHasKeys && window.view?.hasKeys == true && drawer.view?.hasKeys == false)
    drawer.view?.focus(named: "field")
    _ = manager.update()
    #expect(manager.drawerHasKeys && window.view?.hasKeys == false)
    manager.closeDrawer()
    #expect(window.view?.hasKeys == true)
}

@Test func aDrawerOpeningLeavesTheKeyboardWhereThePlayerIsTyping() throws {
    let (manager, shell, drawer) = (manager(), try shell(field), try drawer(field))
    manager.showShell(shell)
    shell.view?.focus(named: "field")
    manager.openDrawer(drawer)
    _ = manager.update()
    #expect(manager.shellHasKeys && drawer.view?.focusedControl == nil)
}

@Test func aWindowTakesTheKeyboardFromADrawerAndGivesItBack() throws {
    let (manager, drawer, window) = (manager(), try drawer(field), try window())
    manager.openDrawer(drawer)
    drawer.view?.focus(named: "field")
    _ = manager.update()
    manager.open(window)
    _ = manager.update()
    #expect(drawer.view?.focusedControl == nil && !manager.drawerHasKeys)
    manager.close(window)
    _ = manager.update()
    #expect(drawer.view?.focusedControl == "field" && manager.drawerHasKeys)
}

@Test func aModalWindowMakesADrawerWait() throws {
    let (manager, drawer) = (manager(), try drawer(field))
    manager.openDrawer(drawer)
    drawer.view?.focus(named: "field")
    manager.open(try window(), modal: true)
    #expect(!manager.drawerHasKeys)
    #expect(manager.drawerSnapshot()?.isFront == false)
}

// MARK: Bringing a window back to the middle

@Test func aDraggedWindowComesBackToTheMiddle() throws {
    let (manager, window) = (manager(), try window())
    manager.workArea = Rectangle(x: 0, y: 40, width: 800, height: 500)
    manager.open(window, at: Vector2(x: 10, y: 50))
    let start = try #require(manager.bounds(of: window))
    #expect(window.beginDragging(at: Vector2(x: start.x + 100, y: start.y + 10), within: start))
    window.drag(to: Vector2(x: 790, y: 530), isHeld: true, windowSize: Vector2(x: start.width, y: start.height))
    #expect(try #require(manager.bounds(of: window)).x > 600)

    #expect(manager.center(window))
    let middle = try #require(manager.bounds(of: window))
    #expect(middle.x == 300 && middle.y == 40 + ((500 - middle.height) / 2).rounded(.down))
    #expect(!window.isDragging)
    // It opens where it was last put.
    manager.close(window)
    manager.open(window, at: .zero)
    #expect(manager.bounds(of: window) == middle)
}

@Test func onlyAnOpenWindowOfItsOwnCanBeCentered() throws {
    let (manager, parent, sheet) = (manager(), try window(), try window())
    #expect(!manager.center(parent))
    manager.open(parent, at: .zero)
    #expect(manager.open(sheet, over: parent))
    #expect(!manager.center(sheet) && manager.center(parent))
    let (over, under) = (try #require(manager.bounds(of: sheet)), try #require(manager.bounds(of: parent)))
    #expect(over.x == under.x)
}

@Test func aWindowTooBigForTheAreaGoesToItsTopLeft() throws {
    let (manager, window) = (manager(), try window())
    manager.workArea = Rectangle(x: 20, y: 30, width: 100, height: 60)
    manager.open(window, at: Vector2(x: 60, y: 50))
    manager.center(window)
    let bounds = try #require(manager.bounds(of: window))
    #expect(bounds.x == 20 && bounds.y == 30)
}
