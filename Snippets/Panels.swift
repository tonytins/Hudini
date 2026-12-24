// A panel along the bottom that swaps its middle, for Panels, Tabs, and Panes.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 260, "Panels")
SetExitKey(.null)
SetTargetFPS(60)

// snippet.show
// snippet.document
let barDocument = """
<UIScript version="1">
  <Panel width="640" height="96" edge="bottom" style="bar"/>
  <Style name="bar" backgroundColor="panel" borderColor="border"/>

  <Button name="live" x="12" y="14" width="80" height="28" text="Live"/>
  <Button name="build" x="12" y="50" width="80" height="28" text="Build"/>
  <Region name="mode" x="108" y="0" width="520" height="96"/>
</UIScript>
"""
// snippet.end
// snippet.hide
let liveDocument = """
<UIScript version="1">
  <Window width="520" height="96"/>
  <Text name="who" x="8" y="14" width="200" height="20" style="heading"
        text="Maya"/>
  <Text name="hungerLabel" x="8" y="46" width="60" height="16" style="dim"
        text="Hunger"/>
  <ProgressBar name="hunger" x="72" y="48" width="140" height="12"/>
  <Text name="funLabel" x="240" y="46" width="40" height="16" style="dim"
        text="Fun"/>
  <ProgressBar name="fun" x="280" y="48" width="140" height="12"/>
</UIScript>
"""
let buildDocument = """
<UIScript version="1">
  <Window width="520" height="96"/>
  <Grid name="parts" x="8" y="14" width="400" height="28" cellWidth="80"
        cellHeight="28">
    <Button name="wall" text="Wall"/>
    <Button name="door" text="Door"/>
    <Button name="window" text="Window"/>
  </Grid>
</UIScript>
"""

@MainActor func makeView(_ document: String) throws -> UIView {
    UIView(script: try UIScript(data: Data(document.utf8)))
}

let bar = try makeView(barDocument)
let modes = ["live": try makeView(liveDocument), "build": try makeView(buildDocument)]
modes["live"]?.setValue(0.7, named: "hunger")
modes["live"]?.setValue(0.4, named: "fun")
var mode = "live"
bar.setSelected(true, named: mode)

// snippet.show
while !WindowShouldClose() {
    // snippet.update
    let screen = Vector2(
        x: Float(GetScreenWidth()), y: Float(GetScreenHeight())
    )
    bar.setWindowSize(Vector2(x: screen.x, y: bar.windowSize.y))
    guard let origin = bar.panelOrigin(onScreen: screen) else {
        fatalError("The bar's document has to describe a <Panel>.")
    }
    for case let .pressed(control: name) in bar.update(at: origin)
    where modes[name] != nil {
        modes[mode]?.clearFocus()
        bar.setSelected(false, named: mode)
        mode = name
        bar.setSelected(true, named: mode)
    }
    if let room = bar.bounds(named: "mode", at: origin) {
        _ = modes[mode]?.update(at: Vector2(x: room.x, y: room.y))
    }
    // snippet.end

    BeginDrawing()
    ClearBackground(Color(r: 62, g: 104, b: 70, a: 255))
    // snippet.draw
    bar.draw(at: origin) { name, room in
        if name == "mode" {
            modes[mode]?.draw(at: Vector2(x: room.x, y: room.y))
        }
    }
    // snippet.end
    EndDrawing()
}

CloseWindow()
