import Raylib

/// Draws the sky, the lawn, and the stand, with its cups on the counter.
func drawWorld(cups: Int = 0, isEvening: Bool = false) {
    let grass = isEvening
        ? Color(r: 48, g: 74, b: 62, a: 255)
        : Color(r: 126, g: 176, b: 98, a: 255)
    let sky = isEvening
        ? Color(r: 44, g: 48, b: 84, a: 255)
        : Color(r: 150, g: 200, b: 226, a: 255)
    ClearBackground(grass)
    DrawRectangle(0, 0, 640, 170, sky)

    let wood = Color(r: 150, g: 104, b: 64, a: 255)
    DrawRectangle(408, 130, 8, 190, wood)
    DrawRectangle(584, 130, 8, 190, wood)
    DrawRectangle(396, 230, 208, 90, wood)

    // The counter has room for nine.
    for cup in 0..<min(cups, 9) {
        let glass = Color(r: 250, g: 226, b: 120, a: 255)
        DrawRectangle(404 + cup * 22, 212, 12, 18, glass)
    }

    let yellow = Color(r: 244, g: 206, b: 84, a: 255)
    let white = Color(r: 250, g: 246, b: 232, a: 255)
    for stripe in 0..<8 {
        let color = stripe.isMultiple(of: 2) ? yellow : white
        DrawRectangle(388 + stripe * 28, 100, 28, 44, color)
    }
}
