// Drawers: what a document may say about one, and what it refuses. These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String = "", edge: String = "left", _ more: String = "", appearance: Appearance? = nil) throws -> UIScript {
    try UIScript(
        data: Data("<UIScript>\n<Drawer width='300' height='500' edge='\(edge)' \(more)/>\n\(body)\n</UIScript>".utf8),
        appearance: appearance
    )
}

private let button = "<Button name='b' x='10' y='10' width='50' height='20'/>"

// MARK: Reading

@Test func aDrawerTakesThePlaceOfAWindow() throws {
    let loaded = try script(button, "minWidth='200' minHeight='100'")
    #expect(loaded.drawer == UIScript.Drawer(edge: .left, style: nil))
    #expect(loaded.window.size == UIScript.Size(width: 300, height: 500))
    #expect(loaded.window.minSize == UIScript.Size(width: 200, height: 100))
    #expect(loaded.panelEdge == nil && loaded.shell == nil && loaded.ignoredAttributes.isEmpty)
    #expect(try script(edge: "right").drawer?.edge == .right)
}

@Test func onlyADrawerIsADrawer() throws {
    for root in ["<Window width='9' height='9'/>", "<Panel width='9' height='9' edge='top'/>", "<Shell width='9' height='9'/>"] {
        #expect(try UIScript(data: Data("<UIScript>\(root)</UIScript>".utf8)).drawer == nil)
    }
}

@Test func aDrawerTakesItsStyleFromTheDocumentOrAnAppearance() throws {
    let night = "<Style name='night' backgroundColor='#101418'/>"
    #expect(try script(night, "style='night'").drawer?.style == "night")
    let appearance = try Appearance(data: Data("<Appearance>\(night)</Appearance>".utf8))
    let loaded = try script(edge: "right", "style='night'", appearance: appearance)
    #expect(loaded.drawer == UIScript.Drawer(edge: .right, style: "night"))
    #expect(throws: UIScriptError.unknownReference(owner: "Drawer", property: "style", reference: "night")) {
        try script("", "style='night'")
    }
}

@Test func aDrawersToolbarItemsSwitchItsTabs() throws {
    let loaded = try script("""
        <ToolbarItem name='oneItem' title='One' tab='one'/><ToolbarItem name='twoItem' title='Two' tab='two'/>
        <ToolbarItem name='back' title='Back'/>
        <Tab name='one'>\(button)</Tab><Tab name='two'><Text name='t' x='0' y='0' width='9' height='9'/></Tab>
        """)
    #expect(loaded.toolbarItems.map(\.name) == ["oneItem", "twoItem", "back"])
    let view = UIView(script: loaded)
    #expect(view.isShown("b") && !view.isShown("t"))
    view.setSelected(true, named: "twoItem")
    #expect(view.isShown("t") && !view.isShown("b"))
}

@Test func everyPointOfADrawerIsItsOwn() throws {
    let view = UIView(script: try script(button))
    #expect(view.containsPoint(Vector2(x: 290, y: 490), origin: .zero))
    #expect(!view.containsPoint(Vector2(x: 310, y: 490), origin: .zero))
    #expect(!view.takesTab(view.ownKeys))
}

// MARK: Refusing

@Test(arguments: ["top", "bottom", "Left", ""])
func aDrawerIsAgainstTheLeftOrRight(edge: String) {
    #expect(throws: UIScriptError.invalidAttribute(element: "Drawer", attribute: "edge", value: edge, line: 2)) {
        try script(edge: edge)
    }
}

@Test(arguments: ["left", "right"])
func aPanelIsStillAgainstTheTopOrBottom(edge: String) {
    #expect(throws: UIScriptError.invalidAttribute(element: "Panel", attribute: "edge", value: edge, line: 1)) {
        try UIScript(data: Data("<UIScript><Panel width='9' height='9' edge='\(edge)'/></UIScript>".utf8))
    }
}

@Test func aDrawerNeedsAnEdgeAndASizeAndIgnoresAGrip() throws {
    #expect(throws: UIScriptError.missingAttribute(element: "Drawer", attribute: "edge", line: 1)) {
        try UIScript(data: Data("<UIScript><Drawer width='9' height='9'/></UIScript>".utf8))
    }
    #expect(throws: UIScriptError.missingAttribute(element: "Drawer", attribute: "height", line: 1)) {
        try UIScript(data: Data("<UIScript><Drawer width='9' edge='left'/></UIScript>".utf8))
    }
    #expect(try script("", "resizable='true'").ignoredAttributes.map(\.attribute) == ["resizable"])
}

@Test(arguments: [
    ("TitleField", "<TitleField name='title'/>"),
    ("Sidebar", "<Sidebar name='side' width='90'/><Pane name='p' title='P'/>"),
    ("Pane", "<Pane name='p' title='P'/>"),
    ("Menu", "<Menu name='m' title='M'/>"),
    ("MenuItem", "<MenuItem name='i' title='I' menu='m'/>"),
])
func aDrawerHasNoTitleSidebarOrMenus(name: String, element: String) {
    #expect(throws: UIScriptError.notAllowedInDrawer(name, line: 4)) { try script("\(button)\n\(element)") }
}

@Test func aDrawerIsADocumentsOnlyRoot() {
    #expect(throws: UIScriptError.conflictingElements(first: "Drawer", second: "Window", line: 3)) {
        try script("<Window width='9' height='9'/>")
    }
    #expect(throws: UIScriptError.duplicateElement("Drawer", line: 3)) {
        try script("<Drawer width='9' height='9' edge='left'/>")
    }
    #expect(throws: UIScriptError.unexpectedNesting("Button", line: 1)) {
        try UIScript(data: Data("<UIScript><Drawer width='9' height='9' edge='left'>\(button)</Drawer></UIScript>".utf8))
    }
}

@Test(arguments: ["default", "cancel"])
func aDrawersFormTakesNoKeys(attribute: String) {
    #expect(throws: UIScriptError.formKeyInDrawer(form: "f", attribute: attribute)) {
        try script("<Form name='f' \(attribute)='b'>\(button)</Form>")
    }
}
