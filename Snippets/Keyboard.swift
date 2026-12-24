// A game with keys of its own beside a window, for Working Without a Mouse.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(480, 260, "Keyboard")
SetExitKey(.null)
SetTargetFPS(60)

let document = """
<UIScript version="1">
  <Window width="300" height="130"/>
  <Text name="label" x="16" y="16" width="80" height="16" style="dim"
        text="Volume"/>
  <Slider name="volume" x="100" y="16" width="184" height="16"/>
  <Checkbox name="music" x="16" y="44" width="268" height="24"
            text="Music"/>
  <Form name="sound" default="done" cancel="done">
    <Button name="test" x="16" y="86" width="100" height="28" text="Test"/>
    <Button name="done" x="184" y="86" width="100" height="28" text="Done"/>
  </Form>
</UIScript>
"""
let windows = WindowManager()
let view = UIView(script: try UIScript(data: Data(document.utf8)))
view.setValue(0.6, named: "volume")
windows.open(WindowFrame(view: view, title: "Sound"), at: Vector2(x: 90, y: 40), modal: true)

@MainActor func togglePause() {}
@MainActor func openPauseMenu() {}

// snippet.show
while !WindowShouldClose() {
    // snippet.keys
    // Before the update, since the key that leaves a field still belongs to it.
    let isWindowTyping = windows.frontWindow?.view?.focusedControl != nil
    windows.update()

    if !isWindowTyping, !windows.tookInput, !windows.hasModal {
        if IsKeyPressed(.space) {
            togglePause()
        }
        if IsKeyPressed(.escape) {
            openPauseMenu()
        }
    }
    // snippet.end

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    windows.draw()
    EndDrawing()
}

CloseWindow()
