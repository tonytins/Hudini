// Reading a file in Maxis' format, for Reading .uis Files.

import Foundation
import Hudini
import Raylib

let file = Data("""
<Begin>
    <SetControlProperties "PanelPosition" position=(165,32)>
    <AddButton "Serve" id=1 position=(8,8) size=(80,24)>
<End>
""".utf8)

// snippet.read
let script = try UIScript(uisData: file) // Or uisContentsOf:, for a file.
for note in script.conversionNotes {
    print("Line \(note.line): \(note.message)")
}
for ignored in script.ignoredAttributes {
    print("Line \(ignored.line):",
          "\(ignored.element) ignores '\(ignored.attribute)'.")
}
// snippet.settings
let setting = script.setting(named: "PanelPosition") // Names ignore case.
let position = setting?.position
let columns = setting?.number("pageSize")
let colors = setting?.numbers("normal") // A tuple such as (255,249,157).
// snippet.end
print(position as Any, columns as Any, colors as Any)
