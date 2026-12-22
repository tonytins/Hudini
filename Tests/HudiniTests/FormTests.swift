// Forms: what a document may say about one, and that its controls stay where they are. These read
// documents and run without a window.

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
