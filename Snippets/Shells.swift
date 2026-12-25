// A main menu, a window over it, and a game's own panels, for Taking the Whole Screen.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags([.msaa4xHint, .windowResizable])
InitWindow(640, 400, "Shells")
SetExitKey(.null)
SetTargetFPS(60)

let documents = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Documents")

@MainActor func makeFrame(_ file: String) throws -> WindowFrame {
    let script = try UIScript(contentsOf: documents.appendingPathComponent(file))
    return WindowFrame(view: UIView(script: script))
}

let aboutDocument = """
<UIScript version="1">
  <Window width="260" height="96"/>
  <Text name="words" x="16" y="16" width="228" height="16"
        text="A town with two sides and a river."/>
  <Form name="about" default="ok" cancel="ok">
    <Button name="ok" x="144" y="52" width="100" height="28" text="OK"/>
  </Form>
</UIScript>
"""
let about = WindowFrame(view: UIView(script: try UIScript(data: Data(aboutDocument.utf8))), title: "About")
var homes: [Vector2] = []
var isQuitting = false

@MainActor func drawTown() {
    ClearBackground(Color(r: 62, g: 104, b: 70, a: 255))
    DrawRectangle(0, 300, GetScreenWidth(), 34, Color(r: 74, g: 110, b: 170, a: 255))
    for home in homes {
        DrawRectangleV(home, Vector2(x: 26, y: 22), Color(r: 222, g: 205, b: 160, a: 255))
        DrawRectangleV(home, Vector2(x: 26, y: 8), Color(r: 164, g: 74, b: 60, a: 255))
    }
}

// snippet.show
// snippet.menu
let windows = WindowManager()
let start = try makeFrame("start.uix")
let hud = try makeFrame("hud.uix")

@MainActor func showStart() {
    windows.showShell(start) { event in
        switch event {
        case .view(.pressed(control: "play")): showTown()
        case .view(.pressed(control: "about")): showAbout()
        case .view(.pressed(control: "quit")): isQuitting = true
        default: break
        }
    }
}
// snippet.window
@MainActor func showAbout() {
    windows.open(about, at: Vector2(x: 330, y: 120)) { event in
        switch event {
        case .view(.pressed(control: "ok")), .closeRequested:
            windows.close(about)
        default:
            break
        }
    }
}
// snippet.hud
@MainActor func showTown() {
    windows.showShell(hud) { event in
        if event == .view(.pressed(control: "menu")) {
            showStart()
        }
    }
}
// snippet.end

showStart()

while !WindowShouldClose(), !isQuitting {
    // snippet.loop
    // Asked first, since a click can change what's showing.
    let pointer = GetMousePosition()
    let isInterfaces = windows.contains(pointer) || windows.hasModal
    windows.update()

    if IsMouseButtonPressed(MouseButton.left), !isInterfaces {
        homes.append(Vector2(x: pointer.x - 13, y: pointer.y - 11))
        hud.view?.setText("Homes: \(homes.count)", named: "homes")
    }

    BeginDrawing()
    drawTown()
    windows.draw()
    windows.drawTooltip()
    EndDrawing()
    // snippet.end
}

CloseWindow()
