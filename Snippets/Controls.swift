// A window with most of the controls, for Using Controls.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(520, 440, "Controls")
SetExitKey(.null)
SetTargetFPS(60)

let document = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Documents/new-game.uix")

// snippet.show
// snippet.setup
let view = UIView(script: try UIScript(contentsOf: document))
view.setRows([
    PopupRow(name: "easy", title: "Easy", detail: "Forgiving loans"),
    PopupRow(name: "normal", title: "Normal"),
    PopupRow(name: "hard", title: "Hard", detail: "Finish a town first",
             isDisabled: true),
], named: "level")
view.setPicked("normal", named: "level")
view.setSelected(true, named: "disasters")
view.list(named: "maps")?.items = ["Two Rivers", "Long Island", "The Flats"]
view.setDisabled(true, named: "start")
// snippet.end
// snippet.hide
view.setValue(20000, named: "funds")
let window = WindowFrame(view: view, title: "Bridgeport")
window.showsCloseButton = false

func startGame(on map: Int?) {}

// snippet.show
while !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 80, y: 40))
    // snippet.events
    for case let .view(event) in window.updateWindow(in: bounds) {
        switch event {
        case .changed(control: "funds", value: _):
            break // The text below follows the slider every frame.
        case let .toggled(control: "disasters", isOn: isOn):
            print(isOn ? "Brace yourself." : "Peace and quiet.")
        case let .selected(control: "level", index: _, item: level):
            print("Playing on \(level ?? "nothing")")
        case .selected(control: "maps", index: _, item: _):
            view.setDisabled(false, named: "start")
        case .pressed(control: "start"):
            startGame(on: view.list(named: "maps")?.selectedIndex)
        default:
            break
        }
    }
    let funds = Int(view.value(named: "funds") ?? 0)
    view.setText("$\(funds)", named: "fundsValue")
    // snippet.end

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    window.drawPopup(in: bounds)
    window.drawTooltip(in: bounds)
    EndDrawing()
}

CloseWindow()
