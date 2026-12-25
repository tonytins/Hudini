// Shells: what a document may say about one, what it refuses, and what a modal one takes from the game.
// These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String = "", shell: String = "", appearance: Appearance? = nil) throws -> UIScript {
    try UIScript(
        data: Data("<UIScript>\n<Shell width='400' height='300' \(shell)/>\n\(body)\n</UIScript>".utf8),
        appearance: appearance
    )
}

private let button = "<Button name='b' x='10' y='10' width='50' height='20'/>"

// MARK: Reading

@Test func everythingIsFoundByItsOwnName() throws {
    let loaded = try script("""
        <Scroll name='page' x='1' y='1' width='300' height='200'>
          <VStack name='column' x='2' y='2' width='90'><Text name='words' height='9' text='Hi'/></VStack>
        </Scroll>
        <Box name='frame' x='3' y='3' width='30' height='30'/>
        <Visual name='space' x='4' y='4' width='40' height='40'/>
        \(button)
        """)
    let names = ["page", "column", "words", "frame", "space", "b", "nobody"]
    #expect(names.filter { loaded.control(named: $0)?.name == $0 } == ["words", "b"])
    #expect(names.filter { loaded.visual(named: $0)?.name == $0 } == ["space"])
    #expect(names.filter { loaded.box(named: $0)?.name == $0 } == ["frame"])
    #expect(names.filter { loaded.stack(named: $0)?.name == $0 } == ["column"])
    #expect(names.filter { loaded.scroll(named: $0)?.name == $0 } == ["page"])
    #expect(names.map { loaded.frame(named: $0)?.x } == [1, 2, 0, 3, 4, 10, nil])
}

@Test func aShellTakesThePlaceOfAWindow() throws {
    let loaded = try script(button, shell: "minWidth='200' minHeight='100'")
    #expect(loaded.shell == UIScript.Shell(isModal: false, style: nil))
    #expect(loaded.window.size == UIScript.Size(width: 400, height: 300))
    #expect(loaded.window.minSize == UIScript.Size(width: 200, height: 100))
    #expect(loaded.panelEdge == nil && loaded.ignoredAttributes.isEmpty)
}

@Test func onlyAShellIsAShell() throws {
    for root in ["<Window width='9' height='9'/>", "<Panel width='9' height='9' edge='top'/>", "<StatusItem name='s' title='S'/>"] {
        #expect(try UIScript(data: Data("<UIScript>\(root)</UIScript>".utf8)).shell == nil)
    }
}

@Test func aShellSaysWhetherItsModal() throws {
    #expect(try script(shell: "modal='true'").shell?.isModal == true)
    #expect(try script(shell: "modal='false'").shell?.isModal == false)
    #expect(throws: UIScriptError.invalidAttribute(element: "Shell", attribute: "modal", value: "yes", line: 2)) {
        try script(shell: "modal='yes'")
    }
}

@Test func aShellTakesItsStyleFromTheDocumentOrAnAppearance() throws {
    let night = "<Style name='night' backgroundColor='#101418'/>"
    #expect(try script(night, shell: "style='night'").shell?.style == "night")
    let appearance = try Appearance(data: Data("<Appearance>\(night)</Appearance>".utf8))
    let loaded = try script(shell: "style='night' modal='true'", appearance: appearance)
    #expect(loaded.shell == UIScript.Shell(isModal: true, style: "night"))
    #expect(throws: UIScriptError.unknownReference(owner: "Shell", property: "style", reference: "night")) { try script(shell: "style='night'") }
}

@Test func aShellHasAWindowsToolbarTabsSidebarAndMenus() throws {
    let loaded = try script("""
        <ToolbarItem name='aboutItem' title='About' tab='about'/><ToolbarItem name='creditsItem' title='Credits' tab='credits'/>
        <ToolbarItem name='back' title='Back'/>
        <Tab name='about'>\(button)</Tab><Tab name='credits'><Text name='t' x='0' y='0' width='9' height='9'/></Tab>
        <Menu name='game' title='Game'><MenuItem name='quit' title='Quit'/></Menu>
        """)
    #expect(loaded.toolbarItems.map(\.name) == ["aboutItem", "creditsItem", "back"])
    #expect(loaded.tabs.map(\.name) == ["about", "credits"])
    #expect(loaded.menus.map(\.name) == ["game"])
    let view = UIView(script: loaded)
    view.setSelected(true, named: "creditsItem")
    #expect(view.isShown("t") && !view.isShown("b"))

    let panes = try script("<Sidebar name='side' width='90'/><Pane name='one' title='One'>\(button)</Pane>")
    #expect(panes.sidebar?.panes.map(\.name) == ["one"])
}

// MARK: Refusing

@Test func aShellHasNoTitleToEdit() {
    #expect(throws: UIScriptError.notAllowedInShell("TitleField", line: 4)) {
        try script("\(button)\n<TitleField name='title'/>")
    }
}

@Test func aShellIsADocumentsOnlyRoot() {
    #expect(throws: UIScriptError.conflictingElements(first: "Shell", second: "Window", line: 3)) {
        try script("<Window width='9' height='9'/>")
    }
    #expect(throws: UIScriptError.conflictingElements(first: "Shell", second: "Panel", line: 3)) {
        try script("<Panel width='9' height='9' edge='top'/>")
    }
    #expect(throws: UIScriptError.duplicateElement("Shell", line: 3)) {
        try script("<Shell width='9' height='9'/>")
    }
}

@Test func aWindowNeverGoesInsideAShell() {
    let nested = "<UIScript><Shell width='9' height='9'><Window width='5' height='5'/></Shell></UIScript>"
    #expect(throws: UIScriptError.unexpectedNesting("Window", line: 1)) { try UIScript(data: Data(nested.utf8)) }
}

@Test func aShellNeedsASizeAndIgnoresAGrip() throws {
    #expect(throws: UIScriptError.missingAttribute(element: "Shell", attribute: "height", line: 1)) {
        try UIScript(data: Data("<UIScript><Shell width='9'/></UIScript>".utf8))
    }
    let loaded = try script(shell: "resizable='true'")
    #expect(!loaded.window.isResizable)
    #expect(loaded.ignoredAttributes.map(\.attribute) == ["resizable"])
}

@Test(arguments: ["default", "cancel"])
func onlyAModalShellsFormTakesKeys(attribute: String) throws {
    let form = "<Form name='f' \(attribute)='b'>\(button)</Form>"
    #expect(throws: UIScriptError.formKeyInShell(form: "f", attribute: attribute)) { try script(form) }
    _ = try script(form, shell: "modal='true'")
}

// MARK: Clicks and keys

@Test func aHUDLeavesTheGameWhatItDoesNotShow() throws {
    let view = UIView(script: try script(button))
    #expect(view.containsPoint(Vector2(x: 20, y: 20), origin: .zero))
    #expect(!view.containsPoint(Vector2(x: 200, y: 200), origin: .zero))
    #expect(!view.takesTab(view.ownKeys))
}

@Test func aModalShellTakesEveryClickAndTab() throws {
    let view = UIView(script: try script(button, shell: "modal='true'"))
    view.setWindowSize(Vector2(x: 800, y: 600))
    #expect(view.containsPoint(Vector2(x: 790, y: 590), origin: .zero))
    #expect(view.takesTab(view.ownKeys))
}

@Test func aFilledShellCoversTheGame() throws {
    let view = UIView(script: try script("<Style name='s' backgroundColor='#000000'/>", shell: "style='s'"))
    #expect(view.containsPoint(Vector2(x: 200, y: 200), origin: .zero))
    #expect(!view.takesTab(view.ownKeys))
}
