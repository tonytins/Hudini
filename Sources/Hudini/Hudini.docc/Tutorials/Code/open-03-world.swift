import Raylib

/// Draws the sky, the lawn, and the stand.
func drawWorld() {
    ClearBackground(Color(r: 126, g: 176, b: 98, a: 255))
    DrawRectangle(0, 0, 640, 170, Color(r: 150, g: 200, b: 226, a: 255))

    let wood = Color(r: 150, g: 104, b: 64, a: 255)
    DrawRectangle(408, 130, 8, 190, wood)
    DrawRectangle(584, 130, 8, 190, wood)
    DrawRectangle(396, 230, 208, 90, wood)

    let yellow = Color(r: 244, g: 206, b: 84, a: 255)
    let white = Color(r: 250, g: 246, b: 232, a: 255)
    for stripe in 0..<8 {
        let color = stripe.isMultiple(of: 2) ? yellow : white
        DrawRectangle(388 + stripe * 28, 100, 28, 44, color)
    }
}
