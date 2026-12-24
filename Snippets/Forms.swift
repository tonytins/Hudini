// A window that joins a game, for Asking With Forms.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(480, 320, "Forms")
SetExitKey(.null)
SetTargetFPS(60)

// snippet.show
// snippet.document
let document = """
<UIScript version="1">
  <Window width="340" height="188"/>

  <Form name="join" submit="connect" default="connect" cancel="back">
    <Text name="addressLabel" x="16" y="14" width="308" height="16"
          style="dim" text="Address"/>
    <TextField name="address" x="16" y="34" width="308" height="28"
               placeholder="play.example.com"/>
    <Text name="passwordLabel" x="16" y="72" width="308" height="16"
          style="dim" text="Password"/>
    <TextField name="password" x="16" y="92" width="308" height="28"
               secure="true"/>

    <Text name="problem" x="16" y="150" width="90" height="16"
          style="warning"/>
    <Button name="back" x="100" y="144" width="96" height="28" text="Back"/>
    <Button name="connect" x="204" y="144" width="120" height="28"
            text="Connect"/>
  </Form>
</UIScript>
"""
// snippet.end
// snippet.hide
let view = UIView(script: try UIScript(data: Data(document.utf8)))
let window = WindowFrame(view: view, title: "Join a Game")
view.focus(named: "address")

func connect(to address: String, password: String) {}

// snippet.show
var isOpen = true
while isOpen, !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 70, y: 50))
    // snippet.events
    for event in window.updateWindow(in: bounds) {
        switch event {
        case let .view(.submittedForm(form: "join", texts: texts)):
            let address = texts["address"] ?? ""
            guard !address.isEmpty else {
                view.setText("No address", named: "problem")
                view.focus(named: "address")
                break
            }
            connect(to: address, password: texts["password"] ?? "")
        case .view(.pressed(control: "back")), .closeRequested:
            isOpen = false
        default:
            break
        }
    }
    // snippet.end

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    window.drawTooltip(in: bounds)
    EndDrawing()
}

CloseWindow()
