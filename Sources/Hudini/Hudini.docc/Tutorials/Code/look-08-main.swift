import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 400, "Lemonade Stand")
SetExitKey(.null)
SetTargetFPS(60)

/// Finds a file in the Windows folder.
func file(_ name: String, _ kind: String) -> URL {
    guard let url = Bundle.module.url(
        forResource: name, withExtension: kind, subdirectory: "Windows"
    ) else {
        fatalError("Windows/\(name).\(kind) is missing.")
    }
    return url
}

let look = try Appearance(contentsOf: file("look", "xml"))
let daylight = InterfaceTheme.standardLight.withAppearance(
    look, mode: .light, loadFont: { _ in nil }
)
let dusk = InterfaceTheme.standard.withAppearance(
    look, mode: .dark, loadFont: { _ in nil }
)

/// Makes a window's view, in the stand's look.
func makeView(_ name: String) throws -> UIView {
    let document = file(name, "uix")
    let script = try UIScript(contentsOf: document, appearance: look)
    return UIView(script: script, theme: daylight)
}

let standView = try makeView("stand")
let standWindow = WindowFrame(view: standView, title: "Lemonade Stand")
let bookView = try makeView("book")
let bookWindow = WindowFrame(view: bookView, title: "The Book")
let questionView = try makeView("question")
let questionWindow = WindowFrame(view: questionView, title: "Closing Time")

var stand = Stand()
standView.setValue(Float(stand.price), named: "price")

/// Writes a line at the end of the book.
func note(_ line: String) {
    bookView.list(named: "lines")?.items.append(line)
}
note("Opened with \(dollars(stand.money))")

/// Puts the stand's numbers in its window.
func showStand() {
    let money = dollars(stand.money)
    standView.setText(money, named: "money")
    questionView.setText("You have \(money) in the till.", named: "made")
    standView.setText("Cups left: \(stand.cups)", named: "cups")
    standView.setText(dollars(stand.price), named: "priceValue")

    standView.setDisabled(!stand.canSqueeze, named: "squeeze")
    let cost = dollars(Stand.batchCost)
    standView.setText(
        stand.canSqueeze
            ? "\(Stand.batch) more cups for \(cost)"
            : "You need \(cost) for lemons",
        named: "cost"
    )
}

var untilCustomer = stand.wait
var isOpen = true
var isEvening = false

/// Changes every window's look, open or not.
func followTheSun() {
    let theme = isEvening ? dusk : daylight
    for window in [standWindow, bookWindow, questionWindow] {
        window.theme = theme
        window.view?.theme = theme
    }
}

let windows = WindowManager()

/// Opens the book, or brings it forward when it's already open.
func openBook() {
    guard !windows.isOpen(bookWindow) else {
        windows.bringToFront(bookWindow)
        return
    }
    windows.open(bookWindow, at: Vector2(x: 340, y: 150)) { event in
        if event == .closeRequested {
            windows.close(bookWindow)
        }
    }
}

/// Asks before the day ends, since closing loses it.
func askToClose() {
    windows.open(questionWindow, over: standWindow) { event in
        switch event {
        case .view(.pressed(control: "close")):
            isOpen = false
        case .view(.pressed(control: "keep")), .closeRequested:
            windows.close(questionWindow)
        default:
            break
        }
    }
}

windows.open(standWindow, at: Vector2(x: 32, y: 40)) { event in
    switch event {
    case .view(.pressed(control: "squeeze")):
        stand.squeeze()
        note("Bought lemons for \(dollars(Stand.batchCost))")
    case .view(.pressed(control: "book")):
        openBook()
    case let .view(.toggled(control: "evening", isOn: isOn)):
        isEvening = isOn
        followTheSun()
    case let .view(.changed(control: "price", value: value)):
        stand.price = Int(value)
    case .closeRequested:
        askToClose()
    default:
        break
    }
}

while isOpen, !WindowShouldClose() {
    windows.update()

    untilCustomer -= Double(GetFrameTime())
    if untilCustomer <= 0 {
        if stand.serve() {
            note("Sold a cup for \(dollars(stand.price))")
        }
        untilCustomer = stand.wait
    }
    showStand()

    BeginDrawing()
    drawWorld(cups: stand.cups, isEvening: isEvening)
    windows.draw()
    windows.drawTooltip()
    EndDrawing()
}

CloseWindow()
