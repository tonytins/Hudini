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
while isOpen, !WindowShouldClose() {
    let bounds = standWindow.place(at: Vector2(x: 32, y: 40))
    for event in standWindow.updateWindow(in: bounds) {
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

    untilCustomer -= Double(GetFrameTime())
    if untilCustomer <= 0 {
        stand.serve()
        untilCustomer = stand.wait
    }
    showStand()

    BeginDrawing()
    drawWorld(cups: stand.cups)
    standWindow.draw(in: bounds)
    standWindow.drawTooltip(in: bounds)
    EndDrawing()
}

CloseWindow()
