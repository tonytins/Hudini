// Two windows and a question, for Managing Windows.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 420, "Windows")
SetExitKey(.null)
SetTargetFPS(60)

let budgetDocument = """
<UIScript version="1">
  <Window width="280" height="150"/>
  <Text name="total" x="16" y="16" width="248" height="20" style="heading"
        text="+$35 a month"/>
  <Text name="about" x="16" y="44" width="248" height="16" style="dim"
        text="Taxes $84, upkeep $49"/>
  <Button name="reset" x="16" y="106" width="90" height="28" text="Reset"/>
</UIScript>
"""
let questionDocument = """
<UIScript version="1">
  <Window width="240" height="96"/>
  <Text name="words" x="16" y="16" width="208" height="16"
        text="Put every tax back to 7%?"/>
  <Form name="question" default="keep" cancel="keep">
    <Button name="reset" x="16" y="52" width="100" height="28"
            text="Put back"/>
    <Button name="keep" x="124" y="52" width="100" height="28" text="Keep"/>
  </Form>
</UIScript>
"""
let newsDocument = """
<UIScript version="1">
  <Window width="240" height="110"/>
  <Text name="headline" x="16" y="16" width="208" height="20"
        style="heading" text="Bridge opens"/>
  <Text name="story" x="16" y="44" width="208" height="50" overflow="wrap"
        text="Pigeons were the first across, and gave it a warm review."/>
</UIScript>
"""

@MainActor func makeWindow(_ document: String, title: String) throws -> WindowFrame {
    WindowFrame(view: UIView(script: try UIScript(data: Data(document.utf8))), title: title)
}

let budget = try makeWindow(budgetDocument, title: "Budget")
let question = try makeWindow(questionDocument, title: "Reset the Budget")
let news = try makeWindow(newsDocument, title: "The News")

// snippet.show
// snippet.open
let windows = WindowManager()

windows.open(news, at: Vector2(x: 40, y: 50)) { event in
    if event == .closeRequested {
        windows.close(news)
    }
}
windows.open(budget, at: Vector2(x: 220, y: 110)) { event in
    switch event {
    case .view(.pressed(control: "reset")):
        askToReset()
    case .closeRequested:
        windows.close(budget)
    default:
        break
    }
}
// snippet.sheet
@MainActor func askToReset() {
    windows.open(question, over: budget) { event in
        switch event {
        case .view(.pressed(control: "reset")):
            print("Every tax is 7% again.")
            windows.close(question)
        case .view(.pressed(control: "keep")), .closeRequested:
            windows.close(question)
        default:
            break
        }
    }
}
// snippet.end

while !WindowShouldClose() {
    // snippet.area
    let width = Float(GetScreenWidth())
    let height = Float(GetScreenHeight())
    // A menu bar of 24 pixels along the top, and a status bar of 30 below.
    windows.workArea = Rectangle(x: 0, y: 24, width: width, height: height - 54)
    // snippet.end
    windows.update()

    BeginDrawing()
    ClearBackground(Color(r: 62, g: 104, b: 70, a: 255))
    windows.draw()
    windows.drawTooltip()
    EndDrawing()
}

CloseWindow()
