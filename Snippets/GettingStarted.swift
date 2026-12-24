// A window that asks for a name: the program Getting Started builds.

// snippet.imports
import Foundation
import Hudini
import Raylib

// snippet.document
let document = """
<UIScript version="1">
  <Window width="320" height="134"/>

  <Text name="greeting" x="16" y="14" width="288" height="18"
        style="heading" text="What should we call you?"/>
  <Form name="player" submit="save" default="save">
    <TextField name="playerName" x="16" y="42" width="288" height="30"
               placeholder="Your name" maximumLength="24"/>
    <Button name="save" x="204" y="88" width="100" height="30" text="Save"/>
  </Form>
</UIScript>
"""

// snippet.setup
InitWindow(480, 300, "My Game")
SetExitKey(.null)
SetTargetFPS(60)

let script = try UIScript(data: Data(document.utf8))
let view = UIView(script: script)
let window = WindowFrame(view: view, title: "New Player")
view.focus(named: "playerName")

// snippet.loop
var isOpen = true
while isOpen, !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 80, y: 60))
    for event in window.updateWindow(in: bounds) {
        switch event {
        case let .view(.submittedForm(form: "player", texts: texts)):
            let name = texts["playerName"] ?? ""
            let greeting = name.isEmpty
                ? "What should we call you?"
                : "Welcome, \(name)!"
            view.setText(greeting, named: "greeting")
        case .closeRequested:
            isOpen = false
        default:
            break
        }
    }

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    window.drawTooltip(in: bounds)
    EndDrawing()
}

CloseWindow()
// snippet.end
