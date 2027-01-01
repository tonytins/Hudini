// Instances that repeat: a scene placed once for each row the game gives. These run without a window.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func document(_ root: String, _ body: String) -> String {
    "<UIScript>\n\(root)\n\(body)\n</UIScript>"
}

private func scene(_ body: String) -> String {
    document("<Scene width='80' height='20'/>", body)
}

private func load(_ body: String, _ files: [String: String] = files) throws -> UIScript {
    try UIScript(data: Data(document("<Window width='400' height='300'/>", body).utf8)) { path in
        guard let file = files[path] else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        return Data(file.utf8)
    }
}

private func failure(_ body: String, _ files: [String: String] = files) -> UIScriptError? {
    do {
        _ = try load(body, files)
        return nil
    } catch {
        return error as? UIScriptError
    }
}

private func apps(_ scene: String = "app", _ sets: String = "", name: String = "apps") -> String {
    "<Instance name='\(name)' scene='\(scene)' repeats='true'>\(sets)</Instance>"
}

private func column(_ body: String, _ name: String = "column") -> String {
    "<VStack name='\(name)' x='10' y='10' width='100' spacing='4'>\(body)</VStack>"
}

nonisolated private func rows(_ names: String...) -> [SceneRow] {
    names.map { SceneRow(name: $0) }
}

private let app = scene("""
<Image name='icon' path='icon.png'/><Style name='plain' textColor='#101010'/>
<Property name='title' sets='text.text'/><Property name='words' sets='field.text'/><Property name='amount' sets='slider.value'/>
<Property name='on' sets='check.selected'/><Property name='usable' sets='button.enabled'/><Property name='look' sets='text.style'/>
<Property name='badge' sets='badge.shown'/>
<Button name='button' x='0' y='0' width='20' height='20' image='icon'/><Text name='text' x='20' y='0' width='40' height='10' text='Untitled'/>
<TextField name='field' x='20' y='10' width='40' height='10'/><Checkbox name='check' x='60' y='0' width='10' height='10'/>
<Slider name='slider' x='60' y='10' width='20' height='10' maxValue='10'/><Box name='badge' x='0' y='0' width='4' height='4'/>
""")

// A group of apps, which its own document repeats.
private let group = scene("""
<Property name='heading' sets='heading.text'/><Property name='apps' sets='apps.rows'/>
<VStack name='inner' x='0' y='0' width='80'><Text name='heading' height='10'/>\(apps())</VStack>
""")

private let files = [
    "app": app, "group": group,
    "form": scene("<Form name='form'/>"), "page": scene("<Scroll name='page' x='0' y='0' width='9' height='9'/>"),
    "nest": scene("<HStack name='h' x='0' y='0' width='50'>\(apps("form"))</HStack>"),
]

private func view(_ body: String = column(apps())) throws -> UIView {
    UIView(script: try load(body))
}

private func top(_ view: UIView, _ name: String) -> Float? {
    view.bounds(named: name, at: .zero)?.y
}

// MARK: Placing

@Test func aRepeatingInstanceStartsWithNoRows() throws {
    let script = try load(column(apps()))
    #expect(script.instances.isEmpty && script.controls.isEmpty)
    #expect(script.repeaters.map(\.name) == ["apps"] && script.repeater(named: "apps")?.scene == "app")
    #expect(script.repeater(named: "apps")?.properties.map(\.name).first == "title")
    // Its pictures load with the rest, before there's a row to show them.
    #expect(script.resources.images["app/icon"]?.path == "icon.png")
}

@Test func aColumnPlacesARowForEach() throws {
    let view = try view(column(apps() + "<Text name='after' height='10'/>"))
    #expect(top(view, "after") == 10)
    #expect(view.setRows(rows("mail", "news"), of: "apps"))
    #expect(top(view, "apps/mail") == 10 && top(view, "apps/news") == 34 && top(view, "after") == 58)
    #expect(view.rectangle(of: "apps/news/field", at: .zero)?.y == 44)
    #expect(view.bounds(named: "apps", at: .zero) == nil)
    #expect(view.setRows([], of: "apps"))
    #expect(top(view, "after") == 10 && view.bounds(named: "apps/mail", at: .zero) == nil)
}

@Test func aRowAndAGridPlaceThem() throws {
    let view = try view("""
    <HStack name='line' x='0' y='0' width='400' spacing='5'>\(apps("app", "", name: "a").replacingOccurrences(of: "scene=", with: "width='80' scene="))</HStack>
    <Grid name='grid' x='0' y='100' width='170' height='20' cellWidth='80' cellHeight='20' spacing='5'>\(apps("app", "", name: "b"))</Grid>
    """)
    #expect(view.setRows(rows("x", "y"), of: "a") && view.setRows(rows("x", "y", "z"), of: "b"))
    #expect(view.bounds(named: "a/y", at: .zero)?.x == 85)
    #expect(view.bounds(named: "b/y", at: .zero)?.x == 85 && view.bounds(named: "b/y", at: .zero)?.y == 100)
    // The grid has room for two.
    #expect(view.isShown("b/y/text") && !view.isShown("b/z/text"))
}

@Test func aPageGrowsWithItsRows() throws {
    let view = try view("<Scroll name='page' x='0' y='0' width='120' height='60'>\(column(apps()))</Scroll>")
    #expect(!view.isTooLong("page"))
    view.setRows((0 ..< 20).map { SceneRow(name: "\($0)") }, of: "apps")
    #expect(view.isTooLong("page"))
    view.scrollIntoView("apps/19")
    let offset = try #require(view.scrollOffset(named: "page"))
    #expect(offset > 300)
    // It keeps its place when a row goes, and shows its end once it's too short for that.
    view.setRows((1 ..< 20).map { SceneRow(name: "\($0)") }, of: "apps")
    #expect(view.scrollOffset(named: "page").map { $0 > 300 } == true)
    view.setRows(rows("1"), of: "apps")
    #expect(view.scrollOffset(named: "page") == 0)
}

@Test func twoRepeatingInstancesShareAStack() throws {
    let view = try view(column(apps() + "<Text name='line' height='10'/>" + apps("app", "", name: "more")))
    view.setRows(rows("x"), of: "more")
    view.setRows(rows("x", "y"), of: "apps")
    #expect(top(view, "apps/y") == 34 && top(view, "line") == 58 && top(view, "more/x") == 72)
}

// MARK: Values

@Test func rowsTakeTheirValues() throws {
    let view = try view(column(apps("app", "<Set property='title' value='App'/><Set property='amount' value='3'/>")))
    #expect(view.setRows([
        SceneRow(name: "mail", values: ["title": "Mail", "on": true, "usable": false, "amount": 7, "badge": false]), SceneRow(name: "news"),
    ], of: "apps"))
    #expect(view.property("title", of: "apps/mail") == "Mail" && view.property("title", of: "apps/news") == "App")
    #expect(view.property("amount", of: "apps/mail") == 7 && view.property("amount", of: "apps/news") == 3)
    #expect(view.property("on", of: "apps/mail") == true && view.isOff("apps/mail/button") && !view.isShown("apps/mail/badge"))
    // One row, by its own name.
    #expect(view.setProperty("title", of: "apps/news", to: "News"))
    #expect(view.shownText(of: "apps/news/text") == "News")
    // What's in a row is still private.
    #expect(view.text(named: "apps/mail/text") == nil)
}

@Test func rowsReadBackWithWhatThePlayerDid() throws {
    let view = try view()
    view.setRows([SceneRow(name: "mail", values: ["title": "Mail"])], of: "apps")
    view.changeText("typed", of: "apps/mail/field")
    guard case let .rows(now)? = view.property("rows", of: "apps") else {
        Issue.record("no rows")
        return
    }
    #expect(now.map(\.name) == ["mail"] && now[0].values["title"] == "Mail" && now[0].values["words"] == "typed")
    #expect(now[0].values["shown"] == true && now[0].values["enabled"] == true)
    #expect(view.setRows(now, of: "apps") && view.property("rows", of: "apps") == .rows(now))
}

@Test func aValueLeftOutStaysAsItIs() throws {
    let view = try view()
    view.setRows([SceneRow(name: "mail", values: ["title": "Mail"])], of: "apps")
    view.changeText("typed", of: "apps/mail/field")
    view.setRows(rows("mail"), of: "apps")
    #expect(view.property("title", of: "apps/mail") == "Mail" && view.property("words", of: "apps/mail") == "typed")
}

// MARK: Keeping

@Test func aRowKeepsItsStateWhereverItGoes() throws {
    let view = try view()
    view.setRows(rows("a", "b", "c"), of: "apps")
    let field = try #require(view.textFields["apps/b/field"])
    #expect(view.focus(named: "apps/b/field") == false)
    field.setFocused(true)
    field.text = "half a wo"
    view.changeSelected(true, of: "apps/b/check")
    view.changeValue(6, of: "apps/b/slider")
    view.setHidden(true, named: "apps/c")

    view.setRows(rows("new", "c", "b"), of: "apps")
    #expect(view.textFields["apps/b/field"] === field && field.isFocused && field.text == "half a wo")
    #expect(view.focusedControl == "apps/b/field")
    #expect(view.property("on", of: "apps/b") == true && view.property("amount", of: "apps/b") == 6)
    #expect(view.isHidden(named: "apps/c") && !view.isHidden(named: "apps/new"))
    #expect(top(view, "apps/b") == 34)
}

@Test func aRowThatComesBackStartsAfresh() throws {
    let view = try view()
    view.setRows([SceneRow(name: "a", values: ["title": "A", "on": true, "amount": 5, "words": "x", "enabled": false])], of: "apps")
    view.setHidden(true, named: "apps/a")
    view.setBounds(Rectangle(x: 1, y: 2, width: 3, height: 4), named: "apps/a")
    view.setRows([], of: "apps")
    #expect(view.property("title", of: "apps/a") == nil && view.textFields.isEmpty && view.values.isEmpty)
    view.setRows(rows("a"), of: "apps")
    #expect(view.property("title", of: "apps/a") == "Untitled" && view.property("on", of: "apps/a") == false)
    #expect(view.property("amount", of: "apps/a") == 0 && view.property("words", of: "apps/a") == "")
    #expect(!view.isHidden(named: "apps/a") && !view.isDisabled(named: "apps/a") && top(view, "apps/a") == 10)
}

@Test func tabCarriesOnPastARowThatWent() throws {
    let view = try view()
    view.setRows(rows("a", "b", "c"), of: "apps")
    while view.focusedControl != "apps/b/button" {
        #expect(view.moveFocus(.forward))
    }
    view.setRows(rows("a", "c"), of: "apps")
    #expect(view.focusedControl == nil)
    #expect(view.moveFocus(.forward) && view.focusedControl == "apps/c/button")
    // And with nothing left before it, from the start.
    view.setRows(rows("d"), of: "apps")
    #expect(view.moveFocus(.forward) && view.focusedControl == "apps/d/button")
}

@Test func aWholeListCanGoWhileItsInUse() throws {
    let view = try view()
    view.setRows(rows("a"), of: "apps")
    let slider = try #require(view.rectangle(of: "apps/a/slider", at: .zero))
    #expect(view.beginSliderDrag(at: Vector2(x: slider.x + 5, y: slider.y + 5), origin: .zero))
    view.setRows([], of: "apps")
    #expect(view.dragSlider(to: .zero, origin: .zero) == nil && view.releaseSlider() == nil)
    #expect(view.focusedControl == nil && !view.moveFocus(.forward))
}

// MARK: Pressing, hiding, and disabling

@Test func aPressSaysWhichRow() throws {
    let view = try view()
    view.setRows(rows("mail", "news"), of: "apps")
    #expect(view.pressButton(at: Vector2(x: 15, y: 40), origin: .zero) == .pressed(control: "apps/news/button"))
}

@Test func allTheRowsHideAndDisableAtOnce() throws {
    let view = try view(column(apps() + "<Text name='after' height='10'/>"))
    view.setRows(rows("a", "b"), of: "apps")
    view.setDisabled(true, named: "apps")
    #expect(view.isOff("apps/a/button") && view.property("enabled", of: "apps") == false)
    #expect(view.setProperty("shown", of: "apps", to: false))
    #expect(!view.isShown("apps/a/text") && top(view, "after") == 10)
    // So do those that come later.
    view.setRows(rows("a", "b", "c"), of: "apps")
    #expect(!view.isShown("apps/c/text") && view.isOff("apps/c/button"))
    view.setHidden(false, named: "apps")
    view.setHidden(true, named: "apps/a")
    #expect(!view.isShown("apps/a/text") && view.isShown("apps/b/text") && top(view, "apps/b") == 10)
}

@Test func aDocumentCanStartThemHidden() throws {
    let view = try view(column(apps("app", "<Set property='shown' value='false'/><Set property='enabled' value='false'/>")))
    view.setRows(rows("a"), of: "apps")
    #expect(view.isHidden(named: "apps") && !view.isHidden(named: "apps/a") && !view.isShown("apps/a/text") && view.isOff("apps/a/button"))
}

@Test func aStackWaitingForRowsLeavesNoGap() throws {
    let view = try view(column("<Text name='before' height='10'/>\(column(apps(), "inner").replacingOccurrences(of: " x='10' y='10'", with: ""))<Text name='after' height='10'/>"))
    #expect(top(view, "after") == 24)
    view.setRows(rows("a"), of: "apps")
    #expect(top(view, "after") == 48)
}

@Test func aFormReportsWhatsInItsRows() throws {
    let view = try view("<Form name='form' submit='send'>\(column(apps()))<Button name='send' x='200' y='0' width='9' height='9'/></Form>")
    view.setRows([SceneRow(name: "a", values: ["words": "Otter"])], of: "apps")
    guard case let .submittedForm(_, texts)? = view.submitField("apps/a/field") else {
        Issue.record("not submitted")
        return
    }
    #expect(texts["apps/a/field"] == "Otter")
}

// MARK: Rows within rows

@Test func aRowHasRowsOfItsOwn() throws {
    let view = try view(column(apps("group", "", name: "groups")))
    let work = SceneRow(name: "work", values: ["heading": "Work", "apps": .rows([SceneRow(name: "mail", values: ["title": "Mail"]), SceneRow(name: "news")])])
    #expect(view.setRows([work, SceneRow(name: "play")], of: "groups"))
    #expect(view.shownText(of: "groups/work/apps/mail/text") == "Mail")
    view.changeText("typed", of: "groups/work/apps/news/field")
    // Moved, and given no rows of its own this time, it keeps the ones it has.
    #expect(view.setRows(rows("play", "work"), of: "groups"))
    #expect(view.shownText(of: "groups/work/apps/news/field") == "typed")
    // A row's own rows are its scene's business, except through the property.
    #expect(view.bounds(named: "groups/work/apps/mail", at: .zero) == nil)
    #expect(!view.setRows([], of: "groups/work/apps") && view.property("title", of: "groups/work/apps/mail") == nil)
    #expect(view.setProperty("apps", of: "groups/play", to: .rows(rows("chess"))))
    #expect(view.shownText(of: "groups/play/apps/chess/text") == "Untitled")
    // Gone with the row they were in.
    view.setRows(rows("play"), of: "groups")
    view.setRows(rows("play", "work"), of: "groups")
    #expect(view.shownText(of: "groups/work/apps/news/field") == nil && view.shownText(of: "groups/play/apps/chess/text") == "Untitled")
}

@Test func aPlacedScenePassesItsRowsOn() throws {
    let view = try view("<Instance name='desktop' scene='group' x='0' y='0'/>")
    #expect(!view.setRows(rows("a"), of: "desktop/apps"))
    #expect(view.setProperty("apps", of: "desktop", to: .rows([SceneRow(name: "a", values: ["title": "A"])])))
    #expect(view.shownText(of: "desktop/apps/a/text") == "A")
    view.setHidden(true, named: "desktop/apps")
    #expect(view.isShown("desktop/apps/a/text"))
}

// MARK: Refusing

@Test(arguments: [
    rows("a", "a"), rows(""), rows("a/b"), [SceneRow(name: "a", values: ["nothing": true])],
    [SceneRow(name: "a", values: ["title": true])], [SceneRow(name: "a", values: ["amount": .number(.nan)])],
    [SceneRow(name: "a", values: ["look": "nowhere"])], [SceneRow(name: "a", values: ["title": .rows([])])],
]) func badRowsChangeNothing(bad: [SceneRow]) throws {
    let view = try view()
    view.setRows([SceneRow(name: "old", values: ["title": "Old"])], of: "apps")
    #expect(!view.setRows([SceneRow(name: "old", values: ["title": "New"])] + bad, of: "apps"))
    #expect(view.rowNames == ["apps": ["old"]] && view.property("title", of: "apps/old") == "Old")
}

@Test func badRowsWithinRowsChangeNothing() throws {
    let view = try view(column(apps("group", "", name: "groups")))
    #expect(!view.setRows([SceneRow(name: "g", values: ["apps": .rows(rows("a", "a"))])], of: "groups"))
    #expect(view.rowNames.isEmpty)
}

@Test func moreRowsThanADocumentHoldsChangeNothing() throws {
    let view = try view()
    view.setRows(rows("old"), of: "apps")
    #expect(!view.setRows((0 ..< 2_000).map { SceneRow(name: "\($0)") }, of: "apps"))
    #expect(view.rowNames == ["apps": ["old"]])
}

@Test func onlyARepeatingInstanceTakesRows() throws {
    let view = try view("<Instance name='one' scene='app' x='0' y='0'/><Text name='text' x='0' y='0' width='9' height='9'/>")
    #expect(!view.setRows(rows("a"), of: "one") && !view.setRows(rows("a"), of: "text") && !view.setRows([], of: "nothing"))
    #expect(view.property("rows", of: "one") == nil)
}

@Test func aRepeatingInstanceNeedsAStackOrGrid() {
    let alone = failure("<Instance name='apps' scene='app' x='0' y='0' repeats='true'/>")
    #expect(alone == .repeatsOutsideStackOrGrid("apps", line: 3))
    #expect(failure("<Instance name='apps' scene='app' x='0' y='0' repeats='false'/>") == nil)
}

@Test func mistakesShowBeforeThereAreRows() {
    let unknown = failure(column(apps("app", "<Set property='colour' value='red'/>")))
    #expect(unknown == .unknownProperty("colour", scene: "app", line: 3))
    let missing = failure(column(apps("nowhere")))
    guard case .unreadableScene("nowhere", _, _)? = missing else {
        Issue.record("\(String(describing: missing))")
        return
    }
}

@Test func aFormOrPageCantComeInByRows() {
    for (element, scene) in [("Form", "form"), ("Form", "nest"), ("Scroll", "page")] {
        let outer = element == "Form" ? "<Form name='f'>" : "<Scroll name='f' x='0' y='0' width='50' height='50'>"
        let error = failure("\(outer)\(column(apps(scene)))</\(element)>")
        #expect(error == .nestedByInstance(element, instance: "apps", scene: scene, line: 3))
    }
}

@Test func twoViewsOfADocumentHaveTheirOwnRows() throws {
    let script = try load(column(apps()))
    let (one, two) = (UIView(script: script), UIView(script: script))
    one.setRows(rows("a"), of: "apps")
    #expect(two.rowNames.isEmpty && two.setRows(rows("b"), of: "apps"))
    #expect(one.bounds(named: "apps/b", at: .zero) == nil && one.bounds(named: "apps/a", at: .zero) != nil)
}

@Test func aLongListHolds() throws {
    let view = try view("<Scroll name='page' x='0' y='0' width='120' height='60'>\(column(apps()))</Scroll>")
    let long = (0 ..< 512).map { SceneRow(name: "\($0)", values: ["title": .text("Row \($0)")]) }
    #expect(view.setRows(long, of: "apps") && view.setRows(long.reversed(), of: "apps"))
    #expect(top(view, "apps/511") == 10 && view.shownText(of: "apps/0/text") == "Row 0")
}

// MARK: The keyboard

@Test func aRowTakesTheKeyboardByItsName() throws {
    let view = UIView(script: try load(column("<Text name='lead' height='10'/>" + apps())))
    #expect(!view.focus(named: "apps"))
    view.setRows([SceneRow(name: "a", values: ["usable": false]), SceneRow(name: "b")], of: "apps")
    // The first control that can have it: a's button is off.
    #expect(view.focus(named: "apps") && view.focusedControl == "apps/a/field")
    #expect(view.focus(named: "apps/b") && view.focusedControl == "apps/b/button")
    view.setHidden(true, named: "apps/a")
    #expect(!view.focus(named: "apps/a") && view.focusedControl == "apps/b/button")
    #expect(!view.focus(named: "lead") && !view.focus(named: "apps/b/field"))
}
