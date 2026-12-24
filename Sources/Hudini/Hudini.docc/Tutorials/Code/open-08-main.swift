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

while !WindowShouldClose() {
    BeginDrawing()
    drawWorld()
    EndDrawing()
}

CloseWindow()
