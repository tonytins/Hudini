// A form built without a document, for Which Parts to Use.

// snippet.hide
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(460, 300, "In Code")
SetExitKey(.null)
SetTargetFPS(60)

// snippet.show
// snippet.setup
let theme = InterfaceTheme.standard
let window = WindowFrame(title: "Players", theme: theme)
let names = ["Maya", "Jordan", ""].map { name in
    TextField(
        text: name, maximumLength: 24,
        theme: theme, placeholder: "Empty seat"
    )
}
let layout = FormLayout(
    fields: names.enumerated().map { index, field in
        .init(label: "Player \(index + 1)", control: field)
    },
    theme: theme
)
// snippet.end

while !WindowShouldClose() {
    // snippet.frame
    let size = Vector2(x: 300, y: 224)
    let bounds = window.place(size: size, at: Vector2(x: 80, y: 36))
    layout.layout(in: WindowFrame.content(in: bounds))
    _ = window.followPointer(in: bounds)
    for field in names {
        _ = field.update()
    }

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    layout.drawLabels()
    for field in names {
        field.draw()
    }
    EndDrawing()
    // snippet.end
}

CloseWindow()
