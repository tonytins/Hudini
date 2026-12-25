// A window that joins a game, for Asking With Forms.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(480, 320, "Forms")
SetExitKey(.null)
SetTargetFPS(60)

let document = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Documents/join.uix")
let view = UIView(script: try UIScript(contentsOf: document))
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
