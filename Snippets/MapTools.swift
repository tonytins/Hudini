// A map with tools and questions made in code, for the parts that work without a document.

// snippet.hide
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(560, 360, "Map Tools")
SetExitKey(.null)
SetTargetFPS(60)

let theme = InterfaceTheme.standard
let worldSize = Vector2(x: 1200, y: 900)
var trees: [Vector2] = []
var flowers: [Vector2] = []

// snippet.show
// snippet.setup
let camera = ViewportCamera()
camera.center(on: worldSize / 2)

let tools = ["Tree", "Flower", "Clear"]
var tool = 0
let confirm = ConfirmPanel(theme: theme)
let notice = NoticePanel(theme: theme)
// snippet.end
// snippet.hide

@MainActor func plant(at point: Vector2) {
    tool == 0 ? trees.append(point) : flowers.append(point)
}

// snippet.show
// snippet.ask
@MainActor func askToClear() {
    confirm.show(
        title: "Clear the Map",
        message: "Pull up everything you've planted?",
        confirmTitle: "Clear", cancelTitle: "Keep",
        defaultAnswer: .cancelled
    )
}
// snippet.end
// snippet.hide

for step in 0..<12 {
    let point = Vector2(x: 400 + Float(step * 97 % 410), y: 310 + Float(step * 61 % 270))
    step.isMultiple(of: 3) ? flowers.append(point) : trees.append(point)
}

// snippet.show
while !WindowShouldClose() {
    let screen = Rectangle(
        x: 0, y: 0, width: Float(GetScreenWidth()), height: Float(GetScreenHeight())
    )
    let pointer = GetMousePosition()
    let isPressed = IsMouseButtonPressed(.left)
    let wasAsking = confirm.isOpen || notice.isOpen

    // snippet.confirm
    if confirm.update() == .confirmed {
        trees = []
        flowers = []
        notice.show(title: "All Clear", message: "The map is empty.")
    }
    // snippet.end
    if wasAsking {
        _ = notice.update()
    }

    // snippet.camera
    camera.resize(to: Vector2(x: screen.width, y: screen.height))
    if !wasAsking {
        camera.zoom(at: pointer, by: GetMouseWheelMove())
        if IsMouseButtonDown(.right) {
            camera.pan(by: GetMouseDelta() / -camera.zoom)
        }
    }
    camera.constrain(to: worldSize)
    // snippet.end

    // snippet.tools
    let toolbar = IconToolbar.bounds(itemCount: tools.count, in: screen)
    if isPressed, !wasAsking {
        if let index = IconToolbar.buttonIndex(
            at: pointer, itemCount: tools.count, in: screen
        ) {
            if tools[index] == "Clear" {
                askToClear()
            } else {
                tool = index
            }
        } else if !CheckCollisionPointRec(pointer, toolbar) {
            plant(at: camera.worldPoint(forScreenPoint: pointer))
        }
    }
    // snippet.end

    BeginDrawing()
    ClearBackground(Color(r: 40, g: 52, b: 44, a: 255))
    // snippet.world
    BeginMode2D(camera.raylibCamera)
    DrawRectangleV(.zero, worldSize, Color(r: 104, g: 148, b: 92, a: 255))
    for tree in trees {
        DrawCircleV(tree, 16, Color(r: 44, g: 92, b: 58, a: 255))
    }
    for flower in flowers {
        DrawCircleV(flower, 6, Color(r: 240, g: 190, b: 90, a: 255))
    }
    EndMode2D()
    // snippet.end
    // snippet.draw
    IconToolbar.draw(
        itemCount: tools.count, selectedIndex: tool,
        mousePosition: pointer, in: screen, theme: theme
    ) { index, bounds, color in
        let center = Vector2(x: bounds.x + 21, y: bounds.y + 21)
        switch tools[index] {
        case "Tree": DrawCircleV(center, 12, color)
        case "Flower": DrawCircleV(center, 5, color)
        default: DrawRing(center, 8, 11, 0, 360, 32, color)
        }
    }
    // snippet.end
    confirm.draw()
    notice.draw()
    EndDrawing()
}

CloseWindow()
