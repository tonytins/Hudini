// Checkboxes: what a document may say about one, and how a press, Space, and the host change it.
// These run without a window, so they drive the view's handling directly rather than through input.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String) throws -> UIScript {
    try UIScript(data: Data("""
        <UIScript version="1">
          <Window width="400" height="300"/>
          <Image name="off" path="off.png" stateCount="4"/>
          <Image name="on" path="on.png" stateCount="4"/>
          \(body)
        </UIScript>
        """.utf8))
}

nonisolated private let sound = "<Checkbox name='sound' x='10' y='10' width='200' height='20' text='Sound'/>"
nonisolated private let music = "<Checkbox name='music' x='10' y='40' width='200' height='20' text='Music'/>"
private let onSound = Vector2(x: 15, y: 20)

// MARK: Reading

@Test func aCheckboxReadsItsLabelAndImages() throws {
    let script = try script("""
        <String name='label' table='Options' index='3'/>
        <Checkbox name='plain' x='0' y='0' width='90' height='20' string='label'/>
        <Checkbox name='drawn' x='0' y='30' width='90' height='20' image='off' checkedImage='on'/>
        """)
    let plain = try #require(script.control(named: "plain"))
    #expect(plain.type == .checkbox)
    #expect(plain.text == .string("label"))
    #expect(plain.checkedImage == nil)
    let drawn = try #require(script.control(named: "drawn"))
    #expect(drawn.image == "off")
    #expect(drawn.checkedImage == "on")
    #expect(script.ignoredAttributes.isEmpty)

    let view = UIView(script: script, resolveString: { "\($0.table) \($0.index)" })
    #expect(view.text(named: "plain") == "Options 3")
    view.setText("Sound", named: "plain")
    #expect(view.text(named: "plain") == "Sound")
}

@Test func aCheckboxNeedsBothImagesOrNeitherAndASize() {
    let box = "x='0' y='0' width='90' height='20'"
    #expect(throws: UIScriptError.unpairedCheckboxImage(owner: "a")) {
        try script("<Checkbox name='a' \(box) image='off'/>")
    }
    #expect(throws: UIScriptError.unpairedCheckboxImage(owner: "a")) {
        try script("<Checkbox name='a' \(box) checkedImage='on'/>")
    }
    #expect(throws: UIScriptError.unknownReference(owner: "a", property: "checkedImage", reference: "gone")) {
        try script("<Checkbox name='a' \(box) image='off' checkedImage='gone'/>")
    }
    #expect(throws: UIScriptError.invalidCheckedImage(owner: "a")) {
        try script("<Button name='a' \(box) image='off' checkedImage='on'/>")
    }
    // Its image is only the box, so it can't give the checkbox a size.
    #expect(throws: UIScriptError.missingSize(owner: "a")) {
        try script("<Checkbox name='a' x='0' y='0' image='off' checkedImage='on'/>")
    }
}

@Test func aCheckboxTakesBothImagesFromAnAppearance() throws {
    let appearance = try Appearance(data: Data("<Appearance><Image name='boxOff' path='off.png'/><Image name='boxOn' path='on.png'/></Appearance>".utf8))
    let document = Data("<UIScript><Window width='90' height='20'/><Checkbox name='a' x='0' y='0' width='90' height='20' image='boxOff' checkedImage='boxOn'/></UIScript>".utf8)

    let images = try UIScript(data: document, appearance: appearance).resources.images
    #expect(images["boxOff"]?.path == "off.png")
    #expect(images["boxOn"]?.path == "on.png")
}

// MARK: Pressing

@Test func aPressOnTheBoxOrTheLabelToggles() throws {
    let view = UIView(script: try script(sound + music))
    let onLabel = Vector2(x: 190, y: 20)
    #expect(!view.isSelected(named: "sound"))

    #expect(view.pressButton(at: onSound, origin: .zero) == .toggled(control: "sound", isOn: true))
    #expect(view.isSelected(named: "sound"))
    #expect(!view.isSelected(named: "music"))
    #expect(view.pressButton(at: onLabel, origin: .zero) == .toggled(control: "sound", isOn: false))
    #expect(!view.isSelected(named: "sound"))
    #expect(view.pressButton(at: Vector2(x: 300, y: 20), origin: .zero) == nil)
}

@Test func theHostSetsACheckboxAndTheNextPressFollowsIt() throws {
    let view = UIView(script: try script(sound))

    view.setSelected(true, named: "sound")
    #expect(view.pressButton(at: onSound, origin: .zero) == .toggled(control: "sound", isOn: false))
}

@Test func aDisabledOrHiddenCheckboxDoesNothing() throws {
    let view = UIView(script: try script(sound))

    view.setDisabled(true, named: "sound")
    #expect(view.pressButton(at: onSound, origin: .zero) == nil)
    #expect(view.focusedCheckbox == nil)
    view.setDisabled(false, named: "sound")
    view.setHidden(true, named: "sound")
    #expect(view.pressButton(at: onSound, origin: .zero) == nil)
    #expect(!view.isSelected(named: "sound"))
}

@Test func aCheckboxWorksInAGrid() throws {
    let view = UIView(script: try script("""
        <Grid name='laws' x='0' y='0' width='210' height='20' cellWidth='100' cellHeight='20' spacing='10'>
          <Checkbox name='curfew' text='Curfew'/>
          <Checkbox name='clinics' text='Clinics'/>
        </Grid>
        """))
    #expect(view.pressButton(at: Vector2(x: 150, y: 10), origin: .zero) == .toggled(control: "clinics", isOn: true))
}

// MARK: The keyboard

@Test func spaceTogglesTheLastCheckboxPressed() throws {
    let view = UIView(script: try script(sound + music + "<TextField name='name' x='10' y='70' width='90' height='20'/>"))
    #expect(view.toggleFocusedCheckbox() == nil)

    _ = view.pressButton(at: onSound, origin: .zero)
    #expect(view.focusedCheckbox == "sound")
    #expect(view.toggleFocusedCheckbox() == .toggled(control: "sound", isOn: false))

    // Disabling it stops the key, and enabling it brings the key back.
    view.setDisabled(true, named: "sound")
    #expect(view.toggleFocusedCheckbox() == nil)
    view.setDisabled(false, named: "sound")

    // A space typed in a field the host focused is only the field's.
    view.textField(named: "name")?.setFocused(true)
    #expect(view.toggleFocusedCheckbox() == nil)
    view.textField(named: "name")?.setFocused(false)
    #expect(view.toggleFocusedCheckbox() == .toggled(control: "sound", isOn: true))

    view.clearFocus()
    #expect(view.focusedCheckbox == nil)
}

@Test func hidingAFocusedCheckboxTakesItsKeyboard() throws {
    let view = UIView(script: try script(sound))
    _ = view.pressButton(at: onSound, origin: .zero)

    view.setHidden(true, named: "sound")
    #expect(view.focusedCheckbox == nil)
}

// MARK: Showing

@Test func aSnapshotSaysACheckboxIsCheckedAndFocused() throws {
    let view = UIView(script: try script(sound + music))
    _ = view.pressButton(at: onSound, origin: .zero)

    let controls = view.snapshot(at: .zero)
    #expect(controls.map(\.kind) == [.checkbox, .checkbox])
    #expect(controls.map(\.text) == ["Sound", "Music"])
    #expect(controls.map(\.isSelected) == [true, false])
    #expect(controls.map(\.isFocused) == [true, false])
}

@Test func theBoxShrinksToFitAndKeepsItsShape() {
    let row = Rectangle(x: 10, y: 10, width: 100, height: 20)
    #expect(UIView.checkboxBox(size: Vector2(x: 14, y: 14), in: row) == Rectangle(x: 10, y: 13, width: 14, height: 14))
    #expect(UIView.checkboxBox(size: Vector2(x: 80, y: 40), in: row) == Rectangle(x: 10, y: 10, width: 40, height: 20))
    let empty = UIView.checkboxBox(size: .zero, in: Rectangle(x: 0, y: 0, width: 0, height: 0))
    #expect(empty.width == 0 && empty.height == 0)
}
