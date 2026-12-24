// One window in a light and a dark look, for Themes and Appearances.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 240, "Themes")
SetExitKey(.null)
SetTargetFPS(60)

// snippet.show
// snippet.code
// Hudini's dark look with a green accent.
let green = InterfaceTheme(accent: Color(r: 120, g: 200, b: 140, a: 255))
// snippet.end
// snippet.hide

// snippet.show
// snippet.appearance
let appearance = try Appearance(data: Data("""
<Appearance version="1">
  <Theme accent="#7A3E9D" cornerRadius="4"/>
  <Theme mode="light" panel="#F4EEF8" inputBackground="#FFFFFF"
         border="#B9A6C8" text="#2A1836"
         secondaryText="#5E4A6C" titleBar="#E2D3EC"/>
  <Theme mode="dark" accent="#C79AE0" panel="#2A2031"
         inputBackground="#1C1521" border="#574463" text="#F1E8F6"
         secondaryText="#BBA8C7" titleBar="#3B2D45"/>

  <Style name="price" textColor="accent" font="title" fontSize="title"/>
</Appearance>
""".utf8))

@MainActor func theme(isDark: Bool) -> InterfaceTheme {
    InterfaceTheme.standard.withAppearance(
        appearance, mode: isDark ? .dark : .light,
        loadFont: { _ in nil } // It names no fonts.
    )
}
// snippet.end
// snippet.hide
let document = """
<UIScript version="1">
  <Window width="260" height="130"/>
  <Text name="flavor" x="16" y="14" width="228" height="20" style="price"
        text="$3 a scoop"/>
  <Text name="about" x="16" y="42" width="228" height="16" style="dim"
        text="Blackcurrant, today only"/>
  <Form name="order" default="buy">
    <Button name="taste" x="16" y="86" width="90" height="28" text="Taste"/>
    <Button name="buy" x="144" y="86" width="100" height="28" text="Buy"/>
  </Form>
</UIScript>
"""
let frames = try [false, true].map { isDark in
    let script = try UIScript(data: Data(document.utf8), appearance: appearance)
    return WindowFrame(view: UIView(script: script, theme: theme(isDark: isDark)), title: "Ice Cream")
}

// snippet.show
// snippet.change
@MainActor func use(_ theme: InterfaceTheme, for window: WindowFrame) {
    window.theme = theme // The title bar and frame.
    window.view?.theme = theme // Everything inside.
}
// snippet.end

while !WindowShouldClose() {
    let places = frames.enumerated().map { index, frame in
        frame.place(at: Vector2(x: 40 + Float(index) * 300, y: 36))
    }
    for (frame, bounds) in zip(frames, places) {
        _ = frame.updateWindow(in: bounds)
    }

    BeginDrawing()
    ClearBackground(Color(r: 96, g: 110, b: 126, a: 255))
    for (frame, bounds) in zip(frames, places) {
        frame.draw(in: bounds)
    }
    EndDrawing()
}

CloseWindow()
