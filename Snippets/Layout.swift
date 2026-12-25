// A letter that's as tall as its words, for Laying Things Out.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(500, 340, "Layout")
SetExitKey(.null)
SetTargetFPS(60)

let document = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Documents/letter.uix")
let view = UIView(script: try UIScript(contentsOf: document))
let window = WindowFrame(view: view, title: "A Letter")

// snippet.show
// snippet.fit
view.setText("About the bridge", named: "subject")
let words = "The old bridge sways when the bus goes over it. "
    + "Could we have a new one before winter? "
    + "We'd settle for a coat of paint and a firm handshake."
view.setText(words, named: "words")
view.setText("The people of Elm Street", named: "from")
let height = min(view.fittingHeight(margin: 12), 400)
view.setWindowSize(Vector2(x: view.windowSize.x, y: height))
// snippet.end

while !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 80, y: 50))
    _ = window.updateWindow(in: bounds)

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    EndDrawing()
}

CloseWindow()
