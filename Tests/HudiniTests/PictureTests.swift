// Pictures the game supplies: where they fit, and which controls take them. These run without a
// window, so the textures are only sizes.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String) throws -> UIScript {
    try UIScript(data: Data("<UIScript version='1'><Window width='400' height='300'/>\(body)</UIScript>".utf8))
}

private func texture(id: UInt32 = 7) -> Texture2D {
    var texture = Texture2D()
    (texture.id, texture.width, texture.height) = (id, 80, 100)
    return texture
}

@Test func aVisualMayLeaveOutItsImageButNotItsSize() throws {
    let script = try script("<Visual name='portrait' x='1' y='2' width='80' height='100'/>")
    #expect(try #require(script.visual(named: "portrait")).image == nil)
    #expect(UIView(script: script).missingImages.isEmpty)
}

@Test(arguments: ["", "width='80'", "height='100'"])
func aVisualWithNeitherImageNorSizeRefusesTheDocument(size: String) {
    #expect(throws: UIScriptError.missingSize(owner: "portrait")) {
        try script("<Visual name='portrait' x='1' y='2' \(size)/>")
    }
}

@Test func buttonsAndVisualsTakePicturesAndGiveThemBack() throws {
    let view = UIView(script: try script("""
        <Visual name='portrait' x='0' y='0' width='80' height='100'/>
        <Button name='advisor' x='0' y='110' width='50' height='50' text='Bram Okafor'/>
        <Text name='words' x='0' y='170' width='50' height='50'/>
        """))
    for name in ["portrait", "advisor", "words", "nobody"] {
        view.setImage(texture(), named: name)
    }
    #expect(view.picture(named: "portrait")?.id == 7)
    #expect(view.picture(named: "advisor")?.id == 7)
    #expect(view.picture(named: "words") == nil)
    #expect(view.picture(named: "nobody") == nil)

    // A picture changes neither the button's size nor its name in a snapshot, and it still presses.
    let advisor = try #require(view.snapshot(at: .zero).first { $0.name == "advisor" })
    #expect(advisor.text == "Bram Okafor")
    #expect(advisor.bounds == Rectangle(x: 0, y: 110, width: 50, height: 50))
    #expect(view.pressButton(at: Vector2(x: 25, y: 135), origin: .zero) == .pressed(control: "advisor"))

    view.setImage(nil, named: "advisor")
    #expect(view.picture(named: "advisor") == nil)
}

@Test(arguments: [
    // Taller than wide, wider than tall, and smaller than its place.
    (Vector2(x: 80, y: 100), Rectangle(x: 20, y: 10, width: 80, height: 100)),
    (Vector2(x: 200, y: 100), Rectangle(x: 10, y: 35, width: 100, height: 50)),
    (Vector2(x: 10, y: 10), Rectangle(x: 10, y: 10, width: 100, height: 100)),
])
func aPictureFitsItsPlaceAndKeepsItsShape(size: Vector2, expected: Rectangle) {
    #expect(UIView.pictureBounds(size: size, in: Rectangle(x: 10, y: 10, width: 100, height: 100)) == expected)
}

@Test func aPictureOrPlaceWithNoSizeIsEmpty() {
    let place = Rectangle(x: 10, y: 10, width: 100, height: 100)
    #expect(UIView.pictureBounds(size: .zero, in: place).width == 0)
    #expect(UIView.pictureBounds(size: Vector2(x: 5, y: 5), in: Rectangle(x: 1, y: 1, width: 0, height: 9)).height == 0)
}

@Test func aPictureOnAButtonWithAnImageHasNothingBehindIt() throws {
    let script = try UIScript(data: Data("""
        <UIScript><Window width='100' height='100'/><Image name='art' path='art.png'/>
        <Button name='bare' x='0' y='0' width='40' height='40' image='art'/>
        <Button name='framed' x='0' y='50' width='40' height='40'/></UIScript>
        """.utf8))
    let view = UIView(script: script)
    let bare = try #require(script.control(named: "bare"))
    let framed = try #require(script.control(named: "framed"))

    let look = view.pictureLook(of: bare, style: nil)
    #expect(look.fill == nil && look.outline == nil && look.border == 0)
    let other = view.pictureLook(of: framed, style: nil)
    #expect(other.fill == view.theme.panel && other.outline == view.theme.border && other.border == 1)

    // Chosen, both say so.
    view.setSelected(true, named: "bare")
    #expect(view.pictureLook(of: bare, style: nil).outline == view.theme.accent)
    #expect(view.pictureLook(of: bare, style: nil).fill == nil)
}
