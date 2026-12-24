// A letter that's as tall as its words, for Laying Things Out.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(500, 340, "Layout")
SetExitKey(.null)
SetTargetFPS(60)

// snippet.show
// snippet.document
let document = """
<UIScript version="1">
  <Window width="340" height="200"/>

  <Box name="paper" around="letter" padding="12"/>
  <VStack name="page" x="24" y="24" width="292" spacing="24">
    <VStack name="letter" spacing="8">
      <Text name="subject" style="heading"/>
      <Text name="words" overflow="wrap"/>
      <Text name="from" style="dim"/>
    </VStack>
    <HStack name="answers">
      <Button name="later" width="80" height="28" text="Later"/>
      <HStack name="gap"/>
      <Button name="agree" width="100" height="28" style="primary"
              text="Agree"/>
    </HStack>
  </VStack>
</UIScript>
"""
// snippet.end
// snippet.hide
let view = UIView(script: try UIScript(data: Data(document.utf8)))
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
