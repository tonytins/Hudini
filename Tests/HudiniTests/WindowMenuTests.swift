// Menus inside a window, as Windows has them: a frame shows its document's menus in a bar under
// its title bar. These run without a window: the bar measures each character as 8 pixels, and every
// window here is 200 by 100 under a 30-pixel title bar and a 24-pixel menu bar.

import Foundation
@testable import Hudini
import Raylib
import Testing

nonisolated private let screen = Rectangle(x: 0, y: 0, width: 800, height: 600)

nonisolated private let jotterDocument = """
    <UIScript>
      <Window width='200' height='100'/>
      <Sidebar name='sections' width='40'/>
      <Pane name='page' title='Page'/>
      <Menu name='file' title='File' hotkey='F'>
        <MenuItem name='newPage' title='New Page' hotkey='N' shortcut='Ctrl+N'/>
        <MenuItem name='exit' title='Exit' hotkey='X'/>
      </Menu>
      <Menu name='edit' title='Edit' hotkey='E'>
        <MenuItem name='clear' title='Clear' hotkey='C'/>
      </Menu>
    </UIScript>
    """

private func frame(_ document: String = jotterDocument, showsMenuBar: Bool = true) throws -> WindowFrame {
    let frame = WindowFrame(view: UIView(script: try UIScript(data: Data(document.utf8))))
    frame.workArea = screen
    frame.showsMenuBar = showsMenuBar
    frame.menuBar?.measure = { $0.count * 8 }
    return frame
}

private func press(_ point: Vector2) -> MenuBar.Input {
    MenuBar.Input(pointer: point, isPressed: true)
}

// A window at (100, 50): its title bar runs to 80, its menu bar to 104. "File" is 32 wide with 10
// on each side.
nonisolated private let origin = Vector2(x: 100, y: 50)
nonisolated private let fileTitle = Vector2(x: 120, y: 92)

// MARK: Room

@Test func aMenuBarMakesTheWindowTallerAndPutsTheViewUnderIt() throws {
    let window = try frame()
    let bounds = window.place(at: origin)

    // The sidebar adds 40 across, and the menu bar 24 down.
    #expect(bounds == Rectangle(x: 100, y: 50, width: 240, height: 100 + 30 + 24))
    #expect(window.menuBarBounds(in: bounds) == Rectangle(x: 100, y: 80, width: 240, height: 24))
    #expect(window.viewBounds(in: bounds) == Rectangle(x: 140, y: 104, width: 200, height: 100))
    #expect(window.sidebarBounds(in: bounds)?.y == 104)
}

@Test func aWindowShowsNoMenuBarUnlessAskedOrWithoutMenus() throws {
    let hidden = try frame(showsMenuBar: false)
    let withoutMenus = try frame("<UIScript><Window width='200' height='100'/></UIScript>")

    #expect(hidden.menuBarBounds(in: hidden.place(at: origin)) == nil)
    #expect(hidden.place(at: origin).height == 130)
    #expect(withoutMenus.menuBar?.menus.isEmpty == true)
    #expect(!withoutMenus.hasMenuBar)
    #expect(withoutMenus.place(at: origin).height == 130)
}

@Test func aFrameAroundTheHostsContentHasNoMenuBar() {
    #expect(WindowFrame(title: "Map").menuBar == nil)
}

// MARK: Input

@Test func aPickedItemReachesTheHostAsAPress() throws {
    let window = try frame()
    let bounds = window.place(at: origin)

    #expect(window.updateMenuBar(press(fileTitle), in: bounds).isEmpty)
    #expect(window.hasOpenMenu)
    let exit = try #require(window.menuBar).entryBounds(1, of: 0, in: try #require(window.menuBarBounds(in: bounds)))
    #expect(window.updateMenuBar(press(Vector2(x: exit.x + 10, y: exit.y + 10)), in: bounds) == [.view(.pressed(control: "exit"))])
    #expect(!window.hasOpenMenu)
}

@Test func aShortcutPicksAnItemWithEveryMenuClosed() throws {
    let window = try frame()
    let input = MenuBar.Input(pointer: Vector2(x: 500, y: 500), isControlHeld: true, keys: [.character("N")])

    #expect(window.updateMenuBar(input, in: window.place(at: origin)) == [.view(.pressed(control: "newPage"))])
}

@Test func aHiddenMenuBarTakesNoInput() throws {
    let window = try frame(showsMenuBar: false)
    let input = MenuBar.Input(pointer: Vector2(x: 500, y: 500), isControlHeld: true, keys: [.character("N")])

    #expect(window.updateMenuBar(input, in: window.place(at: origin)).isEmpty)
}

@Test func aDropDownMayHangPastTheWindowButNotTheWorkArea() throws {
    let window = try frame()
    window.workArea = Rectangle(x: 0, y: 0, width: 400, height: 600)
    // Near the area's right edge, so the 160-wide drop-down can't start under its title.
    let bounds = window.place(at: Vector2(x: 300, y: 50))
    let strip = try #require(window.menuBarBounds(in: bounds))
    _ = window.updateMenuBar(press(Vector2(x: 300 + 20, y: 92)), in: bounds)

    #expect(try #require(window.menuBar).dropDownBounds(of: 0, in: strip).x == 400 - 160)
}

@Test func openingAMenuDropsATitleEdit() throws {
    let window = try frame("""
        <UIScript>
          <Window width='200' height='100'/>
          <TitleField name='address'/>
          <Menu name='file' title='File'/>
        </UIScript>
        """)
    let bounds = window.place(at: origin)
    _ = window.press(at: Vector2(x: window.titleBounds(bounds).x + 5, y: 60), in: bounds)
    #expect(window.isEditingTitle)

    _ = window.updateMenuBar(press(fileTitle), in: bounds)
    #expect(!window.isEditingTitle)
}

// MARK: The window manager

@Test func theManagerTurnsMenuBarsOnForEveryWindow() throws {
    let windows = WindowManager()
    let first = try frame(showsMenuBar: false)
    windows.open(first)

    windows.showsMenusInWindows = true
    #expect(first.showsMenuBar)
    let second = try frame(showsMenuBar: false)
    windows.open(second)
    #expect(second.showsMenuBar)

    windows.showsMenusInWindows = false
    #expect(!first.showsMenuBar && !second.showsMenuBar)
}

@Test func anOpenMenuKeepsItsWindowInFront() throws {
    let windows = WindowManager()
    windows.workArea = screen
    windows.showsMenusInWindows = true
    let back = try frame()
    let front = try frame()
    windows.open(back, at: Vector2(x: 400, y: 300))
    windows.open(front, at: origin)
    _ = front.updateMenuBar(press(fileTitle), in: try #require(windows.bounds(of: front)))

    // A press on the window behind closes the menu, rather than bringing that window forward.
    windows.focusWindow(at: Vector2(x: 450, y: 400))
    #expect(windows.frontWindow === front)
}

@Test func aWindowLeavingTheFrontClosesItsMenu() throws {
    let windows = WindowManager()
    windows.workArea = screen
    windows.showsMenusInWindows = true
    let back = try frame()
    let front = try frame()
    windows.open(back, at: Vector2(x: 400, y: 300))
    windows.open(front, at: origin)
    _ = front.updateMenuBar(press(fileTitle), in: try #require(windows.bounds(of: front)))

    windows.bringToFront(back)
    #expect(!front.hasOpenMenu)
}
