// Two drawers over an orchard, for Adding a Drawer.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags([.msaa4xHint, .windowResizable])
InitWindow(640, 400, "Drawers")
SetExitKey(.null)
SetTargetFPS(60)

let documents = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Documents")

@MainActor func makeFrame(_ file: String) throws -> WindowFrame {
    let script = try UIScript(contentsOf: documents.appendingPathComponent(file))
    return WindowFrame(view: UIView(script: script))
}

var trees: [Vector2] = []

@MainActor func drawOrchard() {
    ClearBackground(Color(r: 92, g: 128, b: 74, a: 255))
    for row in 0..<12 {
        DrawRectangle(0, row * 80, GetScreenWidth(), 40, Color(r: 98, g: 136, b: 80, a: 255))
    }
    for tree in trees {
        DrawCircleV(tree, 15, Color(r: 44, g: 92, b: 52, a: 255))
        DrawCircleV(Vector2(x: tree.x + 5, y: tree.y - 2), 3, Color(r: 206, g: 62, b: 52, a: 255))
        DrawCircleV(Vector2(x: tree.x - 6, y: tree.y + 4), 3, Color(r: 206, g: 62, b: 52, a: 255))
    }
}

// snippet.show
// snippet.open
let windows = WindowManager()
let goals = try makeFrame("goals.uix")
let pickers = try makeFrame("pickers.uix")
pickers.view?.list(named: "pickers")?.items = ["Agnes", "Bram", "Odette"]

@MainActor func showDrawer(_ frame: WindowFrame) {
    windows.openDrawer(frame) { event in
        switch event {
        case .closeRequested:
            windows.closeDrawer()
        case let .view(.selected(control: _, index: row, item: _)):
            print("Picker \(row) waves")
        default:
            break
        }
    }
}
// snippet.count
@MainActor func countTrees() {
    for (name, wanted) in [("shade", 5), ("cider", 20)] {
        let grown = min(trees.count, wanted)
        let count = "\(grown) of \(wanted) trees"
        goals.view?.setText(count, named: name + "Count")
        goals.view?.setValue(Float(grown), named: name + "Bar")
    }
}
// snippet.aside
/// The left edge of what the drawer leaves of the screen.
@MainActor func clearLeft() -> Float {
    guard let covered = windows.drawerBounds, covered.x <= 0 else {
        return 0
    }
    return covered.x + covered.width
}
// snippet.end

while !WindowShouldClose() {
    // snippet.loop
    // Asked first, since a click can change what's showing.
    let pointer = GetMousePosition()
    let isInterfaces = windows.contains(pointer) || windows.hasModal
    windows.update()

    if IsMouseButtonPressed(MouseButton.left), !isInterfaces {
        trees.append(pointer)
        countTrees()
    }
    // snippet.keys
    if IsKeyPressed(KeyboardKey.g) { showDrawer(goals) }
    if IsKeyPressed(KeyboardKey.p) { showDrawer(pickers) }
    if IsKeyPressed(KeyboardKey.escape), !windows.tookInput {
        // Your game's Escape, such as a pause menu.
        windows.closeDrawer()
    }
    // snippet.draw
    BeginDrawing()
    drawOrchard()
    let hint = "Click to plant. G: goals. P: pickers."
    DrawText(hint, Int(clearLeft()) + 30, 374, 10, .white)
    windows.draw()
    windows.drawTooltip()
    EndDrawing()
    // snippet.end
}

CloseWindow()
