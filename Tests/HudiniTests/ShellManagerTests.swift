// A shell under a manager's windows: its layout, the room it leaves, whose menus its bar shows, and whose the
// pointer and keyboard are. These run without a window, on a pretend screen of 800 by 600.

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

private func shell(_ body: String = "", modal: Bool = false) throws -> WindowFrame {
    try frame("<Shell width='400' height='300' modal='\(modal)'/>", body)
}

private func window(_ body: String = "") throws -> WindowFrame {
    try frame("<Window width='200' height='100'/>", body)
}

private func manager() -> WindowManager {
    let manager = WindowManager()
    manager.testScreen = screen
    return manager
}

private func menu(_ name: String, _ items: String..., role: String? = nil) -> String {
    let entries = items.map { "<MenuItem name='\($0)' title='\($0)'/>" }.joined()
    return "<Menu name='\(name)' title='\(name)' \(role.map { "role='\($0)'" } ?? "")>\(entries)</Menu>"
}

private func press(_ x: Float, _ y: Float) -> MenuBar.Input {
    MenuBar.Input(pointer: Vector2(x: x, y: y), isPressed: true)
}

private let button = "<Button name='b' x='10' y='10' width='50' height='20'/>"
private let field = "<TextField name='field' x='10' y='40' width='100' height='20'/>"
private let sidebar = "<Sidebar name='side' width='120'/><Pane name='one' title='One'/><Pane name='two' title='Two'/>"

// Picks a menu's only item from the shell's bar, as two presses do.
private func pick(_ menu: String, in manager: WindowManager) throws -> [WindowManager.Event]? {
    let shell = try #require(manager.shell)
    let bar = try #require(shell.menuBar)
    let strip = try #require(shell.menuBarBounds(in: screen))
    let index = try #require(bar.menus.firstIndex { $0.name == menu })
    bar.dropDownArea = screen
    let title = bar.titleBounds(index, in: strip)
    _ = manager.updateShellBar(press(title.x + 2, title.y + 2))
    let entry = bar.entryBounds(0, of: index, in: strip)
    return manager.updateShellBar(press(entry.x + 2, entry.y + 2))
}

// MARK: Showing

@Test func aShellFillsTheScreenAndIsNoneOfTheWindows() throws {
    let (manager, shell) = (manager(), try shell(button))
    #expect(manager.showShell(shell))
    #expect(manager.shell === shell)
    #expect(manager.windows.isEmpty && !manager.isOpen(shell) && !manager.hasModal)
    #expect(shell.view?.windowSize == Vector2(x: 800, y: 600))
    #expect(shell.viewBounds(in: screen) == screen)
    #expect(manager.windowArea == nil)
}

@Test func aShellNeverGoesBelowItsSmallestSize() throws {
    let (manager, shell) = (manager(), try frame("<Shell width='1200' height='900' minWidth='1000' minHeight='500'/>"))
    manager.showShell(shell)
    #expect(shell.view?.windowSize == Vector2(x: 1000, y: 600))
}

@Test func oneShellTakesThePlaceOfAnother() throws {
    let (manager, menu, credits) = (manager(), try shell(modal: true), try shell(sidebar))
    manager.showShell(menu)
    manager.showShell(credits)
    #expect(manager.shell === credits)
    #expect(!menu.isShell && credits.isShell && !manager.isShellModal)
    #expect(manager.closeShell())
    #expect(manager.shell == nil && !credits.isShell)
    #expect(!manager.closeShell())
}

@Test func aWindowIsNotAShellAtTheSameTime() throws {
    let (manager, window, shell) = (manager(), try window(), try shell())
    manager.open(window)
    #expect(!manager.showShell(window))
    #expect(!manager.showShell(WindowFrame(title: "The host's own")))
    manager.showShell(shell)
    manager.open(shell)
    #expect(!manager.open(shell, over: window))
    #expect(manager.windows.count == 1 && manager.shell === shell)
}

@Test func theGameMaySayWhetherAShellIsModal() throws {
    let (manager, shell, window) = (manager(), try shell(modal: true), try window())
    manager.showShell(shell)
    #expect(manager.isShellModal && !manager.hasModal)
    manager.showShell(shell, modal: false)
    #expect(!manager.isShellModal)
    manager.showShell(window, modal: true)
    #expect(manager.isShellModal && manager.shell === window)
}

// MARK: The bar, the sidebar, and the room they leave

@Test func aShellHasABarOnlyForToolbarItemsAndMenus() throws {
    let manager = manager()
    for (body, height) in [("", 0), (menu("game", "quit"), 24), ("<ToolbarItem name='back' title='Back'/>", 30)] {
        let shell = try shell(body)
        manager.showShell(shell)
        #expect(shell.viewBounds(in: screen).y == Float(height))
        #expect(shell.view?.windowSize.y == Float(600 - height))
    }
}

@Test func windowsKeepClearOfAShellsBarAndSidebar() throws {
    let (manager, shell, window) = (manager(), try shell(menu("game", "quit") + sidebar), try window())
    manager.showShell(shell)
    #expect(manager.windowArea == Rectangle(x: 120, y: 24, width: 680, height: 576))
    manager.open(window, at: .zero)
    #expect(try #require(manager.bounds(of: window)).y == 24)

    // The game's own panel, along the bottom, comes out of it too.
    manager.workArea = Rectangle(x: 0, y: 0, width: 800, height: 550)
    #expect(window.workArea == Rectangle(x: 120, y: 24, width: 680, height: 526))
    manager.closeShell()
    #expect(window.workArea == manager.workArea)
}

@Test func aShellHasNothingToCloseDragOrResizeItBy() throws {
    let (manager, shell) = (manager(), try frame("<Window width='200' height='100' resizable='true'/>", "<ToolbarItem name='back' title='Back'/>"))
    shell.showsMinimizeButton = true
    manager.showShell(shell)
    let close = shell.buttonBounds(screen, slot: 0)
    #expect(!shell.isCloseButton(at: Vector2(x: close.x + 5, y: close.y + 5), in: screen))
    #expect(shell.press(at: Vector2(x: close.x + 5, y: close.y + 5), in: screen).isEmpty)
    #expect(!shell.isResizable)
    let kinds = try #require(manager.shellSnapshot()).controls.map(\.kind)
    #expect(kinds == [.toolbarItem])
}

@Test func aShellsTabsAndPanesSwitch() throws {
    let (manager, shell) = (manager(), try shell("""
        <ToolbarItem name='aItem' title='A' tab='a'/><ToolbarItem name='cItem' title='C' tab='c'/>
        <Tab name='a'/><Tab name='c'>\(button)</Tab>\(sidebar)
        """))
    manager.showShell(shell)
    let tab = shell.toolBounds(screen, 1)
    #expect(shell.press(at: Vector2(x: tab.x + 2, y: tab.y + 2), in: screen) == [.view(.pressed(control: "cItem"))])
    #expect(shell.view?.selectedTab == "c")
    let row = try #require(shell.sidebarRowBounds(in: screen, 1))
    #expect(shell.press(at: Vector2(x: row.x + 2, y: row.y + 2), in: screen) == [.view(.selected(control: "side", index: 1, item: "two"))])
}

// MARK: Menus

@Test func theFrontWindowsMenusJoinTheShellsBar() throws {
    let (manager, shell, notes) = (manager(), try shell(menu("system", "quit") + menu("window", "minimize")), try window(menu("note", "add")))
    manager.windowMenusPosition = .before(menuNamed: "window")
    manager.showShell(shell)
    manager.open(notes)
    _ = manager.update()
    #expect(shell.menuBar?.menus.map(\.name) == ["system", "note", "window"])
    manager.minimize(notes)
    _ = manager.update()
    #expect(shell.menuBar?.menus.map(\.name) == ["system", "window"])
}

@Test func aPickedItemGoesWhereItCameFrom() throws {
    let (manager, shell, notes) = (manager(), try shell(menu("system", "quit")), try window(menu("note", "add")))
    var heard: [String] = []
    manager.showShell(shell) { heard.append("shell \($0)") }
    manager.open(notes) { heard.append("notes \($0)") }
    _ = manager.update()
    #expect(try pick("system", in: manager) == [.init(window: shell, event: .view(.pressed(control: "quit")))])
    #expect(try pick("note", in: manager) == [.init(window: notes, event: .view(.pressed(control: "add")))])
    #expect(heard.map { $0.prefix(5) } == ["shell", "notes"])
}

@Test func aWindowsMenusStayInItWhenTheHostAsks() throws {
    let (manager, shell, notes) = (manager(), try shell(menu("system", "quit")), try window(menu("note", "add")))
    manager.showsMenusInWindows = true
    manager.showShell(shell)
    manager.open(notes)
    _ = manager.update()
    #expect(shell.menuBar?.menus.map(\.name) == ["system"])
    #expect(notes.hasMenuBar)
}

@Test func aShellWithoutABarDoesNotGrowOne() throws {
    let (manager, shell, notes) = (manager(), try shell(button), try window(menu("note", "add")))
    manager.showShell(shell)
    manager.open(notes)
    _ = manager.update()
    #expect(!shell.hasMenuBar && shell.viewBounds(in: screen) == screen)
}

@Test func whatsDisabledInAWindowsBarIsDisabledInTheShells() throws {
    let (manager, shell, notes) = (manager(), try shell(menu("system", "quit")), try window(menu("note", "add")))
    manager.showShell(shell)
    manager.open(notes)
    notes.menuBar?.setDisabled(true, named: "add")
    _ = manager.update()
    #expect(try pick("note", in: manager) == [])
    notes.menuBar?.setDisabled(false, named: "add")
    shell.menuBar?.close()
    #expect(try pick("note", in: manager)?.count == 1)
}

@Test func theShellsMenusWaitForAModalWindow() throws {
    let (manager, shell, ask) = (manager(), try shell(menu("system", "quit") + menu("help", "about", role: "help")), try window(menu("help", "why", role: "help")))
    manager.showShell(shell)
    shell.menuBar?.open(menuNamed: "system")
    manager.open(ask, modal: true)
    _ = manager.update()
    #expect(shell.menuBar?.openMenu == nil)
    #expect(shell.menuBar?.heldBack == ["quit", "about", "system"])
    #expect(try pick("system", in: manager) == nil)
    #expect(shell.menuBar?.openMenu == nil)
    #expect(try pick("help", in: manager) == [.init(window: ask, event: .view(.pressed(control: "why")))])
    manager.close(ask)
    _ = manager.update()
    #expect(shell.menuBar?.heldBack == [])
}

@Test func altDoesNotOpenADisabledMenu() throws {
    let bar = MenuBar(menus: [UIScript.Menu(name: "file", title: "File", hotkey: "F", entries: [.item(.init(name: "new", title: "New"))])])
    bar.measure = { $0.count * 8 }
    bar.setDisabled(true, named: "file")
    let altF = MenuBar.Input(pointer: .zero, isAltHeld: true, keys: [.character("f")])
    bar.update(altF, in: screen)
    #expect(bar.openMenu == nil)
    bar.setDisabled(false, named: "file")
    bar.update(altF, in: screen)
    #expect(bar.openMenu == 0)
}

@Test func theGamesMenusReplaceTheDocuments() throws {
    let (manager, shell) = (manager(), try shell(menu("system", "quit")))
    manager.showShell(shell)
    #expect(manager.shellMenus.map(\.name) == ["system"])
    manager.shellMenus.append(UIScript.Menu(name: "window", title: "Window", entries: []))
    #expect(shell.menuBar?.menus.map(\.name) == ["system", "window"])
}

// MARK: Whose pointer and keys

@Test func aShellHasThePointerWhereNoWindowIs() throws {
    let (manager, shell, window) = (manager(), try shell(button), try window())
    // Without a real screen, a window needs an area to be kept in.
    manager.workArea = screen
    manager.showShell(shell)
    manager.open(window, at: Vector2(x: 300, y: 300))
    #expect(manager.isShellPointer(at: Vector2(x: 20, y: 20)))
    #expect(!manager.isShellPointer(at: Vector2(x: 310, y: 310)))
    manager.shellTakesInput = false
    #expect(!manager.isShellPointer(at: Vector2(x: 20, y: 20)))
    manager.shellTakesInput = true
    manager.open(try frame("<Window width='200' height='100'/>"), modal: true)
    #expect(!manager.isShellPointer(at: Vector2(x: 20, y: 20)))
}

@Test func theGameGetsWhatAHUDDoesNotShow() throws {
    let manager = manager()
    let empty = Vector2(x: 700, y: 500)
    manager.showShell(try shell(menu("game", "quit") + sidebar + button))
    #expect(!manager.contains(empty))
    #expect(manager.contains(Vector2(x: 700, y: 10)))
    #expect(manager.contains(Vector2(x: 10, y: 500)))
    #expect(manager.contains(Vector2(x: 140, y: 40)))
    manager.showShell(try shell(modal: true))
    #expect(manager.contains(empty))
    manager.closeShell()
    #expect(!manager.contains(empty))
}

@Test func theKeyboardIsTheFrontWindowsUntilAShellsControlHasIt() throws {
    let (manager, shell, window) = (manager(), try shell(field), try window(field))
    manager.showShell(shell)
    _ = manager.update()
    #expect(manager.shellHasKeys)
    manager.open(window)
    _ = manager.update()
    #expect(!manager.shellHasKeys)
    #expect(window.view?.hasKeys == true && shell.view?.hasKeys == false)

    shell.view?.focus(named: "field")
    _ = manager.update()
    #expect(manager.shellHasKeys && window.view?.hasKeys == false)
}

@Test func aWindowTakesTheKeyboardAndGivesItBack() throws {
    let (manager, shell, first, second) = (manager(), try shell(field, modal: true), try window(), try window())
    manager.showShell(shell)
    shell.view?.focus(named: "field")
    _ = manager.update()
    manager.open(first)
    _ = manager.update()
    #expect(shell.view?.focusedControl == nil && !manager.shellHasKeys)
    manager.open(second)
    _ = manager.update()
    manager.close(second)
    _ = manager.update()
    #expect(shell.view?.focusedControl == nil)
    manager.close(first)
    _ = manager.update()
    #expect(shell.view?.focusedControl == "field" && manager.shellHasKeys)
}

@Test func aSnapshotShowsTheShellApartFromTheWindows() throws {
    let (manager, shell, window) = (manager(), try shell(button, modal: true), try window())
    #expect(manager.shellSnapshot() == nil)
    manager.showShell(shell)
    let alone = try #require(manager.shellSnapshot())
    #expect(alone.isFront && alone.isModal && alone.bounds == screen)
    #expect(alone.controls.map(\.name) == ["b"])
    manager.open(window)
    #expect(manager.shellSnapshot()?.isFront == false)
    #expect(manager.snapshot().count == 1)
    manager.shellOffset = Vector2(x: -30, y: 0)
    #expect(manager.shellSnapshot()?.controls.first?.bounds.x == -20)
}
