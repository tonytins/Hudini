// Properties: what a scene lets whoever places it change, in a document or while the game runs. These run
// without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func document(_ root: String, _ body: String) -> String {
    "<UIScript>\n\(root)\n\(body)\n</UIScript>"
}

private func scene(_ body: String) -> String {
    document("<Scene width='90' height='60'/>", body)
}

private func load(_ body: String, _ files: [String: String], appearance: Appearance? = nil) throws -> UIScript {
    try UIScript(data: Data(document("<Window width='400' height='300'/>", body).utf8), appearance: appearance) { path in
        guard let file = files[path] else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return Data(file.utf8)
    }
}

private func failure(_ body: String, _ files: [String: String]) -> UIScriptError? {
    do {
        _ = try load(body, files)
        return nil
    } catch {
        return error as? UIScriptError
    }
}

private func instance(_ name: String = "i", _ scene: String = "all", _ sets: String = "") -> String {
    "<Instance name='\(name)' scene='\(scene)' x='0' y='0'>\(sets)</Instance>"
}

private func set(_ property: String, _ value: String) -> String {
    "<Set property='\(property)' value='\(value)'/>"
}

// A property of each kind.
private let all = scene("""
<Image name='own' path='own.png'/><Style name='plain' textColor='#101010'/>
<Property name='title' sets='text.text'/><Property name='words' sets='field.text'/><Property name='picture' sets='button.image'/>
<Property name='art' sets='visual.image'/><Property name='look' sets='text.style'/><Property name='amount' sets='slider.value'/>
<Property name='extra' sets='box.shown'/><Property name='usable' sets='button.enabled'/><Property name='on' sets='check.selected'/>
<Box name='box' x='0' y='0' width='9' height='9'/><Visual name='visual' x='0' y='0' width='9' height='9'/>
<Text name='text' x='0' y='0' width='9' height='9' style='plain' text='Untitled'/>
<Button name='button' x='20' y='0' width='20' height='20' image='own'/><Checkbox name='check' x='50' y='0' width='9' height='9'/>
<TextField name='field' x='0' y='0' width='9' height='9'/><Slider name='slider' x='0' y='0' width='9' height='9' maxValue='10'/>
""")

// Passes two things on to the scene inside it, and sets a third itself.
private let card = scene("""
<Image name='star' path='star.png'/><Property name='heading' sets='inner.title'/><Property name='open' sets='inner.shown'/>
\(instance("inner", "all", set("picture", "star") + set("title", "Card")))
""")

private let files = ["all": all, "parts/all": all, "card": card, "parts/card": card]

// MARK: In a document

@Test func aDocumentGivesEachInstanceItsOwnValues() throws {
    let script = try load("""
    <Image name='mail' path='mail.png'/><Style name='loud' textColor='#FF0000'/><String name='hello' table='t' index='4'/>
    \(instance("a", "all", set("title", "Mail") + set("picture", "mail") + set("art", "mail") + set("look", "loud")))
    \(instance("b", "all", "<Set property='title' string='hello'/>"))\(instance("c"))
    """, files)
    #expect(script.control(named: "a/text")?.text == .literal("Mail"))
    #expect(script.control(named: "a/button")?.image == "mail" && script.visual(named: "a/visual")?.image == "mail")
    #expect(script.control(named: "a/text").flatMap(script.style)?.textColor?.r == 255)
    #expect(script.control(named: "b/text")?.text == .string("hello"))
    // What isn't set is as the scene has it.
    #expect(script.control(named: "c/text")?.text == .literal("Untitled"))
    #expect(script.control(named: "c/button")?.image == "all/own")
}

@Test func aDocumentSaysHowAnInstanceStarts() throws {
    let sets = set("amount", "70") + set("extra", "false") + set("usable", "false") + set("on", "true") + set("words", "Otter")
    let view = UIView(script: try load(instance("i", "all", sets) + instance("gone", "all", set("shown", "false") + set("enabled", "false")), files))
    // Kept in its range, as a game's would be.
    #expect(view.property("amount", of: "i") == 10)
    #expect(view.property("extra", of: "i") == false && !view.isShown("i/box"))
    #expect(view.property("usable", of: "i") == false && view.isOff("i/button"))
    #expect(view.property("on", of: "i") == true)
    #expect(view.property("words", of: "i") == "Otter")
    #expect(view.isHidden(named: "gone") && view.isDisabled(named: "gone"))
    #expect(!view.isShown("gone/text"))
}

@Test func aSceneListsItsProperties() throws {
    let alone = try UIScript(data: Data(all.utf8))
    #expect(alone.properties.map(\.name) == ["title", "words", "picture", "art", "look", "amount", "extra", "usable", "on"])
    #expect(alone.properties.map(\.kind) == [.text, .text, .image, .image, .style, .value, .shown, .enabled, .selected])
    let placed = try load(instance("i", "card"), files)
    #expect(placed.instance(named: "i")?.properties.map(\.name) == ["heading", "open"])
    #expect(placed.instance(named: "i")?.properties.map(\.kind) == [.text, .shown])
    #expect(placed.properties.isEmpty)
}

@Test func aScenePassesAPropertyOnToOneInsideIt() throws {
    let script = try load(instance("a", "parts/card", set("heading", "Mine") + set("open", "false")) + instance("b", "card"), files)
    #expect(script.control(named: "a/inner/text")?.text == .literal("Mine"))
    #expect(script.control(named: "b/inner/text")?.text == .literal("Card"))
    // The card's own picture, from beside it.
    let image = try #require(script.control(named: "a/inner/button")?.image)
    #expect(script.resources.images[image]?.path == "parts/star.png")
    let view = UIView(script: script)
    #expect(!view.isShown("a/inner/text") && view.isShown("b/inner/text"))
    #expect(view.setProperty("heading", of: "b", to: "New"))
    #expect(view.shownText(of: "b/inner/text") == "New")
}

@Test func aDocumentSetsImagesAndStylesFromItsAppearance() throws {
    let appearance = try Appearance(data: Data("""
    <Appearance><Image name='mail' path='look/mail.png'/><Image name='unused' path='no.png'/><Style name='loud' textColor='#FF0000'/></Appearance>
    """.utf8))
    let script = try load(instance("i", "parts/all", set("picture", "mail") + set("look", "loud") + set("title", "unused")), files, appearance: appearance)
    #expect(script.control(named: "i/button")?.image == "mail")
    #expect(script.resources.images["mail"]?.path == "look/mail.png")
    // Words that happen to be an image's name don't load it.
    #expect(script.resources.images["unused"] == nil)
    #expect(script.control(named: "i/text").flatMap(script.style)?.textColor?.r == 255)
}

// A card whose background changes, such as one of a few wallpapers.
private let wall = scene("""
<Style name='night' backgroundColor='#000000'/><Property name='colour' sets='wall.style'/>
<Box name='wall' x='0' y='0' width='9' height='9' style='night'/>
""")

@Test func aPropertySetsABoxsStyle() throws {
    let styles = "<Style name='day' backgroundColor='#FFFFFF'/><Style name='dusk' backgroundColor='#FF0000'/>"
    let script = try load(styles + instance("a", "wall", set("colour", "day")) + instance("b", "wall"), ["wall": wall])
    #expect(script.box(named: "a/wall")?.style == "day")
    let view = UIView(script: script)
    #expect(view.property("colour", of: "a") == "day")
    #expect(view.property("colour", of: "b") == "wall/night")
    #expect(view.setProperty("colour", of: "b", to: "dusk"))
    #expect(view.property("colour", of: "b") == "dusk" && view.property("colour", of: "a") == "day")
    #expect(!view.setProperty("colour", of: "b", to: "missing"))
    #expect(view.property("colour", of: "b") == "dusk")
    // By name, it's the scene's own business.
    #expect(!view.setStyle("day", named: "b/wall"))
    #expect(failure(instance("a", "wall", set("colour", "night")), ["wall": wall]) != nil)
}

// MARK: Refusing

@Test(arguments: [
    ("text", "nothing.text"), ("no part", "caption"), ("no value", "caption.value"), ("unknown part", "caption.colour"),
    ("on a grid", "grid.style"), ("on a list", "list.text"), ("empty", ".text"), ("inside", "inner/text.text"), ("not its", "inner.button"),
])
func aPropertySetsSomethingThatsThere(name: String, sets: String) {
    let file = scene("""
    <Property name='p' sets='\(sets)'/><Text name='caption' x='0' y='0' width='9' height='9'/><List name='list' x='0' y='0' width='9' height='9'/>
    <Grid name='grid' x='0' y='0' width='9' height='9' cellWidth='9' cellHeight='9'/>\(instance("inner", "all"))
    """)
    let error = failure(instance("i", "s"), files.merging(["s": file]) { $1 })
    #expect(error == .inScene("s", .invalidPropertyTarget(property: "p", sets: sets, line: 3)))
}

@Test(arguments: ["shown", "enabled", "a.b"])
func aPropertyCantTakeANameThatsKept(name: String) {
    let file = scene("<Property name='\(name)' sets='t.text'/><Text name='t' x='0' y='0' width='9' height='9'/>")
    let error = failure(instance("i", "s"), ["s": file])
    #expect(error == .inScene("s", .invalidPropertyName(name, line: 3)))
}

@Test func twoPropertiesCantShareAName() {
    let property = "<Property name='p' sets='t.text'/>"
    let file = scene("\(property)\(property)<Text name='t' x='0' y='0' width='9' height='9'/>")
    let error = failure(instance("i", "s"), ["s": file])
    #expect(error == .inScene("s", .duplicateName("p")))
}

@Test func onlyASceneHasProperties() {
    let error = failure("<Property name='p' sets='t.text'/><Text name='t' x='0' y='0' width='9' height='9'/>", [:])
    #expect(error == .propertyOutsideScene(line: 3))
}

@Test(arguments: [
    ("amount", "lots", UIScript.Property.Kind.value), ("amount", "nan", .value), ("on", "yes", .selected), ("extra", "", .shown),
    ("usable", "1", .enabled), ("shown", "no", .shown), ("picture", "missing", .image), ("look", "missing", .style),
    // The scene's own, which the document can't see.
    ("picture", "own", .image), ("look", "plain", .style),
])
func aValueSuitsItsProperty(property: String, value: String, kind: UIScript.Property.Kind) {
    let error = failure(instance("i", "all", set(property, value)), files)
    #expect(error == .invalidPropertyValue(property: property, value: value, kind: kind, line: 3))
}

@Test func aMistakeInASetIsRefused() {
    let unknown = failure(instance("i", "all", set("titel", "x")), files)
    #expect(unknown == .unknownProperty("titel", scene: "all", line: 3))
    // Not by its own name inside the scene, either.
    let inner = failure(instance("i", "all", set("text", "x")), files)
    #expect(inner == .unknownProperty("text", scene: "all", line: 3))
    let twice = failure(instance("i", "all", set("title", "x") + set("title", "y")), files)
    #expect(twice == .propertySetTwice("title", instance: "i", line: 3))
    let localized = failure("<String name='s' table='t' index='1'/>" + instance("i", "all", "<Set property='amount' string='s'/>"), files)
    #expect(localized == .invalidPropertyValue(property: "amount", value: "s", kind: .value, line: 3))
    for bad in ["<Set property='title'/>", "<Set value='x'/>", "<Set property='title' string='none'/>", "<Text name='t'/>",
                "<Set property='title' value='a' string='b'/>", "<Set property='title' value='a'><Set property='title' value='a'/></Set>"] {
        let error = failure(instance("i", "all", bad), files)
        #expect(error != nil, "\(bad)")
    }
    let loose = failure(set("title", "x"), files)
    #expect(loose == .unknownElement("Set", line: 3))
}

// MARK: While the game runs

@Test func aGameSetsAndReadsProperties() throws {
    let view = UIView(script: try load("<Style name='loud' textColor='#FF0000'/>" + instance() + instance("other"), files))
    let values: [(String, PropertyValue)] = [
        ("title", "Mail"), ("words", "Typed"), ("look", "loud"), ("amount", 4), ("extra", false), ("usable", false), ("on", true),
        ("shown", false), ("enabled", false),
    ]
    for (name, value) in values {
        let before = view.property(name, of: "other")
        #expect(view.property(name, of: "i") != value, "\(name)")
        #expect(view.setProperty(name, of: "i", to: value), "\(name)")
        #expect(view.property(name, of: "i") == value, "\(name)")
        #expect(view.property(name, of: "other") == before, "\(name)")
    }
    #expect(view.isHidden(named: "i") && view.isDisabled(named: "i"))
    #expect(view.setProperty("picture", of: "i", to: .picture(Texture2D())))
    #expect(view.picture(named: "i/button") != nil && view.picture(named: "other/button") == nil)
    #expect(view.setProperty("picture", of: "i", to: .picture(nil)))
    #expect(view.property("picture", of: "i") == nil)
}

@Test func whatDoesntSuitChangesNothing() throws {
    let view = UIView(script: try load(instance() + instance("card", "card"), files))
    let before = view.snapshot(at: .zero)
    let attempts: [(String, String, PropertyValue)] = [
        ("title", "i", 4), ("title", "i", true), ("amount", "i", "4"), ("amount", "i", .number(.nan)), ("on", "i", 1), ("look", "i", "missing"),
        ("picture", "i", "own"), ("text", "i", "x"), ("title", "nobody", "x"), ("title", "i/text", "x"),
        // One inside another is that one's business.
        ("title", "card/inner", "x"), ("title", "card", "x"),
    ]
    for (property, instance, value) in attempts {
        #expect(!view.setProperty(property, of: instance, to: value), "\(property) of \(instance)")
    }
    #expect(view.snapshot(at: .zero) == before)
    #expect(view.property("title", of: "card/inner") == nil && view.property("nothing", of: "i") == nil)
}

@Test func whatThePlayerDoesReadsBack() throws {
    let view = UIView(script: try load(instance(), files))
    #expect(view.pressButton(at: Vector2(x: 55, y: 5), origin: .zero) == .toggled(control: "i/check", isOn: true))
    #expect(view.property("on", of: "i") == true)
}

@Test func aPropertysWordsMoveWhatsBelowThem() throws {
    let tall = scene("""
    <Property name='words' sets='text.text'/><VStack name='s' x='0' y='0' width='90' spacing='0'>
    <Text name='text' text='One'/><Button name='after' height='20'/></VStack>
    """)
    let view = UIView(script: try load(instance("i", "tall"), ["tall": tall]))
    let before = try #require(view.rectangle(of: "i/after", at: .zero)?.y)
    view.setProperty("words", of: "i", to: "One\nTwo")
    #expect(try #require(view.rectangle(of: "i/after", at: .zero)?.y) > before)
}

@Test func valuesAreTheSameWhenTheyAre() {
    let count = 3
    #expect(PropertyValue.text("Mail (3)") == "Mail (\(count))")
    #expect(PropertyValue.number(3) == 3 && PropertyValue.number(0.5) == 0.5 && PropertyValue.flag(true) == true)
    #expect(PropertyValue.text("3") != 3)
    #expect(PropertyValue.picture(nil) != .picture(Texture2D()) && PropertyValue.picture(Texture2D()) == .picture(Texture2D()))
}
