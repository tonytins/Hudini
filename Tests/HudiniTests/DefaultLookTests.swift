import Foundation
import Raylib
import Testing
@testable import Hudini

private let looks: [(name: String, theme: InterfaceTheme)] = [("dark", .standard), ("light", .standardLight)]
private let blue = Color(r: 40, g: 90, b: 200, a: 255)
private let pale = Color(r: 230, g: 235, b: 250, a: 255)

private func script(_ body: String, appearance: String? = nil) throws -> UIScript {
    try UIScript(
        data: Data("<UIScript version='1'><Window width='100' height='80'/>\(body)</UIScript>".utf8),
        appearance: appearance.map { try Appearance(data: Data("<Appearance version='1'>\($0)</Appearance>".utf8)) }
    )
}

private func themed(_ attributes: String, over theme: InterfaceTheme = .standard) throws -> InterfaceTheme {
    let appearance = try Appearance(data: Data("<Appearance version='1'><Theme \(attributes)/></Appearance>".utf8))
    return theme.withAppearance(appearance, mode: nil) { _ in nil }
}

// MARK: Colors

@Test func everyPairOfColorsInHudinisLooksReads() {
    for (name, theme) in looks {
        let pairs: [(what: String, text: Color, on: Color)] = [
            ("text on the panel", theme.text, theme.panel),
            ("text on a page", theme.text, theme.page),
            ("text in a field", theme.text, theme.inputBackground),
            ("text on a selected row", theme.text, theme.selectedItem),
            ("quiet text on the panel", theme.secondaryText, theme.panel),
            ("quiet text on a page", theme.secondaryText, theme.page),
            ("quiet text in a field", theme.secondaryText, theme.inputBackground),
            ("accent on the panel", theme.accent, theme.panel),
            ("accent on a page", theme.accent, theme.page),
            ("words on the accent", theme.accentText, theme.accent),
            ("words on the accent under the pointer", theme.accentText, InterfaceTheme.pointedAt(theme.accent, text: theme.accentText)),
            ("a button under the pointer", theme.text, InterfaceTheme.pointedAt(theme.raised, text: theme.text)),
            ("good news on the panel", theme.good, theme.panel),
            ("good news on a page", theme.good, theme.page),
            ("bad news on the panel", theme.error, theme.panel),
            ("bad news on a page", theme.error, theme.page),
            ("the front title", theme.titleText, theme.titleBar),
            ("quiet words on the title bar", theme.quietTitleText, theme.titleBar),
            ("a back title", theme.backTitleText, theme.backTitleBar),
            ("the chosen tab", theme.chosenTabText, theme.chosenTab),
            ("a highlighted menu item", theme.menuHighlightedText, theme.menuHighlight),
        ]
        for pair in pairs {
            let ratio = InterfaceTheme.contrast(pair.text, pair.on)
            #expect(ratio >= 4.5, "\(name): \(pair.what) is \(ratio)")
        }
    }
}

@Test func aGamesOwnColorsBringNoneOfHudinis() throws {
    let own = [
        InterfaceTheme(accent: blue, panel: pale, text: .black, secondaryText: .darkGray, titleBar: .white),
        try themed("accent='#285AC8' panel='#E6EBFA' text='#000000' secondaryText='#505050' titleBar='#FFFFFF'"),
        try themed("accent='#285AC8' panel='#E6EBFA' text='#000000' secondaryText='#505050' titleBar='#FFFFFF'", over: .standardLight),
    ]
    for theme in own {
        #expect(theme.page == theme.inputBackground)
        #expect(theme.raised == theme.panel)
        #expect(theme.titleText == theme.text)
        #expect(theme.backTitleText == theme.secondaryText)
        #expect(theme.chosenTab == blue)
        #expect(theme.chosenTabText == theme.accentText)
        // A tint of its own accent, not amber.
        #expect(theme.selectedItem.b > theme.selectedItem.r)
    }
}

@Test func anySurfaceOrTextColorMakesTheLookTheGamesOwn() throws {
    for name in ["panel", "panelBottom", "inputBackground", "text", "secondaryText", "titleBar", "titleBarBottom"] {
        #expect(try themed("\(name)='#405060'").chosenTab == InterfaceTheme.standard.accent, "\(name)")
    }
    #expect(InterfaceTheme(titleBar: blue).chosenTab == InterfaceTheme.standard.accent)
}

@Test func anotherAccentKeepsTheRestOfTheLook() throws {
    for theme in [InterfaceTheme(accent: blue), try themed("accent='#285AC8'")] {
        #expect(theme.page == InterfaceTheme.standard.page)
        #expect(theme.chosenTab == InterfaceTheme.standard.chosenTab)
        #expect(theme.chosenTabText == blue)
        #expect(theme.selectedItem != InterfaceTheme.standard.selectedItem)
        #expect(theme.selectedItem.b > theme.selectedItem.r)
    }
}

@Test func aPageOfAThemesOwnFillsListsAndButtonsToo() {
    let theme = InterfaceTheme(page: pale, panel: blue)

    #expect(theme.page == pale)
    #expect(theme.raised == pale)
    #expect(TextList(theme: theme).backgroundColor == pale)
    #expect(TextList(theme: InterfaceTheme(panel: blue)).backgroundColor == blue)
}

// MARK: Ready-made styles

@Test func theReadyMadeStylesNeedNoDefinition() throws {
    for name in ["heading", "value", "dim", "primary", "good", "warning"] {
        #expect(try script("<Text name='t' x='0' y='0' width='9' height='9' style='\(name)'/>").styles[name] != nil)
    }
    #expect(throws: (any Error).self) {
        try script("<Text name='t' x='0' y='0' width='9' height='9' style='shiny'/>")
    }
}

@Test func theReadyMadeStylesTakeTheThemesColors() throws {
    for (_, theme) in looks {
        let styles = UIScript.readyMadeStyles.mapValues { $0.resolved(in: theme) }

        #expect(styles["heading"]?.textColor == theme.text)
        #expect(styles["heading"]?.fontSize == theme.textSizes.title)
        #expect(styles["value"]?.font == .title)
        #expect(styles["dim"]?.textColor == theme.secondaryText)
        #expect(styles["primary"]?.backgroundColor == theme.accent)
        #expect(styles["primary"]?.textColor == theme.accentText)
        #expect(styles["good"]?.textColor == theme.good)
        #expect(styles["warning"]?.textColor == theme.error)
    }
}

@Test func aDocumentsStyleWinsThenItsAppearancesThenTheReadyMadeOne() throws {
    let red = Color(r: 255, g: 0, b: 0, a: 255), green = Color(r: 0, g: 255, b: 0, a: 255)
    let shared = "<Style name='good' textColor='#00FF00'/><Style name='dim' textColor='#00FF00'/>"
    let styles = try script("<Style name='good' textColor='#FF0000'/>", appearance: shared).styles

    #expect(styles["good"]?.textColor == red)
    #expect(styles["dim"]?.textColor == green)
    #expect(styles["heading"]?.font == .title)
    // The whole style is replaced, not only what the new one sets.
    #expect(styles["good"]?.font == nil)
}

@Test func aStyleAsksForTheTitleFont() throws {
    #expect(try script("<Style name='s' font='title'/>").styles["s"]?.font == .title)
    #expect(throws: (any Error).self) {
        try script("", appearance: "<Font name='title' file='a.ttf' size='20'/>")
    }
}

// MARK: Buttons

@Test func theDefaultButtonLeadsAndAStyleKeepsItsLook() throws {
    let document = try script("""
        <Style name='own' backgroundColor='#285AC8' textColor='#FFFFFF' highlightedTextColor='#FFFFFF'/>
        <Button name='plain' x='0' y='0' width='9' height='9'/>
        <Button name='styled' x='0' y='0' width='9' height='9' style='own'/>
        """)
    let view = UIView(script: document)
    let plain = try #require(document.control(named: "plain")), styled = try #require(document.control(named: "styled"))
    let style = view.resolvedStyle(for: styled)
    let theme = view.theme

    let leading = view.buttonColors(of: plain, style: nil, state: .normal, isDefault: true)
    #expect(leading.fill == theme.accent && leading.text == theme.accentText)
    let other = view.buttonColors(of: plain, style: nil, state: .normal, isDefault: false)
    #expect(other.fill == theme.page && other.text == theme.text && other.outline == theme.border)
    #expect(view.buttonColors(of: plain, style: nil, state: .hovered, isDefault: false).fill != other.fill)
    // Nothing leads to a button that can't be pressed.
    #expect(view.buttonColors(of: plain, style: nil, state: .disabled, isDefault: true).fill == theme.page)

    for state in [UIScript.ButtonState.normal, .hovered] {
        #expect(view.buttonColors(of: styled, style: style, state: state, isDefault: true).fill == blue)
    }
}

@Test func aFilledButtonThatsOffStillReads() throws {
    for (name, theme) in looks {
        let document = try script("""
            <Style name='off' backgroundColor='accent' disabledTextColor='#FF0000'/>
            <Button name='go' x='0' y='0' width='9' height='9' style='primary'/>
            <Button name='own' x='0' y='0' width='9' height='9' style='off'/>
            """)
        let view = UIView(script: document, theme: theme)
        let go = try #require(document.control(named: "go")), own = try #require(document.control(named: "own"))

        let colors = view.buttonColors(of: go, style: view.resolvedStyle(for: go), state: .disabled, isDefault: false)
        #expect(InterfaceTheme.contrast(colors.text, colors.fill) >= 3, "\(name)")
        // A style that says how it looks when off is left alone.
        let kept = view.buttonColors(of: own, style: view.resolvedStyle(for: own), state: .disabled, isDefault: false)
        #expect(kept.fill == theme.accent && kept.text == Color(r: 255, g: 0, b: 0, a: 255))
    }
}
