// A form's default and cancel buttons: what a document may say about them, and which one Enter or
// Escape presses. These run without a window, so they drive the view's handling directly.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String, root: String = "<Window width='200' height='100'/>") throws -> UIScript {
    try UIScript(data: Data("<UIScript>\n\(root)\n\(body)\n</UIScript>".utf8))
}

private func view(_ body: String) throws -> UIView {
    UIView(script: try script(body))
}

private let box = "x='4' y='6' width='40' height='12'"

private let question = """
    <Form name='question' default='save' cancel='keep'>
      <Button name='save' \(box)/><Button name='keep' \(box)/>
    </Form>
    """

@Test func aFormReadsItsDefaultAndCancel() throws {
    let script = try script(question)
    #expect(script.forms.first?.defaultButton == "save" && script.forms.first?.cancelButton == "keep")
    #expect(script.ignoredAttributes.isEmpty)
}

@Test func aDefaultOrCancelNamesAButtonInItsForm() throws {
    for attribute in ["default", "cancel"] {
        for name in ["outside", "field", "nothing"] {
            #expect(throws: UIScriptError.invalidFormButton(form: "f", attribute: attribute, button: name)) {
                try script("<Button name='outside' \(box)/><Form name='f' \(attribute)='\(name)'><TextField name='field' \(box)/></Form>")
            }
        }
    }
    _ = try script("""
        <Form name='f' default='ok' cancel='ok'>
          <VStack name='s' x='0' y='0' width='90'><Button name='ok' height='20'/></VStack>
        </Form>
        """)
}

@Test func aPanelsFormTakesNoKeys() {
    #expect(throws: UIScriptError.formKeyInPanel(form: "question", attribute: "default")) {
        try script(question, root: "<Panel width='200' height='100' edge='bottom'/>")
    }
}

@Test func theKeysPressTheirButtons() throws {
    let view = try view(question)
    #expect(view.pressFormKey(.enter) == (true, .pressed(control: "save")))
    #expect(view.pressFormKey(.escape) == (true, .pressed(control: "keep")))
}

@Test func aDefaultThatSubmitsSendsItsForm() throws {
    let view = try view("""
        <Form name='join' submit='go' default='go'><TextField name='a' \(box) text='hi'/><Button name='go' \(box)/></Form>
        """)
    #expect(view.pressFormKey(.enter) == (true, .submittedForm(form: "join", texts: ["a": "hi"])))
}

@Test func aFormWithOnlyASubmitLeavesTheKeysAlone() throws {
    let view = try view("<Form name='chat' submit='send'><Button name='send' \(box)/></Form>")
    #expect(view.pressFormKey(.enter) == (false, nil))
    #expect(view.pressFormKey(.escape) == (false, nil))
}

@Test func enterIsLeftToWhatsBeingTypedInAndEscapeIsnt() throws {
    let view = try view(question + "<TextArea name='note' \(box)/>")
    #expect(view.pressFormKey(.enter, typingIn: "note") == (false, nil))
    #expect(view.pressFormKey(.escape, typingIn: "note") == (true, .pressed(control: "keep")))
}

@Test func aDisabledButtonUsesTheKeyAndAHiddenOneDoesnt() throws {
    let view = try view(question)
    view.setDisabled(true, named: "save")
    #expect(view.pressFormKey(.enter) == (true, nil))
    view.setHidden(true, named: "save")
    #expect(view.pressFormKey(.enter) == (false, nil))
}

// Two forms side by side, as a settings window has.
private let settings = """
    <Form name='sound' default='test'><Checkbox name='mute' x='0' y='0' width='40' height='20'/><Button name='test' \(box)/></Form>
    <Form name='screen' default='apply' cancel='revert'>
      <Checkbox name='full' x='100' y='0' width='40' height='20'/>
      <Button name='apply' x='100' y='40' width='40' height='20'/><Button name='revert' x='150' y='40' width='40' height='20'/>
    </Form>
    """

@Test func withSeveralFormsTheOneInUseTakesTheKey() throws {
    let view = try view(settings)
    #expect(view.button(for: .enter) == nil)
    #expect(view.pressFormKey(.enter) == (false, nil))
    _ = view.pressButton(at: Vector2(x: 60, y: 90), origin: .zero)
    _ = view.pressButton(at: Vector2(x: 105, y: 5), origin: .zero)
    #expect(view.focusedCheckbox == "full" && view.button(for: .enter) == "apply")
    _ = view.pressButton(at: Vector2(x: 2, y: 2), origin: .zero)
    #expect(view.focusedCheckbox == "mute" && view.button(for: .enter) == "test")
    // Its own form has no cancel, so the only one there is takes Escape.
    #expect(view.button(for: .escape) == "revert")
}

@Test func onlyAFormThatsShownTakesTheKey() throws {
    let view = try view("""
        <ToolbarItem name='aTab' title='A' tab='a'/><ToolbarItem name='bTab' title='B' tab='b'/>
        <Tab name='a'><Form name='f' default='x'><Button name='x' \(box)/></Form></Tab>
        <Tab name='b'><Form name='g' default='y'><Button name='y' \(box)/></Form></Tab>
        """)
    #expect(view.button(for: .enter) == "x")
    view.setSelected(true, named: "bTab")
    #expect(view.button(for: .enter) == "y")
}
