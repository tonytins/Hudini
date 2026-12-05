// Reading menus from documents, merging them with a host's, and the menu bar's pointer and
// keyboard. These run without a window: the bar measures each character as 8 pixels, and the
// standard theme's body text is 14, so an item's row is 22 pixels and a separator's 9.

import Foundation
@testable import Hudini
import Raylib
import Testing

private func script(_ body: String, root: String = "<Window width='100' height='80'/>") throws -> UIScript {
    try UIScript(data: Data("<UIScript>\(root)\(body)</UIScript>".utf8))
}

nonisolated private let notesMenu = """
    <Menu name='notes' title='Notes' hotkey='N'>
      <MenuItem name='newNote' title='New Note' hotkey='N' shortcut='Ctrl+N'/>
      <MenuSeparator/>
      <MenuItem name='clearAll' title='Clear All' hotkey='C'/>
    </Menu>
    """

// MARK: Reading

@Test func aMenuReadsItsItemsAndSeparatorsInOrder() throws {
    let menus = try script(notesMenu).menus

    #expect(menus == [UIScript.Menu(
        name: "notes",
        title: "Notes",
        hotkey: "N",
        entries: [
            .item(.init(name: "newNote", title: "New Note", hotkey: "N", shortcut: UIScript.Shortcut("Ctrl+N"))),
            .separator,
            .item(.init(name: "clearAll", title: "Clear All", hotkey: "C")),
        ]
    )])
}

@Test func flatItemsJoinTheMenuTheyNameAndReadTheSame() throws {
    let flat = try script("""
        <Menu name='notes' title='Notes' hotkey='N'/>
        <MenuItem menu='notes' name='newNote' title='New Note' hotkey='N' shortcut='Ctrl+N'/>
        <MenuSeparator menu='notes'/>
        <MenuItem menu='notes' name='clearAll' title='Clear All' hotkey='C'/>
        """)

    #expect(try flat.menus == script(notesMenu).menus)
    #expect(flat.ignoredAttributes.isEmpty)
}

@Test func menusAreInTheBarInDocumentOrderAndMayBeEmpty() throws {
    let loaded = try script("<Menu name='b' title='B'/><Menu name='a' title='A' role='edit'/>")

    #expect(loaded.menus.map(\.name) == ["b", "a"])
    #expect(loaded.menus.map(\.role) == [nil, .edit])
    #expect(loaded.menus.allSatisfy { $0.entries.isEmpty })
}

@Test func aPanelMayHaveMenus() throws {
    let loaded = try script(notesMenu, root: "<Panel width='100' height='20' edge='top'/>")

    #expect(loaded.menus.count == 1)
}

@Test func anUnknownRoleIsIgnoredAndListed() throws {
    let loaded = try script("<Menu name='m' title='Tools' role='tools'/>")

    #expect(loaded.menus.first?.role == nil)
    #expect(loaded.ignoredAttributes == [.init(element: "Menu", attribute: "role", line: 1)])
}

@Test func aMenuUsesOneFormOrTheOther() {
    #expect(throws: UIScriptError.menuUsesBothForms(menu: "notes")) {
        try script(notesMenu + "<MenuItem menu='notes' name='more' title='More'/>")
    }
    #expect(throws: UIScriptError.nestedMenuEntryNamesMenu(line: 1)) {
        try script("<Menu name='m' title='M'><MenuItem menu='m' name='a' title='A'/></Menu>")
    }
}

@Test func aFlatItemNamesADeclaredMenu() {
    #expect(throws: UIScriptError.unknownReference(owner: "a", property: "menu", reference: "missing")) {
        try script("<MenuItem menu='missing' name='a' title='A'/>")
    }
    #expect(throws: UIScriptError.unknownReference(owner: "MenuSeparator", property: "menu", reference: "missing")) {
        try script("<MenuSeparator menu='missing'/>")
    }
    #expect(throws: UIScriptError.missingAttribute(element: "MenuItem", attribute: "menu", line: 1)) {
        try script("<MenuItem name='a' title='A'/>")
    }
}

@Test func submenusAreOutsideTheSubset() {
    #expect(throws: UIScriptError.unsupportedSubmenu(menu: "notes", line: 2)) {
        try script("<Menu name='notes' title='Notes'>\n<Menu name='sort' title='Sort By'/></Menu>")
    }
}

@Test func menusHoldOnlyItemsAndSeparatorsAndSitOnlyInTheRoot() {
    #expect(throws: UIScriptError.invalidChild("Button", parent: "Menu", line: 1)) {
        try script("<Menu name='m' title='M'><Button name='b' x='0' y='0' width='9' height='9'/></Menu>")
    }
    #expect(throws: UIScriptError.unexpectedNesting("Text", line: 1)) {
        try script("<Menu name='m' title='M'><MenuItem name='a' title='A'><Text/></MenuItem></Menu>")
    }
    #expect(throws: UIScriptError.invalidChild("Menu", parent: "Tab", line: 1)) {
        try script("<ToolbarItem name='t' title='T' tab='tab'/><Tab name='tab'><Menu name='m' title='M'/></Tab>")
    }
}

@Test(arguments: ["NN", "!", "", "é"])
func aHotkeyIsOneLetterOrDigit(hotkey: String) {
    #expect(throws: UIScriptError.invalidAttribute(element: "Menu", attribute: "hotkey", value: hotkey, line: 1)) {
        try script("<Menu name='m' title='M' hotkey='\(hotkey)'/>")
    }
}

@Test(arguments: ["N", "Shift+N", "Ctrl+", "Ctrl+NN", "Ctrl+Ctrl+N", "ctrl+N", "Ctrl+Meta+N", "Ctrl++"])
func aShortcutHoldsCtrlOrAltAndOneKey(shortcut: String) {
    #expect(throws: UIScriptError.invalidAttribute(element: "MenuItem", attribute: "shortcut", value: shortcut, line: 1)) {
        try script("<Menu name='m' title='M'><MenuItem name='a' title='A' shortcut='\(shortcut)'/></Menu>")
    }
}

@Test func shortcutsReadAndWriteAsTheSpecDoes() throws {
    let shortcut = try #require(UIScript.Shortcut("Shift+Ctrl+s"))

    #expect(shortcut == UIScript.Shortcut(control: true, shift: true, key: "S"))
    #expect(shortcut.description == "Ctrl+Shift+S")
    #expect(UIScript.Shortcut(alt: true, key: "4")?.description == "Alt+4")
    #expect(UIScript.Shortcut(shift: true, key: "S") == nil)
}

@Test func hotkeysAreUniqueInTheBarAndInEachMenuIgnoringCase() {
    #expect(throws: UIScriptError.duplicateHotkey("n", in: "the menu bar")) {
        try script(notesMenu + "<Menu name='nav' title='Navigate' hotkey='n'/>")
    }
    // Copy comes first, so Clear All's is the second.
    #expect(throws: UIScriptError.duplicateHotkey("C", in: "menu 'notes'")) {
        try script(notesMenu.replacingOccurrences(of: "<MenuSeparator/>", with: "<MenuItem name='copy' title='Copy' hotkey='c'/>"))
    }
    // Two menus' items may share one.
    #expect((try? script(notesMenu + "<Menu name='edit' title='Edit'><MenuItem name='cut' title='Cut' hotkey='C'/></Menu>")) != nil)
}

@Test func shortcutsAreUniqueAcrossTheDocument() {
    #expect(throws: UIScriptError.duplicateShortcut("Ctrl+N")) {
        try script(notesMenu + "<Menu name='edit' title='Edit'><MenuItem name='next' title='Next' shortcut='Ctrl+n'/></Menu>")
    }
}

@Test func menuNamesShareTheDocumentsNames() {
    #expect(throws: UIScriptError.duplicateName("newNote")) {
        try script(notesMenu + "<Button name='newNote' x='0' y='0' width='9' height='9'/>")
    }
    #expect(throws: UIScriptError.duplicateName("notes")) {
        try script(notesMenu + "<Menu name='notes' title='More'/>")
    }
}

// MARK: Merging

private func item(_ name: String, shortcut: String? = nil) -> UIScript.Menu.Entry {
    .item(.init(name: name, title: name, shortcut: shortcut.flatMap(UIScript.Shortcut.init)))
}

nonisolated private let hostMenus = [
    UIScript.Menu(name: "system", title: "PearOS", entries: [.item(.init(name: "about", title: "About"))]),
    UIScript.Menu(name: "hostEdit", title: "Edit", role: .edit, entries: [
        .item(.init(name: "copy", title: "Copy", shortcut: UIScript.Shortcut("Ctrl+C"))),
        .item(.init(name: "selectAll", title: "Select All", shortcut: UIScript.Shortcut("Ctrl+A"))),
    ]),
]

@Test func aDocumentsMenusFollowTheHosts() {
    let notes = UIScript.Menu(name: "notes", title: "Notes", entries: [item("newNote")])

    #expect(UIScript.Menu.merging([notes], into: hostMenus).map(\.name) == ["system", "hostEdit", "notes"])
}

@Test func aDocumentsMenusGoBeforeOrAfterAHostMenu() {
    let notes = UIScript.Menu(name: "notes", title: "Notes")
    let tools = UIScript.Menu(name: "tools", title: "Tools")
    let edit = UIScript.Menu(name: "noteEdit", title: "Edit", entries: [item("bold")])

    #expect(UIScript.Menu.merging([notes, edit, tools], into: hostMenus, at: .before(menuNamed: "hostEdit")).map(\.name)
        == ["system", "notes", "tools", "hostEdit"])
    #expect(UIScript.Menu.merging([notes, tools], into: hostMenus, at: .after(menuNamed: "system")).map(\.name)
        == ["system", "notes", "tools", "hostEdit"])
    #expect(UIScript.Menu.merging([notes], into: hostMenus, at: .after(menuNamed: "hostEdit")).map(\.name)
        == ["system", "hostEdit", "notes"])
}

@Test func aPositionNamingNoHostMenuPutsTheMenusLast() {
    let notes = UIScript.Menu(name: "notes", title: "Notes")

    #expect(UIScript.Menu.merging([notes], into: hostMenus, at: .before(menuNamed: "window"))
        == UIScript.Menu.merging([notes], into: hostMenus))
    #expect(UIScript.Menu.merging([notes], into: hostMenus, at: .end)
        == UIScript.Menu.merging([notes], into: hostMenus))
}

@Test func aMenuWithARoleJoinsTheHostsItemsFirst() {
    let edit = UIScript.Menu(name: "noteEdit", title: "Edit Note", role: .edit, entries: [item("bold"), item("selectWord", shortcut: "Ctrl+A")])
    let merged = UIScript.Menu.merging([edit], into: hostMenus)

    #expect(merged.map(\.name) == ["system", "hostEdit"])
    // The host's Select All gives way to the document's item with its shortcut.
    #expect(merged[1].entries == [item("bold"), item("selectWord", shortcut: "Ctrl+A"), .separator, hostMenus[1].entries[0]])
}

@Test func aMenuTitledEditMergesWithoutARole() {
    let edit = UIScript.Menu(name: "noteEdit", title: "Edit", entries: [item("bold")])

    #expect(UIScript.Menu.merging([edit], into: hostMenus).count == 2)
    #expect(UIScript.Menu.merging([UIScript.Menu(name: "e", title: "edit")], into: hostMenus).count == 3)
}

@Test func aRoleTheHostDoesntHaveStaysAMenuOfItsOwn() {
    let help = UIScript.Menu(name: "noteHelp", title: "Help", role: .help, entries: [item("guide")])

    #expect(UIScript.Menu.merging([help], into: hostMenus).last == help)
}

// MARK: Titles from strings

nonisolated private let stringMenu = """
    <String name='fileTitle' table='UIText:12' index='1'/>
    <String name='releaseTitle' table='UIText:12' index='2'/>
    <Menu name='file' string='fileTitle' hotkey='F'>
      <MenuItem name='release' string='releaseTitle' shortcut='Ctrl+R'/>
      <MenuItem name='quit' title='Quit'/>
    </Menu>
    """

@Test func aTitleFromAStringShowsItsTableAndIndexUntilAViewResolvesIt() throws {
    let loaded = try script(stringMenu)
    let menu = try #require(loaded.menus.first)

    #expect(menu.title == "UIText:12#1")
    #expect(menu.titleString == "fileTitle")
    #expect(menu.items.map(\.title) == ["UIText:12#2", "Quit"])
    #expect(menu.items.map(\.titleString) == ["releaseTitle", nil])
    #expect(loaded.ignoredAttributes.isEmpty)
}

@Test func aViewResolvesMenuTitlesAndListsTheOnesItCant() throws {
    let view = UIView(script: try script(stringMenu)) { resource in
        resource.index == 1 ? "Distro" : nil
    }

    #expect(view.menus.first?.title == "Distro")
    #expect(view.menus.first?.items.map(\.title) == ["UIText:12#2", "Quit"])
    #expect(view.missingStrings == ["releaseTitle"])
}

@Test func aFlatItemTakesItsTitleFromAStringToo() throws {
    let loaded = try script("""
        <String name='warm' table='UIText:3' index='7'/>
        <Menu name='lamp' title='Lamp'/>
        <MenuItem menu='lamp' name='warmLight' string='warm'/>
        """)

    #expect(loaded.menus.first?.items.first?.title == "UIText:3#7")
}

@Test func aMenuOrItemNeedsATitleOrAStringButNotBoth() {
    #expect(throws: UIScriptError.conflictingAttributes(element: "Menu", first: "title", second: "string", line: 1)) {
        try script("<String name='s' table='t' index='1'/><Menu name='m' title='M' string='s'/>")
    }
    #expect(throws: UIScriptError.conflictingAttributes(element: "MenuItem", first: "title", second: "string", line: 1)) {
        try script("<String name='s' table='t' index='1'/><Menu name='m' title='M'><MenuItem name='i' title='I' string='s'/></Menu>")
    }
    #expect(throws: UIScriptError.missingAttribute(element: "Menu", attribute: "title", line: 1)) {
        try script("<Menu name='m'/>")
    }
    #expect(throws: UIScriptError.missingAttribute(element: "MenuItem", attribute: "title", line: 1)) {
        try script("<Menu name='m' title='M'><MenuItem name='i'/></Menu>")
    }
}

@Test func aTitleNamingAnUnknownStringIsRefused() {
    #expect(throws: UIScriptError.unknownReference(owner: "m", property: "string", reference: "missing")) {
        try script("<Menu name='m' string='missing'/>")
    }
    #expect(throws: UIScriptError.unknownReference(owner: "i", property: "string", reference: "missing")) {
        try script("<Menu name='m' title='M'><MenuItem name='i' string='missing'/></Menu>")
    }
}

// MARK: Unique hotkeys

private func hotkeys(_ menus: [UIScript.Menu]) -> [String] {
    menus.map { menu in
        String(menu.hotkey ?? "-") + ":" + String(menu.items.map { $0.hotkey ?? "-" })
    }
}

@Test func menusThatShareAHotkeyMoveToTheNextFreeLetter() {
    let menus = [
        UIScript.Menu(name: "file", title: "File", hotkey: "F"),
        UIScript.Menu(name: "format", title: "Format", hotkey: "F"),
        UIScript.Menu(name: "favorites", title: "Fav"),
    ]

    // Format moves to its second letter, and Fav, with no hotkey, takes its first free one.
    #expect(hotkeys(UIScript.Menu.withUniqueHotkeys(menus)) == ["F:", "o:", "a:"])
}

@Test func itemsAreSettledWithinTheirMenuAndSeparatorsStay() {
    let menu = UIScript.Menu(name: "file", title: "File", entries: [
        .item(.init(name: "save", title: "Save", hotkey: "S")),
        .separator,
        .item(.init(name: "saveAs", title: "Save As", hotkey: "s")),
        .item(.init(name: "file", title: "F")),
    ])
    let settled = UIScript.Menu.withUniqueHotkeys([menu])[0]

    // Matching ignores case, so Save As's "s" is taken. "F" is free among the items, though the
    // menu itself uses it.
    #expect(settled.items.map(\.hotkey) == ["S", "a", "F"])
    #expect(settled.entries[1] == .separator)
}

@Test func menusSettlingLastGiveWayToTheOthers() {
    let menus = [
        UIScript.Menu(name: "system", title: "Hannah OS", hotkey: "H"),
        UIScript.Menu(name: "help", title: "Help", hotkey: "H"),
    ]

    #expect(hotkeys(UIScript.Menu.withUniqueHotkeys(menus, settlingLast: ["system"])) == ["a:", "H:"])
    #expect(hotkeys(UIScript.Menu.withUniqueHotkeys(menus)) == ["H:", "e:"])
}

@Test func aTitleWithNoFreeLetterGoesWithoutAHotkey() {
    let menus = [
        UIScript.Menu(name: "a", title: "Ab"),
        UIScript.Menu(name: "b", title: "Ba"),
        UIScript.Menu(name: "c", title: "AB!"),
    ]

    #expect(UIScript.Menu.withUniqueHotkeys(menus).map(\.hotkey) == ["A", "B", nil])
}

@Test func onlyLettersAndDigitsTheBarCanReadBecomeHotkeys() {
    // The bar reads A to Z and 0 to 9, so "ß" and "É" are passed over, and "2" is taken.
    let menus = [UIScript.Menu(name: "a", title: "ßÉ2x"), UIScript.Menu(name: "b", title: "É")]

    #expect(UIScript.Menu.withUniqueHotkeys(menus).map(\.hotkey) == ["2", nil])
}

// MARK: The bar

nonisolated private let barBounds = Rectangle(x: 0, y: 0, width: 800, height: 22)

private func bar(_ menus: [UIScript.Menu]? = nil) throws -> MenuBar {
    let bar = MenuBar(menus: try menus ?? script(notesMenu + """
        <Menu name='edit' title='Edit' hotkey='E'>
          <MenuItem name='undo' title='Undo' hotkey='U' shortcut='Ctrl+Z'/>
          <MenuItem name='redo' title='Redo' hotkey='R' shortcut='Ctrl+Shift+Z'/>
        </Menu>
        """).menus)
    bar.measure = { $0.count * 8 }
    return bar
}

private func press(_ point: Vector2) -> MenuBar.Input {
    MenuBar.Input(pointer: point, isPressed: true)
}

private func keys(_ keys: MenuBar.Input.Key..., control: Bool = false, alt: Bool = false, shift: Bool = false) -> MenuBar.Input {
    MenuBar.Input(pointer: Vector2(x: 400, y: 400), isControlHeld: control, isAltHeld: alt, isShiftHeld: shift, keys: keys)
}

// The middle of the entry at `index` in the open menu.
private func middle(of bar: MenuBar, entry index: Int) throws -> Vector2 {
    let row = bar.entryBounds(index, of: try #require(bar.openMenu), in: barBounds)
    return Vector2(x: row.x + row.width / 2, y: row.y + row.height / 2)
}

// "Notes" is 40 pixels wide with 10 on each side, so Edit starts at 60.
nonisolated private let notesTitle = Vector2(x: 30, y: 10)
nonisolated private let editTitle = Vector2(x: 90, y: 10)

@Test func titlesSitSideBySideWithTheirPadding() throws {
    let menuBar = try bar()

    #expect(menuBar.titleBounds(0, in: barBounds) == Rectangle(x: 0, y: 0, width: 60, height: 22))
    #expect(menuBar.titleBounds(1, in: barBounds) == Rectangle(x: 60, y: 0, width: 52, height: 22))
    #expect(menuBar.titlesEnd(in: barBounds) == 112)
}

@Test func aDropDownSitsUnderItsTitleWithRowsForEachEntry() throws {
    let menuBar = try bar()

    // Two items and a separator, with 4 pixels of padding above and below.
    #expect(menuBar.dropDownBounds(of: 0, in: barBounds) == Rectangle(x: 0, y: 22, width: 160, height: 22 + 9 + 22 + 8))
    #expect(menuBar.entryBounds(2, of: 0, in: barBounds) == Rectangle(x: 4, y: 22 + 4 + 22 + 9, width: 152, height: 22))
    // Near the bar's right end, it moves left to stay inside it.
    let narrow = Rectangle(x: 0, y: 0, width: 150, height: 22)
    #expect(menuBar.dropDownBounds(of: 1, in: narrow).x == 0)
}

@Test func aDropDownAreaLetsADropDownReachPastTheBar() throws {
    let menuBar = try bar()
    // A bar inside a window, narrower than a drop-down.
    let windowBar = Rectangle(x: 300, y: 200, width: 100, height: 22)
    menuBar.dropDownArea = Rectangle(x: 0, y: 0, width: 800, height: 600)

    // Edit is 176 wide: "Redo", a 24-pixel gap, and "Ctrl+Shift+Z", with 12 on each side.
    #expect(menuBar.dropDownBounds(of: 1, in: windowBar) == Rectangle(x: 360, y: 222, width: 176, height: 52))
    // Near the area's right end, it moves left to stay inside the area, not the bar.
    menuBar.dropDownArea = Rectangle(x: 0, y: 0, width: 450, height: 600)
    #expect(menuBar.dropDownBounds(of: 1, in: windowBar).x == 450 - 176)
}

@Test func aDropDownMovesUpToStayAboveTheAreasBottom() throws {
    let menuBar = try bar()
    let lowBar = Rectangle(x: 0, y: 560, width: 800, height: 22)
    menuBar.dropDownArea = Rectangle(x: 0, y: 0, width: 800, height: 600)

    // 61 tall, so it ends at the area's bottom rather than 43 below it.
    #expect(menuBar.dropDownBounds(of: 0, in: lowBar).y == 600 - 61)
    // Taller than the area, it starts at the area's top.
    menuBar.dropDownArea = Rectangle(x: 0, y: 100, width: 800, height: 40)
    #expect(menuBar.dropDownBounds(of: 0, in: lowBar).y == 100)
}

@Test func aPressPicksAnItemInADropDownThatReachesPastTheBar() throws {
    let menuBar = try bar()
    let windowBar = Rectangle(x: 300, y: 200, width: 100, height: 22)
    menuBar.dropDownArea = Rectangle(x: 0, y: 0, width: 800, height: 600)
    _ = menuBar.update(press(Vector2(x: 390, y: 210)), in: windowBar)
    let redo = menuBar.entryBounds(1, of: 1, in: windowBar)

    // The row's right half is outside the bar's width.
    #expect(menuBar.update(press(Vector2(x: redo.x + 140, y: redo.y + 10)), in: windowBar) == "redo")
}

@Test func aPressOnATitleOpensItsMenuAndASecondClosesIt() throws {
    let menuBar = try bar()

    #expect(menuBar.update(press(notesTitle), in: barBounds) == nil)
    #expect(menuBar.openMenu == 0)
    #expect(menuBar.highlightedEntry == nil)
    #expect(menuBar.tookInput)
    _ = menuBar.update(press(notesTitle), in: barBounds)
    #expect(menuBar.openMenu == nil)
    #expect(menuBar.tookInput)
}

@Test func aPressOnAnItemPicksItAndClosesTheMenu() throws {
    let menuBar = try bar()
    _ = menuBar.update(press(notesTitle), in: barBounds)

    #expect(menuBar.update(press(try middle(of: menuBar, entry: 2)), in: barBounds) == "clearAll")
    #expect(menuBar.openMenu == nil)
    #expect(menuBar.tookInput)
}

@Test func aPressOnASeparatorOrADisabledItemKeepsTheMenuOpen() throws {
    let menuBar = try bar()
    menuBar.setDisabled(true, named: "clearAll")
    _ = menuBar.update(press(notesTitle), in: barBounds)

    #expect(menuBar.update(press(try middle(of: menuBar, entry: 1)), in: barBounds) == nil)
    #expect(menuBar.update(press(try middle(of: menuBar, entry: 2)), in: barBounds) == nil)
    #expect(menuBar.openMenu == 0)
}

@Test func aPressAnywhereElseClosesTheMenuAndIsTheBars() throws {
    let menuBar = try bar()
    _ = menuBar.update(press(notesTitle), in: barBounds)

    _ = menuBar.update(press(Vector2(x: 500, y: 500)), in: barBounds)
    #expect(menuBar.openMenu == nil)
    #expect(menuBar.tookInput)
    // With every menu closed, a press elsewhere is the game's.
    _ = menuBar.update(press(Vector2(x: 500, y: 500)), in: barBounds)
    #expect(!menuBar.tookInput)
    // A press on the bar past the titles is still the bar's.
    _ = menuBar.update(press(Vector2(x: 500, y: 10)), in: barBounds)
    #expect(menuBar.tookInput)
}

@Test func movingToAnotherTitleOpensItsMenuAndOverAnItemHighlightsIt() throws {
    let menuBar = try bar()
    _ = menuBar.update(press(notesTitle), in: barBounds)

    _ = menuBar.update(.init(pointer: try middle(of: menuBar, entry: 0)), in: barBounds)
    #expect(menuBar.highlightedEntry == 0)
    // A separator highlights nothing.
    _ = menuBar.update(.init(pointer: try middle(of: menuBar, entry: 1)), in: barBounds)
    #expect(menuBar.highlightedEntry == nil)
    _ = menuBar.update(.init(pointer: editTitle), in: barBounds)
    #expect(menuBar.openMenu == 1)
}

@Test func altAndAHotkeyOpensAMenuAndTheArrowsMoveThroughIt() throws {
    let menuBar = try bar()

    _ = menuBar.update(keys(.character("N"), alt: true), in: barBounds)
    #expect(menuBar.openMenu == 0)
    #expect(menuBar.highlightedEntry == 0)
    // Down steps over the separator, and wraps.
    _ = menuBar.update(keys(.down), in: barBounds)
    #expect(menuBar.highlightedEntry == 2)
    _ = menuBar.update(keys(.down), in: barBounds)
    #expect(menuBar.highlightedEntry == 0)
    _ = menuBar.update(keys(.up), in: barBounds)
    #expect(menuBar.highlightedEntry == 2)
    #expect(menuBar.update(keys(.enter), in: barBounds) == "clearAll")
}

@Test func leftAndRightMoveBetweenMenusAndEscapeCloses() throws {
    let menuBar = try bar()
    _ = menuBar.update(keys(.character("E"), alt: true), in: barBounds)

    _ = menuBar.update(keys(.right), in: barBounds)
    #expect(menuBar.openMenu == 0)
    _ = menuBar.update(keys(.left), in: barBounds)
    #expect(menuBar.openMenu == 1)
    _ = menuBar.update(keys(.escape), in: barBounds)
    #expect(menuBar.openMenu == nil)
    #expect(menuBar.tookInput)
}

@Test func anItemsHotkeyPicksItWhileItsMenuIsOpen() throws {
    let menuBar = try bar()
    _ = menuBar.update(keys(.character("E"), alt: true), in: barBounds)

    #expect(menuBar.update(keys(.character("R")), in: barBounds) == "redo")
}

@Test func aShortcutPicksItsItemWithItsModifiersExactly() throws {
    let menuBar = try bar()

    #expect(menuBar.update(keys(.character("Z"), control: true), in: barBounds) == "undo")
    #expect(menuBar.update(keys(.character("Z"), control: true, shift: true), in: barBounds) == "redo")
    #expect(menuBar.tookInput)
    #expect(menuBar.update(keys(.character("Z")), in: barBounds) == nil)
}

@Test func disabledItemsAndMenusCantBePicked() throws {
    let menuBar = try bar()

    menuBar.setDisabled(true, named: "undo")
    #expect(menuBar.update(keys(.character("Z"), control: true), in: barBounds) == nil)
    menuBar.setDisabled(true, named: "edit")
    #expect(menuBar.update(keys(.character("Z"), control: true, shift: true), in: barBounds) == nil)
    _ = menuBar.update(press(editTitle), in: barBounds)
    #expect(menuBar.openMenu == nil)
    // Moving from an open menu passes over it.
    _ = menuBar.update(keys(.character("N"), alt: true), in: barBounds)
    _ = menuBar.update(keys(.right), in: barBounds)
    #expect(menuBar.openMenu == 0)
}

@Test func checksAndDisablingAreByName() throws {
    let menuBar = try bar()

    menuBar.setChecked(true, named: "redo")
    menuBar.setDisabled(true, named: "redo")
    #expect(menuBar.isChecked(named: "redo"))
    #expect(menuBar.isDisabled(named: "redo"))
    menuBar.setChecked(false, named: "redo")
    #expect(!menuBar.isChecked(named: "redo"))
}

@Test func theHostCanOpenAMenuByNameAndCloseIt() throws {
    let menuBar = try bar()

    menuBar.open(menuNamed: "edit")
    #expect(menuBar.openMenu == 1)
    #expect(menuBar.highlightedEntry == 0)
    menuBar.close()
    #expect(menuBar.openMenu == nil)
    menuBar.setDisabled(true, named: "edit")
    menuBar.open(menuNamed: "edit")
    menuBar.open(menuNamed: "missing")
    #expect(menuBar.openMenu == nil)
}

@Test func newMenusCloseAnOpenOne() throws {
    let menuBar = try bar()
    _ = menuBar.update(press(notesTitle), in: barBounds)

    menuBar.menus = []
    #expect(menuBar.openMenu == nil)
    #expect(menuBar.update(press(notesTitle), in: barBounds) == nil)
}

// MARK: Windows

@Test func aPickedItemReachesTheFrontWindowAsAPress() throws {
    let manager = WindowManager()
    let frame = WindowFrame(view: UIView(script: try script(notesMenu)))
    var received: [WindowFrame.Event] = []
    #expect(manager.pressMenuItem(named: "newNote") == nil)

    manager.open(frame) { received.append($0) }
    let event = manager.pressMenuItem(named: "newNote")
    #expect(event?.window === frame)
    #expect(event?.event == .view(.pressed(control: "newNote")))
    #expect(received == [.view(.pressed(control: "newNote"))])
}

// MARK: Status items

@Test func aStatusItemDocumentReadsInPlaceOfAWindow() throws {
    let loaded = try UIScript(data: Data("""
        <UIScript>
          <Image name='bell' path='bell.png'/>
          <StatusItem name='news' title='News' image='bell'/>
        </UIScript>
        """.utf8))

    #expect(loaded.statusItem == UIScript.StatusItem(name: "news", title: "News", image: "bell"))
    #expect(loaded.window.size == UIScript.Size(width: 0, height: 0))
}

@Test func aStatusItemThatHoldsAnythingIsOutsideTheSubset() {
    #expect(throws: UIScriptError.unsupportedStatusItem("news", line: 1)) {
        try UIScript(data: Data("<UIScript><StatusItem name='news' title='News'/><Menu name='m' title='M'/></UIScript>".utf8))
    }
    #expect(throws: UIScriptError.unsupportedStatusItem("news", line: 1)) {
        try UIScript(data: Data("<UIScript><StatusItem name='news' title='News' width='90' height='40'/><Region name='r' x='0' y='0' width='10' height='10'/></UIScript>".utf8))
    }
}

@Test func aStatusItemHasNoTitleBarAndNeedsSomethingToShow() {
    #expect(throws: UIScriptError.notAllowedInStatusItem("ToolbarItem", line: 1)) {
        try UIScript(data: Data("<UIScript><StatusItem name='news' title='News'/><ToolbarItem name='t' title='T'/></UIScript>".utf8))
    }
    #expect(throws: UIScriptError.statusItemWithoutTitleOrImage("news")) {
        try UIScript(data: Data("<UIScript><StatusItem name='news'/></UIScript>".utf8))
    }
    #expect(throws: UIScriptError.unknownReference(owner: "news", property: "image", reference: "bell")) {
        try UIScript(data: Data("<UIScript><StatusItem name='news' image='bell'/></UIScript>".utf8))
    }
    #expect(throws: UIScriptError.conflictingElements(first: "Window", second: "StatusItem", line: 1)) {
        try UIScript(data: Data("<UIScript><Window width='10' height='10'/><StatusItem name='news' title='News'/></UIScript>".utf8))
    }
}

// "News" and "12:00" are 32 and 40 wide, with 8 on each side, so they sit at 800 - 48 - 56.
private func barWithStatusItems() throws -> MenuBar {
    let menuBar = try bar()
    menuBar.statusItems = [
        MenuBar.StatusItem(name: "news", title: "News", hasBadge: true),
        MenuBar.StatusItem(name: "clock", title: "12:00"),
    ]
    return menuBar
}

@Test func statusItemsSitAtTheBarsRightEndInOrder() throws {
    let menuBar = try barWithStatusItems()

    #expect(menuBar.statusItemBounds(0, in: barBounds) == Rectangle(x: 800 - 56 - 48, y: 0, width: 48, height: 22))
    #expect(menuBar.statusItemBounds(1, in: barBounds) == Rectangle(x: 800 - 56, y: 0, width: 56, height: 22))
}

@Test func aStatusItemWithNoRoomBesideTheTitlesIsntShown() throws {
    let menuBar = try barWithStatusItems()
    // The titles end at 112, so only the clock fits in 200.
    let narrow = Rectangle(x: 0, y: 0, width: 200, height: 22)

    #expect(menuBar.statusItemBounds(0, in: narrow) == nil)
    #expect(menuBar.statusItemBounds(1, in: narrow) != nil)
    #expect(menuBar.update(press(Vector2(x: 120, y: 10)), in: narrow) == nil)
}

@Test func aPressOnAStatusItemReportsItsName() throws {
    let menuBar = try barWithStatusItems()

    #expect(menuBar.update(press(Vector2(x: 800 - 80, y: 10)), in: barBounds) == "news")
    #expect(menuBar.tookInput)
}

@Test func aPressOnAStatusItemWhileAMenuIsOpenOnlyClosesTheMenu() throws {
    let menuBar = try barWithStatusItems()
    _ = menuBar.update(press(notesTitle), in: barBounds)

    #expect(menuBar.update(press(Vector2(x: 800 - 80, y: 10)), in: barBounds) == nil)
    #expect(menuBar.openMenu == nil)
}

@Test func aStatusItemCanGiveItsOwnWidth() throws {
    let menuBar = try bar()
    menuBar.statusItems = [MenuBar.StatusItem(name: "speed", width: 30)]

    #expect(menuBar.statusItemBounds(0, in: barBounds)?.width == 30)
}

// MARK: Selected items, shortcut labels, and the theme

@Test func selectingAnItemOfAGroupClearsTheOthers() throws {
    let menuBar = try bar()
    let speeds = ["slow", "normal", "fast"]

    menuBar.setSelected("normal", inGroup: speeds)
    menuBar.setSelected("fast", inGroup: speeds)
    #expect(speeds.filter(menuBar.isSelected) == ["fast"])
    menuBar.setSelected(nil, inGroup: speeds)
    #expect(speeds.filter(menuBar.isSelected).isEmpty)
}

@Test func aSelectedItemMakesRoomForItsMarkAsACheckDoes() throws {
    let menuBar = try bar()
    let plain = menuBar.dropDownBounds(of: 0, in: barBounds).width
    menuBar.setSelected("clearAll", inGroup: ["clearAll"])

    // Room for the 14-pixel dot and a 6-pixel gap.
    #expect(menuBar.dropDownBounds(of: 0, in: barBounds).width == max(160, plain + 20))
}

@Test func aShortcutLabelChangesHowWideTheMenuIs() throws {
    let menuBar = try bar()
    // Edit is 176 wide with "Ctrl+Shift+Z"; "Strg+Umschalt+Z" adds 3 characters.
    menuBar.shortcutLabel = { $0.description.replacingOccurrences(of: "Ctrl", with: "Strg").replacingOccurrences(of: "Shift", with: "Umschalt") }

    #expect(menuBar.dropDownBounds(of: 1, in: barBounds).width == 176 + 24)
}

@Test func aThemesMenuColorsFallBackToItsSelectionAndAccent() {
    let theme = InterfaceTheme(accent: .red, selectedItem: .blue)
    let shaded = InterfaceTheme(menuHighlight: .green, menuHighlightedText: .white, menuShadow: .black)

    #expect(theme.menuHighlight == .blue)
    #expect(theme.menuHighlightedText == .red)
    #expect(theme.menuShadow == nil)
    #expect(shaded.menuHighlight == .green && shaded.menuHighlightedText == .white && shaded.menuShadow == .black)
}
