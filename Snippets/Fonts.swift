// Loading fonts once and sharing them, for Using Fonts.

// snippet.hide
import Foundation
import Hudini
import Raylib

InitWindow(480, 300, "Fonts")

let resources = URL(fileURLWithPath: "Resources")
let appearance = try Appearance(data: Data("""
<Appearance version="1">
  <Font name="text" path="fonts/Rounded.ttf" size="32"/>
  <Fonts default="text"/>
</Appearance>
""".utf8))
let script = try UIScript(data: Data("""
<UIScript version="1">
  <Window width="200" height="80"/>
  <Text name="hello" x="12" y="12" width="176" height="16" text="Hello"/>
</UIScript>
""".utf8), appearance: appearance)

// snippet.show
// snippet.store
/// Loads each font once, since the theme and every view ask for the same.
@MainActor final class FontStore {
    private var fonts: [UIScript.FontResource: Font] = [:]

    func load(_ resource: UIScript.FontResource) -> Font? {
        if let font = fonts[resource] {
            return font
        }
        let path = resources.appendingPathComponent(resource.path).path
        var font = LoadFontEx(path, resource.size, nil, 0)
        guard IsFontValid(font) else {
            // Text draws in the theme's font, and the view lists this one.
            return nil
        }
        // Keeps thin strokes when text is smaller than the font was made.
        GenTextureMipmaps(&font.texture)
        SetTextureFilter(font.texture, .trilinear)
        fonts[resource] = font
        return font
    }

    func unloadAll() {
        fonts.values.forEach(UnloadFont)
        fonts = [:]
    }
}
// snippet.use
let fonts = FontStore()
let theme = InterfaceTheme.standard.withFonts(
    from: appearance, loadFont: fonts.load
)
let view = UIView(script: script, theme: theme, loadFont: fonts.load)
// snippet.end

while !WindowShouldClose() {
    BeginDrawing()
    ClearBackground(theme.panel)
    view.draw(at: Vector2(x: 40, y: 40))
    EndDrawing()
}

// snippet.unload
fonts.unloadAll()
CloseWindow()
// snippet.end
