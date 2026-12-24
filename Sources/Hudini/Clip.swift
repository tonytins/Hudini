import Raylib

/// Keeps drawing inside a room on the screen, one within another, such as a list's text on a scrolling
/// page. raylib clips to one rectangle at a time, and ending one ends them all.
@MainActor
enum Clip {
    private static var rooms: [Rectangle] = []

    /// The part of the screen drawing is kept to, or `nil` when it's kept to none.
    static var room: Rectangle? {
        rooms.last
    }

    /// Keeps drawing inside `room`, and inside the room around it, until the matching ``end()``.
    static func begin(_ room: Rectangle) {
        rooms.append(Self.room.map { shared(by: $0, room) } ?? room)
        apply()
    }

    /// Goes back to the room around this one.
    static func end() {
        _ = rooms.popLast()
        EndScissorMode()
        if !rooms.isEmpty {
            apply()
        }
    }

    /// Puts the clipping back after a game's own drawing, which may have set or ended raylib's.
    static func restore() {
        if !rooms.isEmpty {
            apply()
        }
    }

    /// The part two rooms share, which has no size when they don't meet.
    static func shared(by first: Rectangle, _ second: Rectangle) -> Rectangle {
        let x = max(first.x, second.x)
        let y = max(first.y, second.y)
        return Rectangle(
            x: x,
            y: y,
            width: max(0, min(first.x + first.width, second.x + second.width) - x),
            height: max(0, min(first.y + first.height, second.y + second.height) - y)
        )
    }

    private static func apply() {
        guard let room else {
            return
        }
        BeginScissorMode(
            Int(clamping: room.x),
            Int(clamping: room.y),
            max(0, Int(clamping: room.width)),
            max(0, Int(clamping: room.height))
        )
    }
}
