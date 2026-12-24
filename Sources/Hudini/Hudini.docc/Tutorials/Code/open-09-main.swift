import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 400, "Lemonade Stand")
SetExitKey(.null)
SetTargetFPS(60)

/// Reads a window's document from the Windows folder.
func readScript(_ name: String) throws -> UIScript {
    guard let url = Bundle.module.url(
        forResource: name, withExtension: "uix", subdirectory: "Windows"
    ) else {
        fatalError("Windows/\(name).uix is missing.")
    }
    return try UIScript(contentsOf: url)
}

let standView = UIView(script: try readScript("stand"))
let standWindow = WindowFrame(view: standView, title: "Lemonade Stand")

var isOpen = true
while isOpen, !WindowShouldClose() {
    let bounds = standWindow.place(at: Vector2(x: 32, y: 40))
    for event in standWindow.updateWindow(in: bounds) {
        if event == .closeRequested {
            isOpen = false
        }
    }

    BeginDrawing()
    drawWorld()
    standWindow.draw(in: bounds)
    standWindow.drawTooltip(in: bounds)
    EndDrawing()
}

CloseWindow()
