// The rules every look follows: what's chosen is filled, the front window stands out, sliders fill, buttons
// show their keys once the keyboard is used, and a control can change its style while the game runs. Tests
// without a window check the choices; the demo shows the drawing.

import Foundation
@testable import Hudini
import Raylib
import Testing

nonisolated private let white = Color(r: 255, g: 255, b: 255, a: 255)
nonisolated private let navy = Color(r: 0, g: 0, b: 128, a: 255)
nonisolated private let paleYellow = Color(r: 250, g: 240, b: 170, a: 255)

private func document(_ body: String, appearance: String = "") throws -> UIScript {
    try UIScript(
        data: Data("<UIScript version='1'>\(body)<Window width='300' height='200'/></UIScript>".utf8),
        appearance: try Appearance(data: Data("<Appearance version='1'>\(appearance)</Appearance>".utf8))
    )
}

private func button(_ name: String, _ more: String = "") -> String {
    "<Button name='\(name)' x='0' y='0' width='80' height='24' text='\(name)' \(more)/>"
}

// MARK: Colors a theme works out

@Test func wordsOnTheAccentReadWhateverTheAccentIs() {
    #expect(InterfaceTheme(accent: navy).accentText == white)
    #expect(InterfaceTheme.isDark(InterfaceTheme(accent: paleYellow).accentText))
    #expect(InterfaceTheme(accent: navy, accentText: paleYellow).accentText == paleYellow)
    for gray in stride(from: 0, through: 255, by: 5) {
        let color = Color(r: UInt8(gray), g: UInt8(gray), b: UInt8(gray), a: 255)
        #expect(InterfaceTheme.contrast(InterfaceTheme.readable(on: color), color) >= 4.2)
    }
}

@Test func partsAThemeLeavesOutComeFromItsOwnColors() {
    let theme = InterfaceTheme(accent: navy, panel: paleYellow, text: navy, secondaryText: navy)
    #expect(theme.titleText == navy && theme.backTitleText == navy)
    #expect(theme.backTitleBar == paleYellow)
    #expect(theme.chosenTab == navy && theme.chosenTabText == white)
    // Words for a tab color it gave, not for the accent.
    #expect(InterfaceTheme.isDark(InterfaceTheme(accent: navy, chosenTab: paleYellow).chosenTabText))
}

// MARK: What's chosen

@Test func aChosenButtonFillsUnlessItsStyleSaysHowItLooks() throws {
    let view = UIView(script: try document("""
        <Style name='plain' textColor='text'/>
        <Style name='words' selectedTextColor='#FF0000'/>
        <Style name='filled' selectedBackgroundColor='#000080'/>
        <Style name='both' selectedBackgroundColor='#000080' selectedTextColor='#FAF0AA'/>
        """ + button("none") + button("a", "style='plain'") + button("b", "style='words'")
        + button("c", "style='filled'") + button("d", "style='both'")), theme: InterfaceTheme(accent: paleYellow))
    func chosen(_ name: String, _ state: UIScript.ButtonState = .pressed) throws -> [Color]? {
        let control = try #require(view.script.control(named: name))
        return view.chosenColors(of: control, style: view.resolvedStyle(for: control), state: state).map { [$0.fill, $0.text] }
    }
    // Held down, but not chosen.
    #expect(try chosen("none") == nil && chosen("a") == nil && chosen("b") == nil)
    #expect(try chosen("c") == [navy, white])
    for name in ["none", "a", "b", "c", "d"] {
        view.setSelected(true, named: name)
    }
    #expect(try chosen("none") == [paleYellow, view.theme.accentText])
    #expect(try chosen("a") == [paleYellow, view.theme.accentText])
    #expect(try chosen("b") == nil)
    #expect(try chosen("d") == [navy, paleYellow])
    #expect(try chosen("d", .disabled) == nil)
}

@Test func aSelectedBackgroundHasADarkTwin() throws {
    let style = try #require(try document("<Style name='s' selectedBackgroundColor='#000080' darkSelectedBackgroundColor='#FAF0AA'/>").styles["s"])
    #expect(style.resolved(in: InterfaceTheme(panel: white)).selectedBackgroundColor == navy)
    #expect(style.resolved(in: InterfaceTheme(panel: navy)).selectedBackgroundColor == paleYellow)
}

// MARK: The front window

@Test func onlyTheWindowInFrontAndTheOneUnderItsSheetAreInFront() throws {
    func window() throws -> WindowFrame {
        WindowFrame(view: UIView(script: try document("")))
    }
    let manager = WindowManager(), first = try window(), second = try window(), sheet = try window()
    #expect(first.isInFront)
    manager.open(first, at: .zero) { _ in }
    manager.open(second, at: .zero) { _ in }
    #expect(!first.isInFront && second.isInFront)
    #expect(first.view?.hasKeys == false && second.view?.hasKeys == true)

    manager.minimize(second)
    #expect(first.isInFront && !second.isInFront)
    manager.restore(second)
    #expect(!first.isInFront && second.isInFront)

    manager.open(sheet, over: second) { _ in }
    #expect(second.isInFront && sheet.isInFront && !first.isInFront)
    // The keys go to the sheet alone.
    #expect(second.view?.hasKeys == false && sheet.view?.hasKeys == true)

    manager.close(second)
    #expect(first.isInFront)
    // Closed, a window looks as it does by itself.
    #expect(second.isInFront && second.view?.hasKeys == true)
}

// MARK: Sliders

@Test func aSliderFillsFromItsLowEndToTheKnob() {
    let across = UIView.sliderTrack(in: Rectangle(x: 10, y: 20, width: 100, height: 16), knob: Rectangle(x: 50, y: 21, width: 10, height: 14))
    #expect(across.track == Rectangle(x: 10, y: 25, width: 100, height: 6))
    #expect(across.filled == Rectangle(x: 10, y: 25, width: 45, height: 6))
    let upright = UIView.sliderTrack(in: Rectangle(x: 10, y: 20, width: 16, height: 100), knob: Rectangle(x: 11, y: 50, width: 14, height: 10))
    #expect(upright.track == Rectangle(x: 15, y: 20, width: 6, height: 100))
    #expect(upright.filled == Rectangle(x: 15, y: 55, width: 6, height: 65))
    // No thicker than the slider itself.
    let thin = UIView.sliderTrack(in: Rectangle(x: 0, y: 0, width: 100, height: 4), knob: Rectangle(x: 0, y: 1, width: 10, height: 2))
    #expect(thin.track.height == 4)
}

// MARK: Keys

@Test func buttonsShowTheirKeysOnlyWhileTheKeyboardIsUsed() throws {
    let view = UIView(script: try document("""
        <Form name='form' submit='save' default='save' cancel='no'>
        <TextField name='field' x='0' y='0' width='80' height='24'/><TextArea name='area' x='0' y='40' width='80' height='60'/>
        \(button("no"))\(button("save"))</Form>
        """))
    defer {
        UIView.isKeyboardInUse = false
    }
    UIView.isKeyboardInUse = false
    #expect(view.shownKeys().isEmpty)
    UIView.isKeyboardInUse = true
    #expect(view.shownKeys() == ["save": "Enter", "no": "Esc"])

    // Enter in a field submits its form, and in an area starts a line.
    view.textField(named: "field")?.setFocused(true)
    #expect(view.shownKeys() == ["save": "Enter", "no": "Esc"])
    view.textField(named: "field")?.setFocused(false)
    view.textArea(named: "area")?.setFocused(true)
    #expect(view.shownKeys() == ["no": "Esc"])

    view.hasKeys = false
    #expect(view.shownKeys().isEmpty)
}

// MARK: Changing a style

@Test func aControlTakesAnotherStyleWhileTheGameRuns() throws {
    let view = UIView(script: try document(
        "<Style name='own' textColor='#000080'/><Text name='net' x='0' y='0' width='80' height='16' style='own'/>"
            + "<List name='list' x='0' y='0' width='80' height='60'/>",
        appearance: "<Style name='cost' textColor='warning' font='monospace'/>"
    ))
    let net = try #require(view.script.control(named: "net"))

    // Nothing in the document uses cost.
    #expect(view.setStyle("cost", named: "net"))
    #expect(view.resolvedStyle(for: net)?.textColor == view.theme.error)
    view.theme = InterfaceTheme(error: paleYellow)
    #expect(view.resolvedStyle(for: net)?.textColor == paleYellow)

    #expect(view.setStyle(nil, named: "net"))
    #expect(view.resolvedStyle(for: net)?.textColor == navy)

    #expect(view.setStyle("cost", named: "list"))
    #expect(view.list(named: "list")?.textColor == paleYellow)
    #expect(view.setStyle(nil, named: "list"))
    #expect(view.list(named: "list")?.textColor == view.theme.text)
}

@Test func aBoxTakesAnotherStyleWhileTheGameRuns() throws {
    let view = UIView(script: try document(
        "<Style name='own' backgroundColor='#000080'/><Style name='earned' backgroundColor='#FFFFFF'/>"
            + "<Box name='card' x='0' y='0' width='80' height='16' style='own'/><Box name='plain' x='0' y='0' width='80' height='16'/>"
    ))
    #expect(view.setStyle("earned", named: "card") && view.styleName(of: "card") == "earned")
    #expect(!view.setStyle("missing", named: "card") && view.styleName(of: "card") == "earned")
    #expect(view.setStyle(nil, named: "card") && view.styleName(of: "card") == "own")
    #expect(view.setStyle("own", named: "plain") && view.setStyle(nil, named: "plain"))
    #expect(view.styleName(of: "plain") == nil)
}

@Test func aStyleOrControlTheViewDoesntHaveChangesNothing() throws {
    let view = UIView(script: try document("<Style name='own' textColor='#000080'/>" + button("a", "style='own'")))
    let control = try #require(view.script.control(named: "a"))
    #expect(!view.setStyle("missing", named: "a"))
    #expect(!view.setStyle("own", named: "missing"))
    #expect(view.resolvedStyle(for: control)?.textColor == navy)
}

@Test func aStyleGivenLaterBringsItsFont() throws {
    let script = try document(button("a"), appearance: "<Font name='bold' path='b.ttf' size='28'/><Style name='value' font='bold'/>")
    var font = Font()
    font.texture.id = 7
    let view = UIView(script: script, loadFont: { [font] _ in font })
    #expect(view.theme(for: "a").font == nil)
    view.setStyle("value", named: "a")
    #expect(view.theme(for: "a").font?.texture.id == 7)
}
