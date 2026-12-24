// Faces and pictures the game draws, for Drawing Your Own Parts.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(460, 300, "Drawing")
SetExitKey(.null)
SetTargetFPS(60)

let theme = InterfaceTheme.standard

// snippet.show
// snippet.document
let document = """
<UIScript version="1">
  <Window width="300" height="170"/>

  <Region name="preview" x="16" y="16" width="120" height="138"/>
  <Text name="label" x="152" y="16" width="132" height="16" style="heading"
        text="Paint"/>
  <Grid name="colors" x="152" y="46" width="132" height="108" cellWidth="60"
        cellHeight="48" spacing="12">
    <Button name="brick"/>
    <Button name="moss"/>
    <Button name="sky"/>
    <Button name="sand"/>
  </Grid>
</UIScript>
"""
// snippet.setup
let paints = [
    "brick": Color(r: 178, g: 84, b: 68, a: 255),
    "moss": Color(r: 104, g: 140, b: 84, a: 255),
    "sky": Color(r: 92, g: 150, b: 200, a: 255),
    "sand": Color(r: 214, g: 190, b: 140, a: 255),
]
var chosen = "moss"

let script = try UIScript(data: Data(document.utf8))
let view = UIView(script: script, theme: theme)
view.drawButton = { name, bounds, state in
    guard let paint = paints[name] else {
        return false // Not one of ours, so the view draws it as usual.
    }
    theme.fillRectangle(bounds, paint)
    let isChosen = state == .pressed
    theme.outlineRectangle(
        bounds,
        isChosen ? theme.accent : theme.border,
        thickness: isChosen ? 3 : 1
    )
    return true
}
view.setSelected(true, named: chosen)

let window = WindowFrame(view: view, title: "House Painter")
window.drawRegion = { name, bounds in
    guard name == "preview", let paint = paints[chosen] else {
        return
    }
    theme.fillRectangle(bounds, theme.inputBackground)
    let wall = Rectangle(
        x: bounds.x + 24, y: bounds.y + 62, width: 72, height: 58
    )
    DrawTriangle(
        Vector2(x: wall.x + 36, y: wall.y - 36),
        Vector2(x: wall.x - 8, y: wall.y),
        Vector2(x: wall.x + 80, y: wall.y),
        theme.secondaryText
    )
    DrawRectangleRec(wall, paint)
}
// snippet.end

while !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 80, y: 44))
    for case let .view(.pressed(control: name)) in window.updateWindow(in: bounds) where paints[name] != nil {
        view.setSelected(false, named: chosen)
        chosen = name
        view.setSelected(true, named: chosen)
    }

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    EndDrawing()
}

CloseWindow()
