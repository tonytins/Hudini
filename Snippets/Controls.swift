// A window with most of the controls, for Using Controls.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(520, 440, "Controls")
SetExitKey(.null)
SetTargetFPS(60)

// snippet.show
// snippet.document
let document = """
<UIScript version="1">
  <Window width="360" height="316"/>

  <Text name="title" x="16" y="14" width="328" height="20" style="heading"
        text="New game"/>

  <Text name="nameLabel" x="16" y="50" width="90" height="16" style="dim"
        text="Town"/>
  <TextField name="town" x="112" y="44" width="232" height="28"
             placeholder="Name your town"/>

  <Text name="levelLabel" x="16" y="88" width="90" height="16" style="dim"
        text="Difficulty"/>
  <Popup name="level" x="112" y="82" width="232" height="28"
         placeholder="Choose one"/>

  <Text name="fundsLabel" x="16" y="126" width="90" height="16" style="dim"
        text="Funds"/>
  <Slider name="funds" x="112" y="126" width="150" height="16"
          minValue="5000" maxValue="50000" step="5000"/>
  <Text name="fundsValue" x="274" y="126" width="70" height="16"
        style="value" alignment="right"/>

  <Checkbox name="disasters" x="112" y="152" width="232" height="24"
            text="Disasters"/>

  <Text name="mapLabel" x="16" y="190" width="90" height="16" style="dim"
        text="Map"/>
  <List name="maps" x="112" y="186" width="232" height="76"
        selectable="true"/>

  <Button name="start" x="244" y="274" width="100" height="28"
          style="primary" text="Start"/>
</UIScript>
"""
// snippet.setup
let view = UIView(script: try UIScript(data: Data(document.utf8)))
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
