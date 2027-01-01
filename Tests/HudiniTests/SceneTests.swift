// Scenes: what a document may say about one, and what it refuses. These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String = "", scene: String = "") throws -> UIScript {
    try UIScript(data: Data("<UIScript>\n<Scene width='92' height='60' \(scene)/>\n\(body)\n</UIScript>".utf8))
}

private let button = "<Button name='b' x='10' y='10' width='50' height='20'/>"

// MARK: What a document is

@Test(arguments: [
    ("<Scene width='9' height='8'/>", UIScript.Role.scene),
    ("<Window width='9' height='8'/>", .window),
    ("<Panel width='9' height='8' edge='top'/>", .panel(UIScript.Panel(edge: .top, style: nil))),
    ("<Drawer width='9' height='8' edge='right'/>", .drawer(UIScript.Drawer(edge: .right, style: nil))),
    ("<Shell width='9' height='8' modal='true'/>", .shell(UIScript.Shell(isModal: true, style: nil))),
    ("<StatusItem name='s' title='S'/>", .statusItem(UIScript.StatusItem(name: "s", title: "S", image: nil))),
])
func aDocumentSaysWhatItIs(root: String, role: UIScript.Role) throws {
    let loaded = try UIScript(data: Data("<UIScript>\(root)</UIScript>".utf8))
    #expect(loaded.role == role)
    // Each kind's own part is there for that kind alone.
    let parts = [loaded.panelEdge != nil, loaded.drawer != nil, loaded.shell != nil, loaded.statusItem != nil]
    #expect(parts.filter { $0 }.count == (role == .scene || role == .window ? 0 : 1))
}

@Test func anAppearanceKeepsADocumentsRole() throws {
    let appearance = try Appearance(data: Data("<Appearance><Style name='night' backgroundColor='#101418'/></Appearance>".utf8))
    let panel = "<UIScript><Panel width='9' height='8' edge='top' style='night'/></UIScript>"
    #expect(try UIScript(data: Data(panel.utf8), appearance: appearance).panelStyle == "night")
}

@Test func aSceneHasASizeAndWhatsInIt() throws {
    let loaded = try script(button, scene: "minWidth='40' minHeight='30'")
    #expect(loaded.window.size == UIScript.Size(width: 92, height: 60))
    #expect(loaded.window.minSize == UIScript.Size(width: 40, height: 30))
    #expect(!loaded.window.isResizable && loaded.ignoredAttributes.isEmpty)
    #expect(loaded.control(named: "b") != nil)
}

@Test func aSceneShowsWhereItsPutAndTakesOnlyItsOwnClicks() throws {
    let view = UIView(script: try script(button))
    let corner = Vector2(x: 100, y: 200)
    #expect(view.bounds(named: "b", at: corner) == Rectangle(x: 110, y: 210, width: 50, height: 20))
    #expect(view.containsPoint(Vector2(x: 115, y: 215), origin: corner))
    #expect(!view.containsPoint(Vector2(x: 105, y: 205), origin: corner))
    #expect(view.pressButton(at: Vector2(x: 115, y: 215), origin: corner) == .pressed(control: "b"))
}

// MARK: Refusing

@Test(arguments: [
    ("ToolbarItem", "<ToolbarItem name='i' title='I'/>"),
    ("Tab", "<Tab name='t'/>"),
    ("TitleField", "<TitleField name='title'/>"),
    ("Sidebar", "<Sidebar name='side' width='90'/>"),
    ("Pane", "<Pane name='p' title='P'/>"),
    ("Menu", "<Menu name='m' title='M'/>"),
    ("MenuItem", "<MenuItem name='i' title='I' menu='m'/>"),
])
func aSceneHasNoBarSidebarOrMenus(name: String, element: String) {
    #expect(throws: UIScriptError.notAllowedInScene(name, line: 4)) { try script("\(button)\n\(element)") }
}

@Test func aSceneIsADocumentsOnlyRoot() {
    #expect(throws: UIScriptError.conflictingElements(first: "Scene", second: "Window", line: 3)) {
        try script("<Window width='9' height='9'/>")
    }
    #expect(throws: UIScriptError.duplicateElement("Scene", line: 3)) { try script("<Scene width='9' height='9'/>") }
    #expect(throws: UIScriptError.unexpectedNesting("Button", line: 1)) {
        try UIScript(data: Data("<UIScript><Scene width='9' height='9'>\(button)</Scene></UIScript>".utf8))
    }
}

@Test func aSceneNeedsASizeAndIgnoresWhatOthersTake() throws {
    #expect(throws: UIScriptError.missingAttribute(element: "Scene", attribute: "height", line: 1)) {
        try UIScript(data: Data("<UIScript><Scene width='9'/></UIScript>".utf8))
    }
    let loaded = try script(scene: "resizable='true' style='night' modal='true'")
    #expect(Set(loaded.ignoredAttributes.map(\.attribute)) == ["resizable", "style", "modal"])
}

@Test(arguments: ["default", "cancel"])
func aScenesFormTakesNoKeys(attribute: String) {
    #expect(throws: UIScriptError.formKeyInScene(form: "f", attribute: attribute)) {
        try script("<Form name='f' \(attribute)='b'>\(button)</Form>")
    }
}
