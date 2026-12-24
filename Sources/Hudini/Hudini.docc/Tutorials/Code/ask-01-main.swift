import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 400, "Lemonade Stand")
SetExitKey(.null)
SetTargetFPS(60)

/// Reads a window's document from the Windows folder.
func readScript(_ name: String) throws -> UIScript {
    guard let url = Bundle.module.url(
        forResource: name, withExtension: "uix", subdirectory: "Windows"
    ) else {
        fatalError("Windows/\(name).uix is missing.")
    }
    return try UIScript(contentsOf: url)
}

let standView = UIView(script: try readScript("stand"))
let standWindow = WindowFrame(view: standView, title: "Lemonade Stand")

var stand = Stand()
standView.setValue(Float(stand.price), named: "price")

/// Puts the stand's numbers in its window.
func showStand() {
    standView.setText(dollars(stand.money), named: "money")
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

let windows = WindowManager()
windows.open(standWindow, at: Vector2(x: 32, y: 40)) { event in
    switch event {
    case .view(.pressed(control: "squeeze")):
        stand.squeeze()
    case let .view(.changed(control: "price", value: value)):
        stand.price = Int(value)
    case .closeRequested:
        isOpen = false
    default:
        break
    }
}

while isOpen, !WindowShouldClose() {
    windows.update()

    untilCustomer -= Double(GetFrameTime())
    if untilCustomer <= 0 {
        stand.serve()
        untilCustomer = stand.wait
    }
    showStand()

    BeginDrawing()
    drawWorld(cups: stand.cups)
    windows.draw()
    windows.drawTooltip()
    EndDrawing()
}

CloseWindow()
