// An appearance's <Theme>s: a theme's colors, text sizes, and corners written in a document, for
// any look or only a light or a dark one, and applied to a host's theme.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func appearance(_ body: String) throws -> Appearance {
    try Appearance(data: Data("<Appearance version='1'>\(body)</Appearance>".utf8))
}

private func noFonts(_: UIScript.FontResource) -> Font? {
    nil
}

// Every value two themes could differ in, apart from their fonts, so a test can compare them.
private func values(_ theme: InterfaceTheme) -> [String] {
    let colors: [Color?] = [
        theme.accent, theme.inputBackground, theme.closeButton, theme.closeMark, theme.minimizeButton,
        theme.minimizeMark, theme.overlay, theme.error, theme.good, theme.panel, theme.border, theme.text,
        theme.secondaryText, theme.titleBar, theme.titleBarBottom, theme.selectedItem, theme.menuHighlight,
        theme.menuHighlightedText, theme.menuShadow, theme.accentText, theme.panelBottom, theme.titleText,
        theme.backTitleBar, theme.backTitleText, theme.windowShadow, theme.chosenTab, theme.chosenTabText,
        theme.selectedItemText, theme.page,
    ]
    return colors.map { color in color.map { "\($0.r),\($0.g),\($0.b),\($0.a)" } ?? "none" }
        + ["\(theme.textSizes)", "\(theme.cornerRadius)", "\(theme.fontSpacing)", "\(theme.isDark)"]
}

// MARK: Reading

@Test func aThemeReadsItsColorsSizesAndCorners() throws {
    let loaded = try appearance("""
        <Theme accent='#3584E4' overlay='#0000003C' bodySize='15' largeTitleSize='24'
               cornerRadius='10' fontSpacing='0.5'/>
        """)
    let theme = try #require(loaded.themes.first)

    #expect(theme.mode == nil)
    #expect(theme.colors == [.accent: Color(r: 0x35, g: 0x84, b: 0xE4, a: 255), .overlay: Color(r: 0, g: 0, b: 0, a: 0x3C)])
    #expect(theme.textSizes == [.body: 15, .largeTitle: 24])
    #expect(theme.cornerRadius == 10)
    #expect(theme.fontSpacing == 0.5)
    #expect(loaded.ignoredAttributes.isEmpty)
}

@Test func anAppearanceHasAThemeForAnyLookAndOneForEachMode() throws {
    let loaded = try appearance("<Theme accent='#000080'/><Theme mode='light' panel='#FFFFFF'/><Theme mode='dark' panel='#000000'/>")

    #expect(loaded.themes.map(\.mode) == [nil, .light, .dark])
}

@Test func twoThemesForTheSameLookAreRefused() {
    #expect(throws: UIScriptError.duplicateTheme(mode: nil, line: 1)) {
        try appearance("<Theme accent='#000080'/><Theme panel='#FFFFFF'/>")
    }
    #expect(throws: UIScriptError.duplicateTheme(mode: "dark", line: 1)) {
        try appearance("<Theme mode='dark' accent='#000080'/><Theme mode='dark' panel='#FFFFFF'/>")
    }
}

@Test func aThemeRefusesValuesItCantUse() {
    #expect(throws: UIScriptError.invalidAttribute(element: "Theme", attribute: "mode", value: "dim", line: 1)) {
        try appearance("<Theme mode='dim'/>")
    }
    // Colors are hex only: a theme sets the roles, so it can't name one.
    #expect(throws: UIScriptError.invalidAttribute(element: "Theme", attribute: "menuHighlight", value: "accent", line: 1)) {
        try appearance("<Theme menuHighlight='accent'/>")
    }
    #expect(throws: UIScriptError.invalidAttribute(element: "Theme", attribute: "bodySize", value: "0", line: 1)) {
        try appearance("<Theme bodySize='0'/>")
    }
    #expect(throws: UIScriptError.invalidAttribute(element: "Theme", attribute: "cornerRadius", value: "-2", line: 1)) {
        try appearance("<Theme cornerRadius='-2'/>")
    }
}

@Test func anAttributeAThemeDoesntKnowIsSkippedAndListed() throws {
    let loaded = try appearance("<Theme accent='#000080' sparkle='#FFFFFF'/>")

    #expect(loaded.ignoredAttributes.map(\.attribute) == ["sparkle"])
}

// MARK: Applying

@Test func everyColorAThemeCanSetReachesTheInterfaceTheme() throws {
    for name in Appearance.Theme.ColorName.allCases {
        let loaded = try appearance("<Theme \(name.rawValue)='#01020304'/>")
        let theme = InterfaceTheme.standard.withAppearance(loaded, mode: nil, loadFont: noFonts)

        #expect(values(theme).contains("1,2,3,4"), "\(name.rawValue) has no effect")
    }
}

@Test func goodNewsReadsOnALightOrADarkLookUnlessTheThemeSaysOtherwise() throws {
    let dark = InterfaceTheme(panel: Color(r: 20, g: 20, b: 20, a: 255))
    let light = InterfaceTheme(panel: Color(r: 240, g: 240, b: 240, a: 255))
    let given = InterfaceTheme(good: Color(r: 0, g: 90, b: 0, a: 255), panel: light.panel)

    #expect(!InterfaceTheme.isDark(dark.good))
    #expect(InterfaceTheme.isDark(light.good))
    #expect(given.good == Color(r: 0, g: 90, b: 0, a: 255))
    // A look applied over another gets the green for its own panel.
    let turned = dark.withAppearance(try appearance("<Theme panel='#F0F0F0'/>"), mode: nil, loadFont: noFonts)
    #expect(turned.good == light.good)
}

@Test func theThemeForAnyLookAppliesThenTheModesOwn() throws {
    let loaded = try appearance("""
        <Theme accent='#000080' panel='#C0C0C0' cornerRadius='4'/>
        <Theme mode='dark' panel='#202020' text='#FFFFFF'/>
        """)

    let light = InterfaceTheme.standard.withAppearance(loaded, mode: .light, loadFont: noFonts)
    let dark = InterfaceTheme.standard.withAppearance(loaded, mode: .dark, loadFont: noFonts)

    #expect(light.panel == Color(r: 0xC0, g: 0xC0, b: 0xC0, a: 255) && !light.isDark)
    #expect(dark.panel == Color(r: 0x20, g: 0x20, b: 0x20, a: 255) && dark.isDark)
    #expect(light.accent == dark.accent && light.cornerRadius == 4 && dark.cornerRadius == 4)
    // What neither sets keeps the host's.
    #expect(light.text == InterfaceTheme.standard.text && light.border == InterfaceTheme.standard.border)
}

@Test func withoutAModeOnlyTheThemeForAnyLookApplies() throws {
    let loaded = try appearance("<Theme accent='#000080'/><Theme mode='light' panel='#FFFFFF'/>")
    let theme = InterfaceTheme.standard.withAppearance(loaded, mode: nil, loadFont: noFonts)

    #expect(theme.accent == Color(r: 0, g: 0, b: 0x80, a: 255))
    #expect(theme.panel == InterfaceTheme.standard.panel)
    #expect(theme.isDark == InterfaceTheme.standard.isDark)
}

@Test func withoutAModeAThemeIsDarkWhenItsPanelIs() throws {
    let loaded = try appearance("<Theme panel='#F0F0F0'/>")

    #expect(!InterfaceTheme.standard.withAppearance(loaded, mode: nil, loadFont: noFonts).isDark)
}

@Test func menuColorsAThemeLeavesOutFollowItsSelectionAndAccent() throws {
    let loaded = try appearance("<Theme accent='#FF0000' selectedItem='#00FF00'/>")
    let theme = InterfaceTheme.standard.withAppearance(loaded, mode: nil, loadFont: noFonts)

    #expect(theme.menuHighlight == Color(r: 0, g: 255, b: 0, a: 255))
    #expect(theme.menuHighlightedText == Color(r: 255, g: 0, b: 0, a: 255))
}

@Test func anAppearanceWithoutThemesLeavesTheThemeAsItIs() throws {
    let theme = InterfaceTheme.standard.withAppearance(try appearance(""), mode: .dark, loadFont: noFonts)

    #expect(values(theme) == values(.standard))
}

// Depot's two looks, written as an appearance. Depot can load this in place of `.depot` and
// `.depotLight`, which can then be removed.
nonisolated private let depotAppearance = """
    <Theme minimizeButton='#F5B232' cornerRadius='6'/>
    <Theme mode='dark' inputBackground='#12151B' panel='#1A1E26' border='#42464E'
           secondaryText='#8F939A' titleBar='#262B34'/>
    <Theme mode='light' accent='#B07A0E' inputBackground='#FFFFFF' overlay='#0000005A' error='#C01C28'
           panel='#FAFAFB' border='#D2D2D4' text='#333338' secondaryText='#737376' titleBar='#FFFFFF'
           selectedItem='#DADADC'/>
    """

@Test func anAppearanceCanReplaceDepotsBuiltInThemes() throws {
    let loaded = try appearance(depotAppearance)

    #expect(values(InterfaceTheme.standard.withAppearance(loaded, mode: .dark, loadFont: noFonts)) == values(.depot))
    #expect(values(InterfaceTheme.standard.withAppearance(loaded, mode: .light, loadFont: noFonts)) == values(.depotLight))
}
