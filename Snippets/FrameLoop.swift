// A game with a window over its world, for How a Frame Works.

// snippet.hide
import Foundation
import Hudini
import Raylib

let document = """
<UIScript version="1">
  <Window width="220" height="86"/>
  <Text name="about" x="16" y="14" width="188" height="18"
        text="Click the world to plant."/>
  <Button name="clear" x="16" y="42" width="100" height="28" text="Clear"/>
</UIScript>
"""

SetConfigFlags(.msaa4xHint)
InitWindow(640, 400, "A Frame")
SetExitKey(.null)
SetTargetFPS(60)

let garden = WindowFrame(view: UIView(script: try UIScript(data: Data(document.utf8))), title: "Garden")
let windows = WindowManager()
var plants: [Vector2] = []
windows.open(garden, at: Vector2(x: 40, y: 40)) { event in
    if event == .view(.pressed(control: "clear")) {
        plants = []
    }
}

// snippet.show
// snippet.loop
while !WindowShouldClose() {
    // 1. The interface reads the input, and its handlers run.
    let pointer = GetMousePosition()
    let isOverWindow = windows.contains(pointer)
    windows.update()

    // 2. The world gets what the interface left.
    if IsMouseButtonPressed(.left), !isOverWindow, !windows.hasModal {
        plants.append(pointer)
    }

    // 3. Everything draws, from the back to the front.
    BeginDrawing()
    ClearBackground(Color(r: 62, g: 104, b: 70, a: 255))
    for plant in plants {
        DrawCircleV(plant, 8, Color(r: 240, g: 190, b: 90, a: 255))
    }
    windows.draw()
    windows.drawTooltip()
    EndDrawing()
}
// snippet.end
CloseWindow()
