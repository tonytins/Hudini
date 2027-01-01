// A party of heroes, each on a card that's written once, for Reusing Parts With Scenes.

// snippet.hide
import Foundation
import Hudini
import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(500, 400, "Scenes")
SetExitKey(.null)
SetTargetFPS(60)

let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Documents")
let document = folder.appendingPathComponent("party.uix")

// snippet.show
// snippet.game
struct Hero {
    let id: String
    let name: String
    let job: String
    var health: Int
}

var leader = Hero(id: "ada", name: "Ada", job: "Leader", health: 90)
var party = [
    Hero(id: "finn", name: "Finn", job: "Scout", health: 45),
    Hero(id: "mara", name: "Mara", job: "Cook", health: 100),
]
// snippet.end
var recruits = [
    Hero(id: "otto", name: "Otto", job: "Bard", health: 70),
    Hero(id: "juno", name: "Juno", job: "Smith", health: 30),
]

// snippet.show
// snippet.read
// Finds hero.uix beside it.
let view = UIView(script: try UIScript(contentsOf: document))
// snippet.end
let window = WindowFrame(view: view, title: "The Party")

// snippet.show
// snippet.fill
@MainActor func showParty() {
    view.setProperty("name", of: "leader", to: .text(leader.name))
    let health = Float(leader.health)
    view.setProperty("health", of: "leader", to: .number(health))
    view.setProperty("canHeal", of: "leader", to: .flag(health < 100))

    view.setRows(party.map { hero in
        SceneRow(name: hero.id, values: [
            "name": .text(hero.name),
            "job": .text(hero.job),
            "health": .number(Float(hero.health)),
            "canHeal": .flag(hero.health < 100),
        ])
    }, of: "party")
}
// snippet.end

// snippet.show
// snippet.press
@MainActor func press(_ name: String) {
    if name == "leader/heal" {
        leader.health = 100
    } else if name == "recruit", !recruits.isEmpty {
        party.append(recruits.removeFirst())
    }
    for index in party.indices
    where name == "party/\(party[index].id)/heal" {
        party[index].health = 100
    }
    showParty()
}
// snippet.end

// snippet.show
// snippet.packed
// For documents that aren't files, such as ones in an archive.
func read(_ path: String, from files: [String: Data]) throws -> UIScript {
    func file(_ path: String) throws -> Data {
        guard let data = files[path] else {
            throw CocoaError(.fileNoSuchFile)
        }
        return data
    }
    return try UIScript(data: file(path), loadScene: file)
}
// snippet.end

showParty()
while !WindowShouldClose() {
    let bounds = window.place(at: Vector2(x: 80, y: 30))
    for case let .view(.pressed(control: name)) in window.updateWindow(in: bounds) {
        press(name)
    }

    BeginDrawing()
    ClearBackground(Color(r: 18, g: 22, b: 27, a: 255))
    window.draw(in: bounds)
    EndDrawing()
}

CloseWindow()
