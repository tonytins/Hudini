// An interface that grows and a world that doesn't, for Making Text Larger.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 360, "Larger Text")
SetExitKey(.null)
SetTargetFPS(60)

let document = """
<UIScript version="1">
  <Window width="260" height="120"/>
  <Text name="title" x="16" y="14" width="228" height="20" style="heading"
        text="Bridgeport"/>
  <Text name="people" x="16" y="42" width="228" height="16" style="dim"
        text="400 people, and a very good dog"/>
  <Button name="visit" x="144" y="76" width="100" height="28" text="Visit"/>
</UIScript>
"""
let view = UIView(script: try UIScript(data: Data(document.utf8)))
let windows = WindowManager()
windows.open(WindowFrame(view: view, title: "Town"), at: Vector2(x: 20, y: 20))

@MainActor func drawWorld() {
    ClearBackground(Color(r: 62, g: 104, b: 70, a: 255))
    DrawRectangle(0, 300, 640, 24, Color(r: 70, g: 72, b: 78, a: 255))
    DrawRectangle(520, 250, 60, 50, Color(r: 222, g: 205, b: 160, a: 255))
}

// snippet.show
// snippet.sizes
let sizes: [Float] = [1, 1.25, 1.5, 2]
var picked: Float = 1

/// The size the player picked, or the largest below it that fits.
@MainActor func usedScale() -> InterfaceScale {
    // The least room this interface can do with.
    let needed = Vector2(x: 300, y: 170)
    let fitting = sizes.map(InterfaceScale.init).filter { size in
        size.factor <= picked && size.fits(needed)
    }
    return fitting.last ?? .normal
}
// snippet.end

while !WindowShouldClose() {
    // The keys 1 to 4 pick a size.
    for (index, size) in sizes.enumerated() where IsKeyPressed(KeyboardKey(rawValue: 49 + UInt32(index)) ?? .null) {
        picked = size
    }
    // snippet.frame
    let scale = usedScale()
    let screen = scale.screenSize
    windows.workArea = Rectangle(x: 0, y: 0, width: screen.x, height: screen.y)
    _ = scale.apply { windows.update() }

    BeginDrawing()
    drawWorld()
    scale.apply {
        windows.draw()
        windows.drawTooltip()
    }
    EndDrawing()
    // snippet.end
}

CloseWindow()
