// A desktop with one menu bar, for Menus and Status Items.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(560, 320, "Menus")
SetExitKey(.null)
SetTargetFPS(60)

let theme = InterfaceTheme.standardLight

// snippet.show
// snippet.document
let document = """
<UIScript version="1">
  <Window width="260" height="140"/>
  <List name="notes" x="8" y="8" width="244" height="124"
        selectable="true"/>

  <Menu name="notesMenu" title="Notes" hotkey="N">
    <MenuItem name="newNote" title="New Note" hotkey="N" shortcut="Ctrl+N"/>
    <MenuItem name="deleteNote" title="Delete Note" hotkey="D"
              shortcut="Ctrl+D"/>
    <MenuSeparator/>
    <MenuItem name="clearAll" title="Clear All Notes" hotkey="C"/>
  </Menu>
</UIScript>
"""
// snippet.setup
let desktopMenus = [
    UIScript.Menu(name: "desktop", title: "Desktop", hotkey: "D", entries: [
        .item(.init(name: "about", title: "About", hotkey: "A")),
        .separator,
        .item(.init(name: "shutDown", title: "Shut Down", hotkey: "S")),
    ]),
]
let menuBar = MenuBar(menus: desktopMenus, theme: theme)
menuBar.statusItems = [MenuBar.StatusItem(name: "clock", title: "12:00")]
// snippet.end
// snippet.hide
let view = UIView(script: try UIScript(data: Data(document.utf8)), theme: theme)
view.list(named: "notes")?.items = ["Buy pears", "Water the lamp", "Try every menu"]
let windows = WindowManager()
windows.open(WindowFrame(view: view, title: "Notes"), at: Vector2(x: 200, y: 110)) { event in
    if event == .view(.pressed(control: "clearAll")) {
        view.list(named: "notes")?.items = []
    }
}

@MainActor func handleDesktopItem(_ name: String) -> Bool {
    name == "about" || name == "shutDown" || name == "clock"
}

// snippet.show
while !WindowShouldClose() {
    // snippet.update
    let bar = Rectangle(x: 0, y: 0, width: Float(GetScreenWidth()), height: 24)
    windows.workArea = Rectangle(
        x: 0, y: bar.height,
        width: bar.width, height: Float(GetScreenHeight()) - bar.height
    )

    let windowMenus = windows.frontWindow?.view?.menus ?? []
    let menus = UIScript.Menu.merging(windowMenus, into: desktopMenus)
    if menus != menuBar.menus {
        menuBar.menus = menus // Closes an open menu, so only when they differ.
    }

    // The open list of a popup takes all input, and so does an open menu.
    if !windows.hasOpenPopup, let name = menuBar.update(in: bar),
       !handleDesktopItem(name) {
        windows.pressMenuItem(named: name)
    }
    if windows.hasOpenPopup || !menuBar.tookInput {
        windows.update()
    }
    // snippet.end

    BeginDrawing()
    ClearBackground(Color(r: 70, g: 104, b: 150, a: 255))
    // snippet.draw
    windows.draw()
    windows.drawTooltip()
    DrawRectangleRec(bar, theme.panel)
    menuBar.draw(in: bar)
    // snippet.end
    EndDrawing()
}

CloseWindow()
