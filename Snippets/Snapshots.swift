// Checking what a window shows without reading pixels, for Testing With Snapshots.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.windowHidden)
InitWindow(480, 300, "Snapshots")

let document = """
<UIScript version="1">
  <Window width="200" height="90"/>
  <Text name="total" x="12" y="12" width="176" height="16" text="$0"/>
  <Button name="sell" x="12" y="44" width="90" height="28" text="Sell"/>
</UIScript>
"""
let windows = WindowManager()
let view = UIView(script: try UIScript(data: Data(document.utf8)))
windows.open(WindowFrame(view: view, title: "Lemonade"), at: Vector2(x: 40, y: 40))
view.setDisabled(true, named: "sell")

// snippet.show
// snippet.describe
for window in windows.snapshot() {
    print("\(window.title)\(window.isFront ? ", in front" : "")")
    for control in window.controls where control.isShown {
        let place = control.visibleBounds
        print("  \(control.kind) \(control.name): \(control.text ?? "")",
              "at \(Int(place.x)), \(Int(place.y))",
              control.isDisabled ? "(disabled)" : "")
    }
}
// snippet.end
CloseWindow()
