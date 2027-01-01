// Maxis' .uis files as scenes: placed by a document, with every part in reach. These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private let stand = """
<Begin>
<DefineImage "Art" path="art/open"><DefineImage "Arrow" path="./ui/arrow">
<Begin><SetSharedProperties stringDir="Demo" stringTable=4><DefineString "PriceText" stringIndex=1><End>
<SetControlProperties "PanelPosition" position=(165,32)>
<SetControlProperties "OpenArt" image="Art" position=(50,0) size=(20,20)>
<Begin><SetSharedProperties font=12 color=(28,34,87)>
<AddText "Label" position=(0,0) size=(40,10) text="PriceText"><AddText "Value" position=(40,0) size=(40,10)>
<End>
<AddSlider "Price" position=(0,20) size=(60,10) minValue=1 maxValue=10>
<AddButton "Serve" position=(0,40) size=(40,10) text="Serve" wobble=3>
<AddListBox "Queue" position=(0,50) size=(80,30)><AddTextEdit "Sign" position=(0,80) size=(80,10)>
<AddText "Edge" position=(0,90) size=(20,10) edgeOffsetR=5><Nonsense "x">
<End>
"""

private func document(_ root: String, _ body: String) -> String {
    "<UIScript>\n\(root)\n\(body)\n</UIScript>"
}

private func load(_ body: String, _ files: [String: String] = files) throws -> UIScript {
    try UIScript(data: Data(document("<Window width='400' height='300'/>", body).utf8)) { path in
        guard let file = files[path] else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return Data(file.utf8)
    }
}

private func failure(_ body: String, _ files: [String: String] = files) -> UIScriptError? {
    do {
        _ = try load(body, files)
        return nil
    } catch {
        return error as? UIScriptError
    }
}

private func placed(_ sets: String = "", _ size: String = "", scene: String = "panels/stand.uis") -> String {
    "<Instance name='stand' scene='\(scene)' x='100' y='50' \(size)>\(sets)</Instance>"
}

// A scene of our own with one of Maxis' in it.
private let card = document("<Scene width='100' height='120'/>", """
<Property name='price' sets='stand.Price.value'/><Property name='art' sets='stand.OpenArt.shown'/>
<Instance name='stand' scene='stand.uis' x='0' y='0'/>
""")

private let files = ["panels/stand.uis": stand, "panels/card.uix": card, "OLD.UIS": stand, "bad.uis": "<Begin>"]

@Test func aDocumentPlacesAUISFile() throws {
    let script = try load(placed())
    // As big as what's in it, when it doesn't say.
    #expect(script.instance(named: "stand")?.size == UIScript.Size(width: 80, height: 100))
    #expect(script.control(named: "stand/Label")?.text == .string("panels/stand.uis/PriceText"))
    #expect(script.control(named: "stand/Label").flatMap(script.style)?.textColor?.b == 87)
    // A path in one is the game's to make sense of, as it is when the file is read alone.
    #expect(Set(script.resources.images.values.compactMap(\.path)) == ["art/open", "./ui/arrow"])
    #expect(script.setting(named: "stand/panelposition")?.position?.x == 165)
    #expect(script.setting(named: "stand/OpenArt")?.image == "panels/stand.uis/Art")
    #expect(script.control(named: "stand/Serve") != nil && script.properties.isEmpty)
}

@Test func aPlacedUISFileSaysWhatItCouldntKeep() throws {
    let script = try load(placed())
    #expect(script.conversionNotes.map(\.element) == ["Nonsense"] && script.conversionNotes.first?.scene == "panels/stand.uis")
    #expect(script.ignoredAttributes.map(\.attribute) == ["wobble"] && script.ignoredAttributes.first?.scene == "panels/stand.uis")
}

@Test func anEndingInCapitalsIsTheSame() throws {
    #expect(try load(placed(scene: "OLD.UIS")).control(named: "stand/Label") != nil)
}

@Test func aDocumentSetsAnyPart() throws {
    let view = UIView(script: try load("""
    <Image name='mine' path='mine.png'/><Style name='loud' textColor='#FF0000'/>
    \(placed("""
    <Set property='Price.value' value='3'/><Set property='Value.text' value='$3'/><Set property='OpenArt.shown' value='true'/>
    <Set property='OpenArt.image' value='mine'/><Set property='Label.style' value='loud'/><Set property='Serve.enabled' value='false'/>
    """))
    """))
    #expect(view.value(named: "stand/Price") == 3 && view.text(named: "stand/Value") == "$3")
    #expect(view.isShown("stand/OpenArt") && view.script.visual(named: "stand/OpenArt")?.image == "mine")
    #expect(view.isDisabled(named: "stand/Serve"))
    #expect(view.script.control(named: "stand/Label").flatMap(view.script.style)?.textColor?.r == 255)
    #expect(view.property("Price.value", of: "stand") == 3)
    #expect(view.setProperty("Price.value", of: "stand", to: 7) && view.value(named: "stand/Price") == 7)
}

@Test func aGameReachesAnyPartByName() throws {
    let view = UIView(script: try load(placed()))
    #expect(!view.isShown("stand/OpenArt"))
    view.setHidden(false, named: "stand/OpenArt")
    #expect(view.isShown("stand/OpenArt"))
    view.list(named: "stand/Queue")?.items = ["Ann", "Bo"]
    #expect(view.list(named: "stand/Queue")?.items.count == 2)
    view.textField(named: "stand/Sign")?.text = "Ice cold"
    #expect(view.text(named: "stand/Sign") == "Ice cold" && view.focus(named: "stand/Sign"))
    #expect(view.bounds(named: "stand/Price", at: .zero)?.y == 70)
}

@Test func anInstancesSizeStretchesAUISFile() throws {
    let view = UIView(script: try load(placed("", "width='200' height='100'")))
    #expect(view.bounds(named: "stand/Edge", at: .zero)?.x == 275)
}

@Test func aUISFileInAPrivateSceneIsPrivate() throws {
    let view = UIView(script: try load("<Instance name='card' scene='panels/card.uix' x='0' y='0'><Set property='price' value='4'/></Instance>"))
    #expect(view.property("price", of: "card") == 4 && view.property("art", of: "card") == false)
    #expect(view.value(named: "card/stand/Price") == nil && view.list(named: "card/stand/Queue") == nil)
    #expect(!view.setProperty("Price.value", of: "card/stand", to: 2) && view.property("price", of: "card") == 4)
    #expect(view.setProperty("art", of: "card", to: true) && view.isShown("card/stand/OpenArt"))
}

@Test func aUISFileRepeats() throws {
    let view = UIView(script: try load("<VStack name='v' x='0' y='0' width='90'><Instance name='stands' scene='panels/stand.uis' repeats='true'/></VStack>"))
    #expect(view.setRows([SceneRow(name: "a", values: ["Price.value": 5]), SceneRow(name: "b")], of: "stands"))
    #expect(view.value(named: "stands/a/Price") == 5 && view.value(named: "stands/b/Price") == 1)
    #expect(!view.setRows([SceneRow(name: "a", values: ["Price.text": "no"])], of: "stands"))
}

@Test func aPressSaysWhichUISFile() throws {
    let view = UIView(script: try load(placed()))
    #expect(view.pressButton(at: Vector2(x: 110, y: 95), origin: .zero) == .pressed(control: "stand/Serve"))
}

@Test func mistakesAboutUISFilesAreReported() {
    let wrong = failure(placed("<Set property='Price.text' value='3'/>"))
    #expect(wrong == .unknownProperty("Price.text", scene: "panels/stand.uis", line: 3))
    let plain = failure(placed("<Set property='Price' value='3'/>"))
    #expect(plain == .unknownProperty("Price", scene: "panels/stand.uis", line: 3))
    let bad = failure(placed(scene: "bad.uis"))
    guard case .inScene("bad.uis", .malformedUIS)? = bad else {
        Issue.record("\(String(describing: bad))")
        return
    }
}
