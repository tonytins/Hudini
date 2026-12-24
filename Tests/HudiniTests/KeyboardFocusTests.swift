// Moving the keyboard between controls with Tab: where it stops, when it's the window's, and what a
// button does with it. These run without a window, so they drive the view's handling directly.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func view(_ body: String) throws -> UIView {
    let xml = "<UIScript>\n<Window width='300' height='200'/>\n\(body)\n</UIScript>"
    return UIView(script: try UIScript(data: Data(xml.utf8)))
}

private func box(_ x: Int, _ y: Int) -> String {
    "x='\(x)' y='\(y)' width='40' height='16'"
}

/// The controls Tab reaches from where the keyboard is, in order, for `count` presses.
private func tabbing(_ view: UIView, _ direction: UIView.FocusDirection = .forward, count: Int) -> [String?] {
    (0..<count).map { _ in
        _ = view.moveFocus(direction)
        return view.focusedControl
    }
}

private let everyKind = """
    <Text name='label' \(box(0, 0)) text='Hi'/>
    <TextField name='field' \(box(0, 20))/>
    <TextField name='fixed' \(box(50, 20)) readOnly='true'/>
    <HStack name='row' x='0' y='40' width='100'><Checkbox name='check' width='40' height='16'/><Button name='inRow' width='40' height='16'/></HStack>
    <Slider name='slide' \(box(0, 60))/>
    <Popup name='pick' \(box(0, 80))/>
    <Popup name='empty' \(box(50, 80))/>
    <TextArea name='area' \(box(0, 100))/>
    <Button name='last' \(box(0, 120))/>
    """

@Test func tabGoesThroughWhatTakesTheKeyboardAndAround() throws {
    let view = try view(everyKind)
    view.setRows([PopupRow(name: "a", title: "A")], named: "pick")
    let order = ["field", "check", "inRow", "slide", "pick", "area", "last"]
    #expect(tabbing(view, count: 8) == order + ["field"])
    #expect(tabbing(view, .backward, count: 7) == order.reversed())
    #expect(view.snapshot(at: .zero).filter(\.isFocused).map(\.name) == ["field"])
}

@Test func aGameCanGiveAControlTheKeyboardAndTabGoesOnFromIt() throws {
    let view = try view(everyKind)
    #expect(!view.takesTab(.normal))
    #expect(view.focus(named: "inRow"))
    #expect(view.focusedControl == "inRow")
    #expect(view.ringedControl == "inRow")
    #expect(view.takesTab(.normal))
    #expect(tabbing(view, count: 1) == ["slide"])
}

@Test func whatCantTakeTheKeyboardIsntGivenIt() throws {
    let view = try view(everyKind)
    view.setDisabled(true, named: "check")
    view.setHidden(true, named: "last")
    #expect(view.focus(named: "field"))
    for name in ["label", "check", "last", "empty", "missing"] {
        #expect(!view.focus(named: name), "\(name)")
        #expect(view.focusedControl == "field")
    }
}

@Test func shiftTabStartsAtTheLast() throws {
    #expect(tabbing(try view(everyKind), .backward, count: 1) == ["last"])
}

@Test func tabPassesOverWhatsHiddenOrDisabled() throws {
    let view = try view("<Button name='a' \(box(0, 0))/><Button name='b' \(box(0, 20))/><Button name='c' \(box(0, 40))/><Button name='d' \(box(0, 60))/>")
    view.setHidden(true, named: "b")
    view.setDisabled(true, named: "c")
    #expect(tabbing(view, count: 3) == ["a", "d", "a"])
}

@Test func tabCarriesOnFromAButtonThatCantBeUsedAnymore() throws {
    let view = try view("<Button name='a' \(box(0, 0))/><Button name='b' \(box(0, 20))/><Button name='c' \(box(0, 40))/>")
    _ = tabbing(view, count: 2)
    view.setDisabled(true, named: "b")
    #expect(view.focusedControl == "b" && view.pressFocusedButton() == nil)
    #expect(tabbing(view, count: 1) == ["c"])
    _ = tabbing(view, .backward, count: 1)
    #expect(view.focusedControl == "a")
    view.setHidden(true, named: "a")
    #expect(view.focusedControl == nil && view.takesTab(.normal))
    view.setDisabled(false, named: "b")
    #expect(tabbing(view, count: 1) == ["b"])
}

@Test func tabWithNothingToReachIsntUsed() throws {
    let view = try view("<Text name='a' \(box(0, 0)) text='Hi'/>")
    #expect(!view.moveFocus(.forward) && !view.moveFocus(.backward))
}

@Test func tabIsTheGamesUntilAControlHasTheKeyboard() throws {
    let view = try view("<Checkbox name='check' \(box(0, 0))/><Button name='go' \(box(0, 20))/>")
    #expect(!view.takesTab(.normal) && view.takesTab(.modal))
    // A clicked button doesn't take the keyboard, so Space stays the game's.
    _ = view.pressButton(at: Vector2(x: 5, y: 25), origin: .zero)
    #expect(view.focusedControl == nil && !view.takesTab(.normal))
    _ = view.pressButton(at: Vector2(x: 5, y: 5), origin: .zero)
    #expect(view.takesTab(.normal) && !view.takesTab(.none))
}

@Test func escapeGivesTheKeyboardBackOnlyAfterTab() throws {
    let view = try view("<Checkbox name='check' \(box(0, 0))/><Button name='go' \(box(0, 20))/>")
    _ = view.pressButton(at: Vector2(x: 5, y: 5), origin: .zero)
    #expect(!view.leaveByKeyboard() && view.focusedControl == "check")
    _ = view.moveFocus(.forward)
    #expect(view.leaveByKeyboard())
    #expect(view.focusedControl == nil && !view.takesTab(.normal))
}

@Test func enterPressesTheFocusedButtonOverTheDefault() throws {
    let view = try view("""
        <Form name='f' submit='send' default='yes' cancel='no'>
          <Button name='yes' \(box(0, 0))/><Button name='no' \(box(0, 20))/><Button name='send' \(box(0, 40))/>
        </Form>
        """)
    #expect(view.pressFormKey(.enter) == (true, .pressed(control: "yes")))
    _ = tabbing(view, count: 2)
    #expect(view.pressFormKey(.enter) == (true, .pressed(control: "no")))
    #expect(view.pressFocusedButton() == .pressed(control: "no"))
    _ = tabbing(view, count: 1)
    #expect(view.pressFocusedButton() == .submittedForm(form: "f", texts: [:]))
    #expect(view.pressFormKey(.escape) == (true, .pressed(control: "no")))
}

@Test func aFieldTheGameFocusesTakesOverFromAButton() throws {
    let view = try view("<Button name='new' \(box(0, 0))/><TextField name='name' \(box(0, 20))/>")
    _ = view.moveFocus(.forward)
    view.textField(named: "name")?.setFocused(true)
    #expect(view.focusedControl == "name")
    #expect(view.button(for: .enter) == nil)
}

@Test func whatTabReachesHasTheRingAndWhatsClickedDoesnt() throws {
    let view = try view("<Checkbox name='check' \(box(0, 0))/><Slider name='slide' \(box(0, 20))/>")
    _ = view.pressButton(at: Vector2(x: 5, y: 5), origin: .zero)
    #expect(view.focusedControl == "check" && view.ringedControl == nil)
    _ = view.moveFocus(.forward)
    #expect(view.ringedControl == "slide")
}

@Test func theRingStandsClearOfItsControl() {
    let ring = UIView.focusRing(around: Rectangle(x: 10, y: 10, width: 40, height: 20))
    #expect(ring.x == 7 && ring.y == 7 && ring.width == 46 && ring.height == 26)
}

@Test func aWindowGetsItsPlaceBackWhenAnotherCloses() throws {
    let below = try view("<Button name='a' \(box(0, 0))/><Button name='b' \(box(0, 20))/>")
    _ = tabbing(below, count: 2)
    below.setFocusAside()
    #expect(below.focusedControl == nil && !below.takesTab(.normal))
    below.takeBackFocus()
    #expect(below.focusedControl == "b")

    // A field the player clicked, rather than reached with Tab, doesn't come back.
    below.clearFocus()
    below.setFocusAside()
    below.takeBackFocus()
    #expect(below.focusedControl == nil)
}

@Test func aWindowThatsOpenedAgainStartsAfresh() throws {
    let windows = WindowManager()
    windows.workArea = Rectangle(x: 0, y: 0, width: 800, height: 600)
    let view = try view("<Button name='a' \(box(0, 0))/>"), frame = WindowFrame(view: view)
    windows.open(frame)
    _ = view.moveFocus(.forward)
    windows.close(frame)
    windows.open(frame)
    view.takeBackFocus()
    #expect(view.focusedControl == nil)
}

// MARK: Lists

private let list = "<List name='rows' x='0' y='0' width='100' height='60' selectable='true'/>"

// Three lines fit, so ten items scroll.
private func listView(_ body: String = list, items: [String] = (0..<10).map(String.init)) throws -> UIView {
    let view = try view(body)
    view.list(named: "rows")?.items = items
    return view
}

@Test func tabReachesAListWithItemsToChoose() throws {
    let log = "<List name='log' x='0' y='80' width='100' height='60'/>"
    let view = try listView(list + log)
    view.list(named: "log")?.items = ["a"]
    #expect(tabbing(view, count: 2) == ["rows", "rows"])
    #expect(try !listView(items: []).moveFocus(.forward))
}

@Test func keysMoveTheChoiceAndStopAtTheEnds() throws {
    let view = try listView()
    #expect(view.pressListKey(.down, origin: .zero) == nil)
    _ = view.moveFocus(.forward)
    func press(_ key: TextList.Key) -> UIView.Event? { view.pressListKey(key, origin: .zero) }
    #expect(press(.down) == .selected(control: "rows", index: 0, item: nil))
    #expect(press(.up) == nil)
    #expect(press(.down) == .selected(control: "rows", index: 1, item: nil))
    #expect(press(.toEnd) == .selected(control: "rows", index: 9, item: nil))
    #expect(press(.down) == nil)
    #expect(press(.toStart) == .selected(control: "rows", index: 0, item: nil))
}

@Test func upStartsAtTheLastItem() throws {
    let view = try listView()
    _ = view.moveFocus(.forward)
    #expect(view.pressListKey(.up, origin: .zero) == .selected(control: "rows", index: 9, item: nil))
}

@Test func theChoiceIsScrolledIntoView() throws {
    let view = try listView()
    let rows = try #require(view.list(named: "rows")), bounds = Rectangle(x: 0, y: 0, width: 100, height: 60)
    func shown() -> [Int] { rows.visibleItems(in: bounds).map(\.index) }
    let atTop = shown()
    for key in [TextList.Key.toEnd, .up, .toStart] + Array(repeating: .down, count: 9) + Array(repeating: .up, count: 9) {
        _ = rows.select(by: key, in: bounds)
        #expect(shown().contains(try #require(rows.selectedIndex)))
    }
    #expect(shown() == atTop)
}

@Test func enterSubmitsTheChosenItemAsADoubleClickDoes() throws {
    let done = "<Form name='f' default='done'><Button name='done' x='0' y='80' width='40' height='16'/></Form>"
    let view = try listView(list + done, items: ["a", "b"])
    _ = view.moveFocus(.forward)
    // With nothing chosen, Enter is still the default's.
    #expect(view.pressFormKey(.enter) == (true, .pressed(control: "done")))
    _ = view.pressListKey(.toEnd, origin: .zero)
    #expect(view.button(for: .enter) == nil)
    #expect(view.pressFormKey(.enter) == (true, .submitted(control: "rows", text: "b")))
}

@Test func enterInAFormsListSubmitsTheForm() throws {
    let view = try listView("<Form name='open' submit='go'>\(list)<Button name='go' x='0' y='80' width='40' height='16'/></Form>")
    _ = view.moveFocus(.forward)
    _ = view.pressListKey(.down, origin: .zero)
    #expect(view.pressFormKey(.enter) == (true, .submittedForm(form: "open", texts: [:])))
    view.setDisabled(true, named: "go")
    #expect(view.pressFormKey(.enter) == (true, nil))
}

@Test func aClickedListTakesTheKeyboard() throws {
    let view = try listView()
    #expect(view.selectItem(at: Vector2(x: 10, y: 10), origin: .zero, time: 0) != nil)
    #expect(view.focusedControl == "rows" && view.ringedControl == nil)
    view.setHidden(true, named: "rows")
    #expect(view.focusedControl == nil)
}
