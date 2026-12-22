// Forms: what a document may say about one, that its controls stay where they are, and what submits
// it. These run without a window, so they drive the view's handling rather than going through input.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String) throws -> UIScript {
    try UIScript(data: Data("<UIScript>\n<Window width='200' height='100'/>\n\(body)\n</UIScript>".utf8))
}

nonisolated private let box = "x='4' y='6' width='40' height='12'"

@Test func aFormReadsItsAttributesAndContents() throws {
    let script = try script("""
        <Image name='art' path='art.png'/>
        <Button name='outside' \(box)/>
        <Form name='join' submit='go' clears='true'>
          <Visual name='badge' x='0' y='0' image='art'/>
          <TextField name='address' \(box)/>
          <Button name='go' \(box)/>
        </Form>
        <Form name='plain'/>
        """)

    #expect(script.forms == [
        UIScript.Form(name: "join", submit: "go", clears: true, contents: ["badge", "address", "go"]),
        UIScript.Form(name: "plain", submit: nil, clears: false, contents: []),
    ])
    #expect(script.controls.map(\.name) == ["outside", "address", "go"])
    #expect(script.visuals.map(\.name) == ["badge"])
    #expect(script.containers["join"]?.contents == ["badge", "address", "go"])
    #expect(script.ignoredAttributes.isEmpty)
}

@Test func aFormSitsInATabOrPaneAndShowsWithIt() throws {
    let view = UIView(script: try script("""
        <ToolbarItem name='aTab' title='A' tab='a'/><ToolbarItem name='bTab' title='B' tab='b'/>
        <Tab name='a'><Form name='f' submit='go'><TextField name='field' \(box)/><Button name='go' \(box)/></Form></Tab>
        <Tab name='b'/>
        <Sidebar name='s' width='60'/>
        <Pane name='p' title='P'><Form name='g'><TextField name='paned' \(box)/></Form></Pane>
        """))

    #expect(view.bounds(named: "field", at: Vector2(x: 1, y: 1)) == Rectangle(x: 5, y: 7, width: 40, height: 12))
    #expect(view.isShown("field") && view.isShown("paned"))
    view.setSelected(true, named: "bTab")
    #expect(!view.isShown("field"))
    view.setSelected(true, named: "aTab")
    view.setHidden(true, named: "f")
    #expect(!view.isShown("field") && !view.isShown("go"))
    #expect(view.isShown("paned"))
}

@Test func aFormsSubmitButtonMayBeInItsGrid() throws {
    let script = try script("""
        <Form name='f' submit='ok'>
          <Grid name='buttons' x='0' y='0' width='88' height='20' cellWidth='40' cellHeight='20'>
            <Button name='cancel'/><Button name='ok'/>
          </Grid>
        </Form>
        """)
    #expect(script.forms.first?.submit == "ok")
    #expect(script.forms.first?.contents == ["buttons"])
}

@Test(arguments: ["missing", "outside", "field", "f"])
func aFormSubmitsOnlyWithAButtonItHolds(submit: String) {
    #expect(throws: UIScriptError.invalidFormSubmit(form: "f", submit: submit)) {
        try script("<Button name='outside' \(box)/><Form name='f' submit='\(submit)'><TextField name='field' \(box)/></Form>")
    }
}

@Test func aFormRefusesWhatItCantHoldAndWhereItCantGo() {
    #expect(throws: UIScriptError.invalidChild("Form", parent: "Form", line: 3)) {
        try script("<Form name='f'><Form name='g'/></Form>")
    }
    #expect(throws: UIScriptError.invalidChild("Style", parent: "Form", line: 3)) {
        try script("<Form name='f'><Style name='s'/></Form>")
    }
    #expect(throws: UIScriptError.invalidChild("Form", parent: "Grid", line: 3)) {
        try script("<Grid name='g' \(box) cellWidth='4' cellHeight='4'><Form name='f'/></Grid>")
    }
    #expect(throws: UIScriptError.unexpectedNesting("Text", line: 3)) {
        try script("<Form name='f'><Button name='b' \(box)><Text name='t' \(box)/></Button></Form>")
    }
}

@Test func aFormOrItsControlsNamingATabOrPaneIsRefused() {
    #expect(throws: UIScriptError.tabAttributeOnControl(owner: "f", line: 3)) {
        try script("<Form name='f' tab='a'/>")
    }
    #expect(throws: UIScriptError.paneAttributeOnForm(form: "f", line: 3)) {
        try script("<Form name='f' pane='p'/>")
    }
    #expect(throws: UIScriptError.containedControlNamesPane(owner: "b", line: 3)) {
        try script("<Form name='f'><Button name='b' \(box) pane='p'/></Form>")
    }
}

@Test func aFormNeedsANameOfItsOwn() {
    #expect(throws: UIScriptError.duplicateName("f")) {
        try script("<Form name='f'><Button name='f' \(box)/></Form>")
    }
    #expect(throws: UIScriptError.self) {
        try script("<Form/>")
    }
    #expect(throws: UIScriptError.self) {
        try script("<Form name='f' clears='sometimes'/>")
    }
}

@Test func aFormsMisspelledAttributeIsListed() throws {
    #expect(try script("<Form name='f' clear='true'/>").ignoredAttributes.map(\.attribute) == ["clear"])
}

// MARK: Submitting

// A list, two fields, an area, and two buttons in a form, with a field and list outside it.
nonisolated private func joinForm(_ attributes: String = "submit='go'") -> String {
    """
    <Form name='join' \(attributes)>
      <List name='cities' x='0' y='0' width='100' height='40' selectable='true'/>
      <TextField name='address' x='0' y='50' width='50' height='10'/>
      <TextField name='key' x='0' y='60' width='50' height='10' secure='true'/>
      <TextField name='version' x='0' y='70' width='50' height='10' text='1.0' readOnly='true'/>
      <TextArea name='notes' x='0' y='80' width='50' height='10'/>
      <Button name='go' x='60' y='50' width='20' height='10'/>
      <Button name='cancel' x='80' y='50' width='20' height='10'/>
    </Form>
    <TextField name='alone' x='110' y='50' width='50' height='10'/>
    <List name='others' x='110' y='0' width='80' height='40' selectable='true'/>
    """
}

private let onGo = Vector2(x: 65, y: 55)

private func filledView(_ attributes: String = "submit='go'") throws -> UIView {
    let view = UIView(script: try script(joinForm(attributes)))
    view.setText("example.org", named: "address")
    view.setText("secret", named: "key")
    view.setText("two\nlines", named: "notes")
    view.setText("hello", named: "alone")
    view.list(named: "cities")?.items = ["Millbrook"]
    view.list(named: "others")?.items = ["Port Ash"]
    return view
}

nonisolated private let submitted = UIView.Event.submittedForm(
    form: "join",
    texts: ["address": "example.org", "key": "secret", "version": "1.0", "notes": "two\nlines"]
)

@Test func enterAndTheButtonSubmitTheWholeFormAndKeepItsText() throws {
    let view = try filledView()

    #expect(view.submitField("address") == submitted)
    #expect(view.submitField("key") == submitted)
    #expect(view.pressButton(at: onGo, origin: .zero) == submitted)
    #expect(view.text(named: "address") == "example.org")
    #expect(view.pressButton(at: Vector2(x: 85, y: 55), origin: .zero) == .pressed(control: "cancel"))
}

@Test func aDoubleClickInAFormsListSubmitsIt() throws {
    let view = try filledView()
    let onItem = Vector2(x: 10, y: 10)

    #expect(view.selectItem(at: onItem, origin: .zero, time: 1) == .selected(control: "cities", index: 0, item: nil))
    #expect(view.selectItem(at: onItem, origin: .zero, time: 1.2) == submitted)
}

@Test func controlsInNoFormSubmitAloneAsBefore() throws {
    let view = try filledView()
    let onItem = Vector2(x: 120, y: 10)

    #expect(view.submitField("alone") == .submitted(control: "alone", text: "hello"))
    #expect(view.text(named: "alone") == "")
    #expect(view.submitField("alone") == nil)
    _ = view.selectItem(at: onItem, origin: .zero, time: 1)
    #expect(view.selectItem(at: onItem, origin: .zero, time: 1.2) == .submitted(control: "others", text: "Port Ash"))
}

@Test func aFormThatClearsEmptiesWhatThePlayerTyped() throws {
    let view = try filledView("submit='go' clears='true'")

    #expect(view.submitField("address") == submitted)
    #expect(["address", "key", "notes"].allSatisfy { view.text(named: $0) == "" })
    // The player can't have typed in a read-only field, and the other field isn't in the form.
    #expect(view.text(named: "version") == "1.0")
    #expect(view.text(named: "alone") == "hello")
}

@Test func anEmptyFormSubmitsWithEmptyTexts() throws {
    let view = UIView(script: try script("<Form name='chat'><TextField name='entry' \(box)/></Form>"))

    #expect(view.submitField("entry") == .submittedForm(form: "chat", texts: ["entry": ""]))
}

@Test func aDisabledSubmitButtonHoldsBackEveryWayToSubmit() throws {
    let view = try filledView("submit='go' clears='true'")
    let onItem = Vector2(x: 10, y: 10)
    view.setDisabled(true, named: "go")

    #expect(view.submitField("address") == nil)
    #expect(view.pressButton(at: onGo, origin: .zero) == nil)
    _ = view.selectItem(at: onItem, origin: .zero, time: 1)
    #expect(view.selectItem(at: onItem, origin: .zero, time: 1.2) == nil)
    #expect(view.text(named: "address") == "example.org")

    view.setDisabled(false, named: "go")
    #expect(view.submitField("address") == submitted)
}

@Test func aSubmitButtonAndFieldInAFormsGridSubmitIt() throws {
    let view = UIView(script: try script("""
        <Form name='f' submit='ok'>
          <Grid name='g' x='0' y='0' width='88' height='20' cellWidth='40' cellHeight='20'>
            <TextField name='code' text='42'/><Button name='ok'/>
          </Grid>
        </Form>
        """))
    #expect(view.pressButton(at: Vector2(x: 60, y: 10), origin: .zero) == .submittedForm(form: "f", texts: ["code": "42"]))
    #expect(view.submitField("code") == .submittedForm(form: "f", texts: ["code": "42"]))
}

@Test func aClearingFormKeepsTheKeyboardWhenItsButtonSubmits() throws {
    let view = try filledView("submit='go' clears='true'")
    let field = try #require(view.textField(named: "address"))
    let area = try #require(view.textArea(named: "notes"))

    // The press took focus from the field, as a press anywhere outside it does.
    view.keepFocus(in: "address", after: [submitted])
    #expect(field.isFocused)
    field.setFocused(false)
    view.keepFocus(in: "notes", after: [submitted])
    #expect(area.isFocused && !field.isFocused)
    area.setFocused(false)

    // Another button, another form, or a field outside the form changes nothing.
    view.keepFocus(in: "address", after: [.pressed(control: "cancel")])
    view.keepFocus(in: "address", after: [.submittedForm(form: "other", texts: [:])])
    view.keepFocus(in: "alone", after: [submitted])
    #expect(!field.isFocused)
    #expect(view.textField(named: "alone")?.isFocused == false)
}

@Test func aFormThatKeepsItsTextLetsItsButtonTakeFocus() throws {
    let view = try filledView()

    view.keepFocus(in: "address", after: [submitted])
    #expect(view.textField(named: "address")?.isFocused == false)
}
