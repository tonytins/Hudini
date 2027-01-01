// Instances: scenes placed in documents, how they're read, laid out, pressed, and kept private. These run
// without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

// A few files in memory. A test reads `main` with the rest beside it.
private struct Files {
    var files: [String: String]
    var appearance: Appearance?

    func load(_ body: String, root: String = "<Window width='400' height='300'/>") throws -> UIScript {
        try UIScript(data: Data(document(root, body).utf8), appearance: appearance) { path in
            guard let file = files[path] else {
                throw CocoaError(.fileReadNoSuchFile)
            }
            return Data(file.utf8)
        }
    }
}

private func document(_ root: String, _ body: String) -> String {
    "<UIScript>\n\(root)\n\(body)\n</UIScript>"
}

private func scene(_ body: String, size: String = "width='92' height='60'") -> String {
    document("<Scene \(size)/>", body)
}

private let icon = scene("""
<Image name='mail' path='art/mail.png'/><Style name='quiet' textColor='#102030'/>
<Button name='icon' x='26' y='0' width='40' height='40' image='mail'/>
<Text name='caption' x='0' y='45' width='92' height='14' style='quiet' text='Mail'/>
""")

private func at(_ x: Float, _ y: Float) -> Vector2 {
    Vector2(x: x, y: y)
}

private func rectangle(_ x: Float, _ y: Float, _ width: Float, _ height: Float) -> Rectangle {
    Rectangle(x: x, y: y, width: width, height: height)
}

/// The error reading throws, or `nil`.
private func failure(_ read: () throws -> UIScript) -> UIScriptError? {
    do {
        _ = try read()
        return nil
    } catch {
        return error as? UIScriptError
    }
}

// MARK: Reading

@Test func anInstanceBringsWhatItsSceneHasUnderItsName() throws {
    let script = try Files(files: ["icon.uix": icon]).load("""
    <Button name='first' x='0' y='0' width='10' height='10'/>
    <Instance name='mail' scene='icon.uix' x='30' y='40'/>
    <Button name='last' x='0' y='20' width='10' height='10'/>
    """)
    #expect(script.controls.map(\.name) == ["first", "mail/icon", "mail/caption", "last"])
    let mail = try #require(script.instance(named: "mail"))
    #expect(mail.contents == ["mail/icon", "mail/caption"])
    #expect(mail.size == UIScript.Size(width: 92, height: 60))
    #expect(script.role == .window)
}

@Test func aScenesResourcesStayItsOwn() throws {
    let appearance = try Appearance(data: Data("""
    <Appearance><Style name='quiet' textColor='#FFFFFF'/><Style name='shared' textColor='#ABCDEF'/></Appearance>
    """.utf8))
    let files = Files(files: ["parts/icon.uix": icon], appearance: appearance)
    let script = try files.load("""
    <Style name='quiet' textColor='#FF0000'/>
    <Text name='own' x='0' y='0' width='10' height='10' style='quiet' text='x'/>
    <Instance name='mail' scene='parts/icon.uix' x='0' y='0'/><Instance name='news' scene='./parts/icon.uix' x='0' y='0'/>
    """)
    func color(_ name: String) throws -> Color? {
        script.style(for: try #require(script.control(named: name)))?.textColor
    }
    #expect(try color("own")?.r == 255)
    #expect(try color("mail/caption")?.r == 16)
    // Both read the one scene, whose image is beside it rather than beside the window.
    #expect(script.resources.images.values.compactMap(\.path) == ["parts/art/mail.png"])
}

@Test func anAppearancesImageKeepsItsPathInAScene() throws {
    let appearance = try Appearance(data: Data("<Appearance><Image name='ok' path='look/ok.png'/></Appearance>".utf8))
    let files = Files(files: ["parts/a.uix": scene("<Button name='b' x='0' y='0' image='ok'/>")], appearance: appearance)
    let script = try files.load("<Instance name='i' scene='parts/a.uix' x='0' y='0'/>")
    #expect(script.resources.images.values.map(\.path) == ["look/ok.png"])
}

@Test func aSceneInASceneIsFoundFromTheOneThatPlacesIt() throws {
    let files = Files(files: [
        "parts/card.uix": scene("<Instance name='badge' scene='small/badge.uix' x='5' y='6'/>"),
        "parts/small/badge.uix": scene("<Instance name='dot' scene='../dot.uix' x='1' y='2'/>"),
        "parts/dot.uix": scene("<Button name='b' x='3' y='4' width='5' height='5'/>"),
    ])
    let script = try files.load("<Instance name='card' scene='parts/card.uix' x='100' y='100'/>")
    #expect(script.instances.map(\.name) == ["card", "card/badge", "card/badge/dot"])
    #expect(script.instances.map(\.scene) == ["parts/card.uix", "parts/small/badge.uix", "parts/dot.uix"])
    let view = UIView(script: script)
    #expect(view.pressButton(at: at(110, 113), origin: .zero) == .pressed(control: "card/badge/dot/b"))
}

@Test func aSceneIsReadOnceHoweverManyTimesItsPlaced() throws {
    var reads: [String] = []
    let body = (0..<5).map { "<Instance name='i\($0)' scene='icon.uix' x='0' y='0'/>" }.joined()
    let script = try UIScript(data: Data(document("<Window width='9' height='9'/>", body).utf8)) { path in
        reads.append(path)
        return Data(icon.utf8)
    }
    #expect(reads == ["icon.uix"])
    #expect(script.controls.count == 10)
}

@Test func whatASceneIgnoresSaysWhichSceneItWasIn() throws {
    let files = Files(files: ["a.uix": scene("<Button name='b' x='0' y='0' width='5' height='5' sparkle='yes'/>")])
    let script = try files.load("""
    <Text name='t' x='0' y='0' width='5' height='5' glow='no'/>
    <Instance name='one' scene='a.uix' x='0' y='0'/><Instance name='two' scene='a.uix' x='0' y='0'/>
    """)
    #expect(script.ignoredAttributes.map(\.attribute) == ["glow", "sparkle"])
    #expect(script.ignoredAttributes.map(\.scene) == [nil, "a.uix"])
}

@Test func aDocumentInAFileFindsItsScenesBesideIt() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("hudini-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder.appendingPathComponent("parts"), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data(icon.utf8).write(to: folder.appendingPathComponent("parts/icon.uix"))
    let main = folder.appendingPathComponent("main.uix")
    try Data(document("<Window width='9' height='9'/>", "<Instance name='m' scene='parts/icon.uix' x='0' y='0'/>").utf8).write(to: main)
    #expect(try UIScript(contentsOf: main).control(named: "m/icon") != nil)
}

@Test(arguments: [("a.png", "a.png"), ("./a/./b", "parts/a/b"), ("../a", "a"), ("../../a", "../a")])
func aPathStartsFromTheDocumentItsIn(path: String, resolved: String) {
    #expect(SceneReader.resolve(path, from: path == "a.png" ? nil : "parts/card.uix") == resolved)
}

// MARK: Refusing

@Test func anInstanceNeedsAWayToReadScenes() {
    let data = Data(document("<Window width='9' height='9'/>", "<Instance name='m' scene='a.uix' x='0' y='0'/>").utf8)
    let error = failure { try UIScript(data: data) }
    #expect(error == .noSceneLoader(scene: "a.uix", line: 3))
}

@Test func aSceneThatCantBeReadIsNamed() {
    let files = Files(files: [
        "window.uix": document("<Window width='9' height='9'/>", ""),
        "broken.uix": "<UIScript><Scene",
        "bad.uix": scene("<Button name='b' x='0' y='0' width='5' height='5' style='none'/>"),
        "outer.uix": scene("<Instance name='i' scene='bad.uix' x='0' y='0'/>"),
        "lost.uix": scene("\n<Instance name='i' scene='nowhere.uix' x='0' y='0'/>"),
    ])
    func place(_ path: String) -> UIScriptError? {
        failure { try files.load("<Instance name='m' scene='\(path)' x='0' y='0'/>") }
    }
    guard case .unreadableScene("missing.uix", reason: _, line: 3)? = place("missing.uix") else {
        Issue.record("A missing file wasn't reported.")
        return
    }
    #expect(place("window.uix") == .notAScene("window.uix", line: 3))
    guard case .inScene("broken.uix", _)? = place("broken.uix") else {
        Issue.record("A malformed scene wasn't reported.")
        return
    }
    // The file with the mistake, however deep.
    let unknown = UIScriptError.unknownReference(owner: "b", property: "style", reference: "none")
    #expect(place("bad.uix") == .inScene("bad.uix", unknown))
    #expect(place("outer.uix") == .inScene("bad.uix", unknown))
    guard case .inScene("lost.uix", .unreadableScene("nowhere.uix", reason: _, line: 4))? = place("lost.uix") else {
        Issue.record("The scene that names a missing file wasn't reported.")
        return
    }
    #expect(place("bad.uix")?.localizedDescription.contains("'bad.uix'") == true)
}

@Test(arguments: ["/etc/a.uix", "https://a.example/a.uix", "C:\\a.uix", ""])
func aSceneFromElsewhereIsRefused(path: String) {
    let error = failure { try Files(files: [:]).load("<Instance name='m' scene='\(path)' x='0' y='0'/>") }
    #expect(error != nil)
}

@Test func aSceneCantBeInsideItself() {
    let files = Files(files: [
        "a.uix": scene("<Instance name='i' scene='b.uix' x='0' y='0'/>"),
        "b.uix": scene("<Instance name='i' scene='./a.uix' x='0' y='0'/>"),
    ])
    let error = failure { try files.load("<Instance name='m' scene='a.uix' x='0' y='0'/>") }
    #expect(error == .inScene("b.uix", .recursiveScene(["a.uix", "b.uix", "a.uix"], line: 3)))
}

@Test(arguments: [false, true])
func scenesOnlyGoSoDeep(isReadFromTheInsideFirst: Bool) {
    // Each places the next, and the last has nothing in it.
    func files(_ count: Int) -> Files {
        Files(files: Dictionary(uniqueKeysWithValues: (1...count).map { index in
            ("\(index)", scene(index == count ? "" : "<Instance name='i' scene='\(index + 1)' x='0' y='0'/>"))
        }))
    }
    let most = UIScript.Instance.maximumDepth
    // Reading a scene near the document first doesn't let it go deeper later.
    let body = (isReadFromTheInsideFirst ? "<Instance name='half' scene='9' x='0' y='0'/>" : "")
        + "<Instance name='m' scene='1' x='0' y='0'/>"
    let allowed = failure { try files(most).load(body) }
    let tooDeep = failure { try files(most + 1).load(body) }
    #expect(allowed == nil)
    #expect(tooDeep != nil)
}

@Test func aDocumentCantGrowWithoutEnd() {
    // Ten of ten of ten of ten: a few short files, and ten thousand buttons.
    func tenOf(_ path: String) -> String {
        scene((0..<10).map { "<Instance name='i\($0)' scene='\(path)' x='0' y='0'/>" }.joined())
    }
    let files = Files(files: [
        "a": tenOf("b"), "b": tenOf("c"), "c": tenOf("d"), "d": scene("<Button name='b' x='0' y='0' width='1' height='1'/>"),
    ])
    let body = (0..<10).map { "<Instance name='i\($0)' scene='a' x='0' y='0'/>" }.joined()
    let error = failure { try files.load(body) }
    #expect(error == .tooManyParts(line: 3))
}

@Test func aNameCantHaveASlash() {
    let body = "<Button name='mail/icon' x='0' y='0' width='1' height='1'/>"
    let error = failure { try Files(files: [:]).load(body) }
    #expect(error == .nameWithSlash("mail/icon", line: 3))
}

@Test func aPageOrFormCantReachAnotherThroughAnInstance() {
    let files = Files(files: [
        "page": scene("<Scroll name='p' x='0' y='0' width='9' height='9'/>"),
        "form": scene("<Form name='f'><TextField name='t' x='0' y='0' width='9' height='9'/></Form>"),
        "around": scene("<Instance name='i' scene='page' x='0' y='0'/>"),
    ])
    func place(_ path: String, in container: String) -> UIScriptError? {
        failure { try files.load(container.replacingOccurrences(of: "*", with: "<Instance name='m' scene='\(path)' x='0' y='0'/>")) }
    }
    let scroll = "<Scroll name='s' x='0' y='0' width='99' height='99'>*</Scroll>"
    let form = "<Form name='g'>*</Form>"
    #expect(place("page", in: scroll) == .nestedByInstance("Scroll", instance: "m", scene: "page", line: 3))
    #expect(place("around", in: scroll) == .nestedByInstance("Scroll", instance: "m", scene: "around", line: 3))
    #expect(place("form", in: form) == .nestedByInstance("Form", instance: "m", scene: "form", line: 3))
    #expect(place("form", in: scroll) == nil)
    #expect(place("page", in: form) == nil)
}

@Test(arguments: [
    "<Instance name='m' scene='icon.uix'/>",
    "<Instance scene='icon.uix' x='0' y='0'/>",
    "<Instance name='m' x='0' y='0'/>",
    "<Instance name='m' scene='icon.uix' x='0' y='0' width='-4'/>",
    "<Instance name='m' scene='icon.uix' x='0' y='0' tab='t'/>",
    "<Instance name='m' scene='icon.uix' x='0' y='0' pane='p'/>",
    "<Instance name='m' scene='icon.uix' x='0' y='0'><Text name='t' x='0' y='0' width='1' height='1'/></Instance>",
    "<Instance name='m' scene='icon.uix' x='0' y='0'/><Text name='m' x='0' y='0' width='1' height='1'/>",
    "<Grid name='g' x='0' y='0' width='99' height='99' cellWidth='99' cellHeight='99'><Instance name='m' scene='icon.uix' x='0'/></Grid>",
    "<VStack name='s' x='0' y='0' width='99'><Instance name='m' scene='icon.uix' x='0' y='0'/></VStack>",
])
func aBadInstanceIsRefused(body: String) {
    let error = failure { try Files(files: ["icon.uix": icon]).load(body) }
    #expect(error != nil)
}

// MARK: Laying out

private let anchored = scene("""
<Button name='corner' x='0' y='0' width='20' height='10' edgeOffsetRight='4' edgeOffsetBottom='6'/>
""", size: "width='100' height='50' minWidth='80' minHeight='40'")

@Test func aSceneIsMeasuredFromItsInstance() throws {
    let files = Files(files: ["a": anchored])
    let view = UIView(script: try files.load("""
    <Instance name='own' scene='a' x='10' y='20'/>
    <Instance name='wide' scene='a' x='10' y='20' width='200' height='80'/>
    <Instance name='tiny' scene='a' x='10' y='20' width='30' height='10'/>
    """))
    let corner = at(1000, 0)
    #expect(view.bounds(named: "own", at: corner) == rectangle(1010, 20, 100, 50))
    #expect(view.rectangle(of: "own/corner", at: corner) == rectangle(1086, 54, 20, 10))
    #expect(view.rectangle(of: "wide/corner", at: corner) == rectangle(1186, 84, 20, 10))
    // Below the scene's least size, it runs past the instance rather than into itself.
    #expect(view.rectangle(of: "tiny/corner", at: corner) == rectangle(1066, 44, 20, 10))
}

@Test func anInstanceStretchesWithTheWindow() throws {
    let view = UIView(script: try Files(files: ["a": anchored]).load(
        "<Instance name='i' scene='a' x='0' y='0' edgeOffsetLeft='10' edgeOffsetRight='10'/>"
    ))
    #expect(view.rectangle(of: "i/corner", at: .zero)?.x == 366)
    view.setWindowSize(at(600, 300))
    #expect(view.rectangle(of: "i/corner", at: .zero)?.x == 566)
}

private let row = scene("""
<VStack name='s' x='0' y='0' width='10' edgeOffsetLeft='0' edgeOffsetRight='0'>
<Button name='b' height='20'/><Button name='c' height='20'/></VStack>
""", size: "width='100' height='50'")

@Test func aStackGivesInstancesTheirPlacesAndWidths() throws {
    let view = UIView(script: try Files(files: ["row": row]).load("""
    <VStack name='list' x='10' y='10' width='300' spacing='5'>
    <Instance name='one' scene='row'/><Instance name='two' scene='row' width='60' height='30'/><Button name='after' height='9'/>
    </VStack>
    """))
    #expect(view.bounds(named: "one", at: .zero) == rectangle(10, 10, 300, 50))
    #expect(view.bounds(named: "two", at: .zero) == rectangle(10, 65, 60, 30))
    #expect(view.bounds(named: "after", at: .zero)?.y == 100)
    // The stack inside each is as wide as the one outside made it.
    #expect(view.rectangle(of: "one/b", at: .zero) == rectangle(10, 10, 300, 20))
    #expect(view.rectangle(of: "two/c", at: .zero) == rectangle(10, 93, 60, 20))
    view.setHidden(true, named: "one")
    #expect(view.bounds(named: "two", at: .zero)?.y == 10)
    #expect(view.rectangle(of: "two/b", at: .zero)?.y == 10)
}

@Test func aGridGivesAnInstanceACell() throws {
    let view = UIView(script: try Files(files: ["row": row]).load("""
    <Grid name='g' x='10' y='10' width='210' height='40' cellWidth='100' cellHeight='40' spacing='10'>
    <Button name='plain'/><Instance name='i' scene='row'/></Grid>
    <Button name='after' x='0' y='200' width='5' height='5'/>
    """))
    #expect(view.bounds(named: "i", at: .zero) == rectangle(120, 10, 100, 40))
    #expect(view.rectangle(of: "i/b", at: .zero) == rectangle(120, 10, 100, 20))
    #expect(view.script.controls.map(\.name) == ["g", "plain", "i/b", "i/c", "after"])
}

@Test func aPageScrollsInstancesAndIsAsLongAsTheyNeed() throws {
    let rows = (0..<6).map { "<Instance name='r\($0)' scene='row' x='10' y='\(10 + ($0 * 50))' width='80'/>" }.joined()
    let view = UIView(script: try Files(files: ["row": row]).load(
        "<Scroll name='page' x='0' y='0' width='200' height='100'>\(rows)</Scroll>"
    ))
    #expect(view.isTooLong("page"))
    view.setScrollOffset(50, named: "page")
    #expect(view.rectangle(of: "r1/b", at: .zero) == rectangle(10, 10, 80, 20))
    #expect(view.pressButton(at: at(20, 20), origin: .zero) == .pressed(control: "r1/b"))
    view.scrollIntoView("r5")
    #expect((view.bounds(named: "r5", at: .zero)?.y ?? 999) <= 50)
}

@Test func aSceneCanHaveAPageOfItsOwn() throws {
    let list = scene("""
    <Scroll name='page' x='0' y='0' width='10' height='40' edgeOffsetLeft='0' edgeOffsetRight='0'>
    <VStack name='s' spacing='0' x='0' y='0' width='10' edgeOffsetLeft='0' edgeOffsetRight='0'>
    \((0..<5).map { "<Button name='b\($0)' height='20'/>" }.joined())</VStack></Scroll>
    """, size: "width='100' height='40'")
    let view = UIView(script: try Files(files: ["list": list]).load("""
    <VStack name='s' spacing='0' x='0' y='0' width='300'><Instance name='a' scene='list'/><Instance name='b' scene='list'/></VStack>
    """))
    // Its width comes through two layouts, less the bar.
    let width = try #require(view.rectangle(of: "b/b0", at: .zero)?.width)
    #expect(width == 300 - ScrollBar().width)
    #expect(view.wheelTarget(at: at(20, 60), origin: .zero, movement: -1, time: 1) == "b/page")
    view.scroll("b/page", to: 20)
    #expect(view.pressButton(at: at(20, 50), origin: .zero) == .pressed(control: "b/b1"))
    #expect(view.pressButton(at: at(20, 10), origin: .zero) == .pressed(control: "a/b0"))
}

@Test func theFittingHeightCountsAnInstance() throws {
    let view = UIView(script: try Files(files: ["a": anchored]).load("""
    <Instance name='i' scene='a' x='0' y='20'/><Instance name='low' scene='a' x='0' y='0' edgeOffsetBottom='0'/>
    """))
    // What's pinned inside an instance stays with it, and an instance pinned to the window moves.
    #expect(view.fittingHeight(margin: 5) == 75)
}

// MARK: Pressing

@Test func aPressLandsOnWhatIsDrawnLast() throws {
    let square = scene("<Button name='b' x='0' y='0' width='40' height='40'/>", size: "width='40' height='40'")
    let view = UIView(script: try Files(files: ["a": square]).load("""
    <Button name='under' x='0' y='0' width='100' height='100'/>
    <Instance name='i' scene='a' x='0' y='0'/>
    <Button name='over' x='0' y='0' width='20' height='20'/>
    """))
    #expect(view.pressButton(at: at(10, 10), origin: .zero) == .pressed(control: "over"))
    #expect(view.pressButton(at: at(30, 30), origin: .zero) == .pressed(control: "i/b"))
    #expect(view.pressButton(at: at(60, 60), origin: .zero) == .pressed(control: "under"))
    view.setHidden(true, named: "i")
    #expect(view.pressButton(at: at(30, 30), origin: .zero) == .pressed(control: "under"))
}

@Test func aButtonOverAnInstancesPageKeepsThePress() throws {
    let list = scene("""
    <Scroll name='page' x='0' y='0' width='100' height='40'>
    <Button name='long' x='0' y='0' width='60' height='200'/></Scroll>
    """, size: "width='100' height='40'")
    let view = UIView(script: try Files(files: ["list": list]).load(
        "<Instance name='i' scene='list' x='0' y='0'/><Button name='over' x='80' y='0' width='40' height='40'/>"
    ))
    #expect(view.pressButton(at: at(95, 20), origin: .zero) == .pressed(control: "over"))
    #expect(!view.updatePageBar(pointer: at(95, 20), isPressed: true, isDown: true, time: 1, origin: .zero))
    view.setHidden(true, named: "over")
    #expect(view.updatePageBar(pointer: at(95, 20), isPressed: true, isDown: true, time: 1, origin: .zero))
}

@Test func layersGoInTheOrderTheyDraw() throws {
    let files = Files(files: ["icon.uix": icon, "two": scene("""
    <Instance name='first' scene='icon.uix' x='0' y='0'/><Box name='back' x='0' y='0' width='9' height='9'/>
    """)])
    let layers = Layers(of: try files.load("""
    <Instance name='a' scene='two' x='0' y='0'/><Button name='b' x='0' y='0' width='9' height='9'/>
    <Instance name='c' scene='icon.uix' x='0' y='0'/>
    """))
    func names(_ layer: String?) -> [String] {
        layers[layer].items.map { item in
            switch item {
            case let .control(control): control.name
            case let .instance(instance): instance.name
            }
        }
    }
    #expect(names(nil) == ["a", "b", "c"])
    #expect(names("a") == ["a/first"])
    #expect(names("a/first") == ["a/first/icon", "a/first/caption"])
    // A scene's background goes with it, not under the whole window.
    #expect(layers.outermost.boxes.isEmpty && layers["a"].boxes.map(\.name) == ["a/back"])
    #expect(layers.depth(of: "a/first/icon") == 2 && layers.depth(of: "b") == 0)
}

@Test func tabGoesThroughInstancesInOrder() throws {
    let view = UIView(script: try Files(files: ["icon.uix": icon]).load("""
    <Button name='first' x='0' y='0' width='9' height='9'/><Instance name='mail' scene='icon.uix' x='0' y='0'/>
    <Button name='last' x='0' y='0' width='9' height='9'/>
    """))
    var stops: [String?] = []
    for _ in 0..<4 {
        _ = view.moveFocus(.forward)
        stops.append(view.focusedControl)
    }
    #expect(stops == ["first", "mail/icon", "last", "first"])
}

@Test func aFormTakesInTheFieldsOfItsInstances() throws {
    let field = scene("<TextField name='field' x='0' y='0' width='90' height='20' text='Otter'/>")
    let files = Files(files: ["field": field, "card": scene("""
    <Form name='form' submit='go'><Instance name='who' scene='field' x='0' y='0'/>
    <Button name='go' x='0' y='30' width='20' height='20'/></Form>
    """)])
    let outer = UIView(script: try files.load("""
    <Form name='form' submit='go'><Instance name='who' scene='field' x='0' y='0'/>
    <Button name='go' x='0' y='30' width='20' height='20'/></Form>
    """))
    #expect(outer.pressButton(at: at(5, 35), origin: .zero) == .submittedForm(form: "form", texts: ["who/field": "Otter"]))
    let inner = UIView(script: try files.load("<Instance name='card' scene='card' x='0' y='0'/>"))
    #expect(inner.pressButton(at: at(5, 35), origin: .zero)
        == .submittedForm(form: "card/form", texts: ["card/who/field": "Otter"]))
}

@Test func anInstanceShowsWithItsTab() throws {
    let view = UIView(script: try Files(files: ["icon.uix": icon]).load("""
    <ToolbarItem name='one' title='One' tab='a'/><ToolbarItem name='two' title='Two' tab='b'/>
    <Tab name='a'/><Tab name='b'><Instance name='mail' scene='icon.uix' x='0' y='0'/></Tab>
    """))
    #expect(!view.isShown("mail/icon"))
    view.setSelected(true, named: "two")
    #expect(view.isShown("mail/icon"))
}

// MARK: Keeping it private

private let everything = scene("""
<Text name='text' x='0' y='0' width='9' height='9' text='T'/><TextField name='field' x='0' y='0' width='9' height='9'/>
<TextArea name='area' x='0' y='0' width='9' height='9'/><List name='list' x='0' y='0' width='9' height='9'/>
<Slider name='slider' x='0' y='0' width='9' height='9'/><Popup name='popup' x='0' y='0' width='9' height='9'/>
<Button name='button' x='0' y='0' width='9' height='9'/>
<Scroll name='page' x='0' y='0' width='40' height='40'><Button name='long' x='0' y='0' width='9' height='900'/></Scroll>
""")

@Test func aGameReadsNothingInsideAnInstance() throws {
    let view = UIView(script: try Files(files: ["all": everything]).load("<Instance name='i' scene='all' x='0' y='0'/>"))
    #expect(view.bounds(named: "i/text", at: .zero) == nil)
    #expect(view.text(named: "i/text") == nil)
    #expect(view.list(named: "i/list") == nil)
    #expect(view.textField(named: "i/field") == nil)
    #expect(view.textArea(named: "i/area") == nil)
    #expect(view.value(named: "i/slider") == nil)
    #expect(view.rows(named: "i/popup") == nil)
    #expect(view.scrollOffset(named: "i/page") == nil)
}

@Test func aGameChangesNothingInsideAnInstance() throws {
    let view = UIView(script: try Files(files: ["all": everything]).load("<Instance name='i' scene='all' x='0' y='0'/>"))
    let before = view.snapshot(at: .zero)
    view.setText("Changed", named: "i/text")
    view.setText("Changed", named: "i/field")
    view.setValue(1, named: "i/slider")
    view.setRows([PopupRow(name: "r", title: "R")], named: "i/popup")
    view.setPicked("r", named: "i/popup")
    view.setHidden(true, named: "i/text")
    view.setDisabled(true, named: "i/button")
    view.setSelected(true, named: "i/button")
    view.setBounds(rectangle(1, 2, 3, 4), named: "i/button")
    view.setScrollOffset(40, named: "i/page")
    view.scrollIntoView("i/long")
    #expect(!view.setStyle("danger", named: "i/button"))
    #expect(!view.focus(named: "i/button"))
    #expect(view.snapshot(at: .zero) == before)
    #expect(before.map(\.name).contains("i/button"))
}

@Test func anInstanceIsTheGamesToHideMoveAndDisable() throws {
    let view = UIView(script: try Files(files: ["icon.uix": icon]).load("<Instance name='mail' scene='icon.uix' x='0' y='0'/>"))
    view.setBounds(rectangle(100, 100, 92, 60), named: "mail")
    #expect(view.pressButton(at: at(130, 110), origin: .zero) == .pressed(control: "mail/icon"))
    view.setDisabled(true, named: "mail")
    #expect(view.isDisabled(named: "mail"))
    #expect(view.pressButton(at: at(130, 110), origin: .zero) == nil)
    #expect(view.snapshot(at: .zero).allSatisfy { $0.isDisabled })
    #expect(!view.moveFocus(.forward))
    view.setDisabled(false, named: "mail")
    view.setHidden(true, named: "mail")
    #expect(!view.containsPoint(at(130, 110), origin: .zero))
    #expect(view.snapshot(at: .zero).allSatisfy { !$0.isShown })
}
