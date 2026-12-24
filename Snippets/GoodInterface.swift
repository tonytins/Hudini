// The same window twice, before and after the six rules, for Designing a Good Interface.

import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(680, 300, "Before and After")
SetExitKey(.null)
SetTargetFPS(60)

let before = """
<UIScript version="1">
  <Window width="290" height="196"/>
  <Style name="plain" backgroundColor="panel" textColor="text"/>
  <Text name="net" x="16" y="16" width="258" height="16" text="Net: -$120"/>
  <Text name="taxLabel" x="16" y="44" width="80" height="16" text="Taxes"/>
  <Text name="tax" x="200" y="44" width="74" height="16" text="$840"
        alignment="right"/>
  <Text name="roadsLabel" x="16" y="68" width="80" height="16"
        text="Roads"/>
  <Text name="roads" x="200" y="68" width="74" height="16" text="$960"
        alignment="right"/>
  <Button name="reset" x="16" y="152" width="80" height="28" style="plain"
          text="Reset"/>
  <Button name="help" x="105" y="152" width="80" height="28" style="plain"
          text="Help"/>
  <Button name="done" x="194" y="152" width="80" height="28" style="plain"
          text="Done"/>
</UIScript>
"""
// snippet.after
let after = """
<UIScript version="1">
  <Window width="290" height="196"/>

  <Text name="net" x="16" y="14" width="258" height="20" style="lead"
        text="Losing $120 a month"/>
  <Text name="note" x="16" y="38" width="258" height="16" style="dim"
        text="Roads cost more than taxes bring in"/>
  <Style name="lead" textColor="warning" font="title" fontSize="title"/>

  <Box name="figures" x="12" y="64" width="266" height="66"/>
  <Text name="taxLabel" x="24" y="74" width="80" height="16" style="dim"
        text="Taxes"/>
  <Text name="tax" x="192" y="74" width="74" height="16" style="value"
        text="$840" alignment="right"/>
  <Text name="roadsLabel" x="24" y="102" width="80" height="16" style="dim"
        text="Roads"/>
  <Text name="roads" x="192" y="102" width="74" height="16" style="value"
        text="$960" alignment="right"/>

  <Form name="budget" default="done">
    <Button name="reset" x="12" y="152" width="74" height="28"
            text="Reset"/>
    <Button name="help" x="94" y="152" width="74" height="28" text="Help"/>
    <Button name="done" x="178" y="152" width="100" height="28"
            text="Done"/>
  </Form>
</UIScript>
"""
// snippet.end

let frames = try [before, after].map { document in
    WindowFrame(view: UIView(script: try UIScript(data: Data(document.utf8))), title: "Budget")
}

while !WindowShouldClose() {
    let places = frames.enumerated().map { index, frame in
        frame.place(at: Vector2(x: 30 + Float(index) * 330, y: 36))
    }
    for (frame, bounds) in zip(frames, places) {
        _ = frame.updateWindow(in: bounds)
    }

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    for (frame, bounds) in zip(frames, places) {
        frame.draw(in: bounds)
    }
    EndDrawing()
}

CloseWindow()
