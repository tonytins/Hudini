// PearOS: a pretend desktop with a global menu bar, for trying Hudini's MenuBar.
//
// - The bar along the top is a MenuBar. PearOS's own menus are the PearOS menu, in bold, a Window
//   menu it builds from the open windows, checking the one in front, and Help. The front window's
//   menus go between the PearOS and Window menus, from its document (pearos/notes.uix and
//   pearos/lamp.uix), and change as another window comes to the front.
// - Notes' menu titles come from a string table (uitext/_7_pearos.cst), and PearOS settles every
//   menu's hotkeys, so a title without one, or a translated one, still has a letter to underline.
// - Notes' Help menu has role="help", so it merges into PearOS's Help, its item first. Its Delete
//   Note item is disabled while no note is chosen. Lamp's menu is written in the flat form, and
//   checks the light that's on.
// - Items from a window's menus reach its handler as presses, through the WindowManager's
//   pressMenuItem(named:), so each window handles its menu items and buttons in one switch.
// - The WindowManager's work area starts below the bar, so no window can slide under it.
// - PearOS's look comes from an appearance document (pearos/appearance.xml), after Distro Tycoon
//   2's: a shared <Theme>, then one for light and one for dark. PearOS > Dark Mode applies the
//   other one and hands the new theme to the bar and every window.
// - Two status items sit at the bar's right end: the inbox, read from a <StatusItem> document
//   (pearos/inbox.uix), with a badge until its message is read, and the uptime, a title-only item
//   PearOS updates each frame.
//
// Scenes for screenshots: pearos (the desktop), pearosmenu (Notes' menu open, Delete Note
// disabled), pearoshelp (the merged Help menu), pearoswindow (the Window menu, Lamp checked), and
// pearosdark (the desktop in dark mode, with PearOS's menu open). Each shows the inbox's badge.

import Foundation
import Hudini
import Raylib

/// Loads PearOS's appearance, its light and dark themes, from `Resources/pearos`.
func loadPearAppearance() -> Appearance {
    do {
        guard let url = Bundle.module.url(forResource: "appearance", withExtension: "xml", subdirectory: "pearos") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let appearance = try Appearance(contentsOf: url)
        for ignored in appearance.ignoredAttributes {
            log("pearos/appearance.xml line \(ignored.line): \(ignored.element) ignores '\(ignored.attribute)'")
        }
        return appearance
    } catch {
        fail("Unable to load pearos/appearance.xml: \(error.localizedDescription)")
    }
}

/// Loads one of PearOS's documents from `Resources/pearos`.
func loadPearScript(named name: String) -> UIScript {
    do {
        guard let url = Bundle.module.url(forResource: name, withExtension: "uix", subdirectory: "pearos") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let script = try UIScript(contentsOf: url)
        logProblems(in: script, file: "pearos/\(name).uix")
        return script
    } catch {
        fail("Unable to load pearos/\(name).uix: \(error.localizedDescription)")
    }
}

// MARK: - Apps

/// A list of notes, with a field to add one. Its menus add, delete, and clear notes.
final class NotesApp {
    let frame: WindowFrame
    private let view: UIView
    /// Asked to show the app's tips, which the desktop's help window does.
    var showTips: () -> Void = {}

    init(theme: InterfaceTheme) {
        view = UIView(script: loadPearScript(named: "notes"), theme: theme, resolveString: demoString)
        view.list(named: "notes")?.items = ["Buy pears", "Water the lamp", "Try every menu"]
        frame = WindowFrame(view: view, title: "Notes")
        frame.showsMinimizeButton = true
    }

    /// Whether a note is chosen, so Delete Note can be picked.
    var hasChosenNote: Bool {
        view.list(named: "notes")?.selectedIndex != nil
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case let .view(.submittedForm(form: "newNoteForm", texts: texts)):
                addNote(texts["draft"] ?? "")
            case .view(.pressed(control: "newNote")):
                view.setText("", named: "draft")
                view.textField(named: "draft")?.setFocused(true)
            case .view(.pressed(control: "deleteNote")):
                deleteChosenNote()
            case .view(.pressed(control: "clearAll")):
                view.list(named: "notes")?.items = []
            case .view(.pressed(control: "notesTips")):
                showTips()
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }

    /// Chooses a note, as a scene shows it.
    func choose(_ index: Int) {
        view.list(named: "notes")?.selectedIndex = index
    }

    // The form empties the field itself, and submits it even when it's blank.
    private func addNote(_ text: String) {
        let note = text.trimmingCharacters(in: .whitespaces)
        guard !note.isEmpty else {
            return
        }
        view.list(named: "notes")?.items.append(note)
    }

    private func deleteChosenNote() {
        guard let list = view.list(named: "notes"), let index = list.selectedIndex else {
            return
        }
        list.items.remove(at: index)
        list.selectedIndex = nil
    }
}

/// A lamp whose light and brightness change from its menu or its slider.
final class LampApp {
    enum Light: String, CaseIterable {
        case warm, cool, daylight

        var color: Color {
            switch self {
            case .warm: Color(r: 255, g: 196, b: 120, a: 255)
            case .cool: Color(r: 150, g: 200, b: 255, a: 255)
            case .daylight: Color(r: 250, g: 250, b: 240, a: 255)
            }
        }
    }

    let frame: WindowFrame
    private let view: UIView
    private(set) var light = Light.warm
    private var brightness: Float = 70

    init(theme: InterfaceTheme) {
        view = UIView(script: loadPearScript(named: "lamp"), theme: theme)
        view.setValue(brightness, named: "brightness")
        frame = WindowFrame(view: view, title: "Lamp")
        frame.showsMinimizeButton = true
        frame.drawRegion = { [unowned self] name, bounds in
            if name == "lamp" {
                drawLamp(in: bounds)
            }
        }
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case let .view(.pressed(control: name)) where Light(rawValue: name) != nil:
                light = Light(rawValue: name) ?? light
            case .view(.pressed(control: "brighter")):
                setBrightness(brightness + 10)
            case .view(.pressed(control: "dimmer")):
                setBrightness(brightness - 10)
            case let .view(.changed(control: "brightness", value: value)):
                brightness = value
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }

    private func setBrightness(_ value: Float) {
        brightness = min(max(value, 0), 100)
        view.setValue(brightness, named: "brightness")
    }

    // A glow, then the bulb, dimmed by the brightness, over a dark room.
    private func drawLamp(in bounds: Rectangle) {
        let theme = view.theme
        theme.fillRectangle(bounds, Color(r: 24, g: 26, b: 34, a: 255))
        let center = Vector2(x: bounds.x + bounds.width / 2, y: bounds.y + bounds.height / 2 - 8)
        let strength = brightness / 100
        var glow = light.color
        glow.a = UInt8(90 * strength)
        DrawCircleGradient(center, 30 + 50 * strength, glow, Color(r: 0, g: 0, b: 0, a: 0))
        var bulb = light.color
        bulb.a = UInt8(80 + 175 * strength)
        DrawCircleV(center, 22, bulb)
        DrawRectangleRec(Rectangle(x: center.x - 9, y: center.y + 20, width: 18, height: 14), theme.secondaryText)
        theme.outlineRectangle(bounds, theme.border)
    }
}

// MARK: - The desktop

/// How a desktop demo, PearOS or Opal, ended.
enum DesktopEnding {
    /// The player chose to go back to the demo menu.
    case menu

    /// The window closed, or a screenshot was taken.
    case quit
}

/// The desktop: the menu bar, the apps' windows, and PearOS's own windows.
final class PearOS {
    private static let barHeight: Float = 24

    private let baseTheme: InterfaceTheme
    private let appearance = loadPearAppearance()
    private var theme: InterfaceTheme
    private var isDarkMode = false
    private let windows = WindowManager()
    private let menuBar: MenuBar
    private let notes: NotesApp
    private let lamp: LampApp
    private let aboutFrame: WindowFrame
    private let helpView: UIView
    private let helpFrame: WindowFrame
    private var isLeaving = false

    private static let desktopHelp = """
        PearOS is a pretend desktop for trying Hudini's global menu bar.

        The bar shows PearOS's own menus, then the menus of the window in front. Click a window to \
        bring it forward, and watch the bar change.

        Open a menu with a click, or with Alt and its underlined letter. The arrow keys move through \
        it, and Enter picks. Shortcuts such as Ctrl+N work with every menu closed.

        Window lists the open windows, and brings back a minimized one.

        Inbox, at the bar's right end, is a status item. Its dot means there's a message.

        PearOS > Back to Demos, or Ctrl+Q, leaves.
        """

    private static let inboxMessage = """
        Welcome to PearOS!

        This message came from Inbox, a status item at the menu bar's right end. A status item is \
        a button the bar draws after the menus. Its document has a <StatusItem> where a window's \
        has a <Window>.

        The dot on Inbox went away when you opened this.
        """

    private static let notesTips = """
        Notes keeps a list of short notes.

        Type in the field and press Enter or Add. New Note (Ctrl+N) clears the field and puts the \
        cursor in it.

        Choose a note, then Delete Note (Ctrl+D) removes it. Delete Note stays grey until a note is \
        chosen.

        This item comes from Notes' own Help menu, which joins PearOS's.
        """

    /// Creates the desktop in its light look, from `baseTheme`, which gives the fonts its
    /// appearance leaves out.
    init(baseTheme: InterfaceTheme) {
        self.baseTheme = baseTheme
        let theme = baseTheme.withAppearance(appearance, mode: .light, loadFont: loadAppearanceFont)
        self.theme = theme
        menuBar = MenuBar(theme: theme)
        menuBar.emphasizesFirstMenu = true
        guard let inbox = loadPearScript(named: "inbox").statusItem else {
            fail("pearos/inbox.uix describes no status item.")
        }
        menuBar.statusItems = [
            MenuBar.StatusItem(inbox),
            MenuBar.StatusItem(name: "uptime", title: ""),
        ]
        menuBar.statusItems[0].hasBadge = true
        notes = NotesApp(theme: theme)
        lamp = LampApp(theme: theme)
        let aboutView = UIView(script: loadPearScript(named: "about"), theme: theme)
        aboutFrame = WindowFrame(view: aboutView, title: "About PearOS")
        helpView = UIView(script: loadPearScript(named: "help"), theme: theme)
        helpFrame = WindowFrame(view: helpView, title: "PearOS Help")
        helpFrame.showsMinimizeButton = true
        notes.showTips = { [unowned self] in
            showHelp(title: "Notes Tips", text: Self.notesTips)
        }
    }

    /// Runs the desktop until the player leaves or the window closes. A `scene` sets up what a
    /// screenshot shows: pearos, pearosmenu, pearoshelp, pearoswindow, or pearosdark.
    func run(scene: String?, screenshot: String?) -> DesktopEnding {
        SetWindowTitle("Hudini Demo - PearOS")
        setUp(scene: scene)
        var frameCount = 0
        while !WindowShouldClose() {
            update()
            if isLeaving {
                return .menu
            }
            draw()
            frameCount += 1
            if let screenshot, frameCount == 3 {
                saveScreenshot(to: screenshot)
                return .quit
            }
        }
        return .quit
    }

    private func setUp(scene: String?) {
        windows.workArea = workArea
        lamp.open(in: windows, at: Vector2(x: 420, y: 110))
        notes.open(in: windows, at: Vector2(x: 80, y: 70))
        refreshMenus()
        switch scene {
        case "pearosmenu":
            menuBar.open(menuNamed: "notesMenu")
        case "pearoshelp":
            menuBar.open(menuNamed: "help")
        case "pearoswindow":
            windows.bringToFront(lamp.frame)
            refreshMenus()
            menuBar.open(menuNamed: "window")
        case "pearosdark":
            setDarkMode(true)
            notes.choose(1)
            refreshMenus()
            menuBar.open(menuNamed: "system")
        default:
            notes.choose(1)
            refreshMenus()
        }
    }

    // MARK: Menus

    private var screen: Vector2 {
        Vector2(x: Float(GetScreenWidth()), y: Float(GetScreenHeight()))
    }

    private var barBounds: Rectangle {
        Rectangle(x: 0, y: 0, width: screen.x, height: Self.barHeight)
    }

    private var workArea: Rectangle {
        Rectangle(x: 0, y: Self.barHeight, width: screen.x, height: screen.y - Self.barHeight)
    }

    // Every window PearOS can show, in the order the Window menu lists them.
    private var allFrames: [WindowFrame] {
        [notes.frame, lamp.frame, helpFrame]
    }

    // PearOS's own menus. The Window menu lists the open windows by index, so `window0` is the
    // first of `allFrames`.
    private var desktopMenus: [UIScript.Menu] {
        let openFrames = allFrames.enumerated().filter { windows.isOpen($0.element) }
        let windowItems = openFrames.map { index, frame in
            UIScript.Menu.Entry.item(.init(name: "window\(index)", title: frame.title))
        }
        return [
            UIScript.Menu(name: "system", title: "PearOS", hotkey: "P", entries: [
                .item(.init(name: "about", title: "About PearOS", hotkey: "A")),
                .item(.init(name: "darkMode", title: "Dark Mode", hotkey: "D")),
                .separator,
                .item(.init(name: "leave", title: "Back to Demos", hotkey: "B", shortcut: UIScript.Shortcut("Ctrl+Q"))),
            ]),
            UIScript.Menu(name: "window", title: "Window", hotkey: "W", entries: [
                .item(.init(name: "minimize", title: "Minimize", hotkey: "M", shortcut: UIScript.Shortcut("Ctrl+M"))),
                .separator,
            ] + windowItems),
            UIScript.Menu(name: "help", title: "Help", hotkey: "H", role: .help, entries: [
                .item(.init(name: "desktopHelp", title: "PearOS Help", hotkey: "P")),
            ]),
        ]
    }

    // Puts the front window's menus before PearOS's Window menu, settles the hotkeys, and marks
    // what's checked and disabled. The menus are only replaced when they change, since replacing
    // them closes an open one.
    private func refreshMenus() {
        let documentMenus = windows.frontWindow?.view?.menus ?? []
        let menus = UIScript.Menu.withUniqueHotkeys(
            UIScript.Menu.merging(documentMenus, into: desktopMenus, at: .before(menuNamed: "window"))
        )
        if menus != menuBar.menus {
            menuBar.menus = menus
        }
        for (index, frame) in allFrames.enumerated() {
            menuBar.setChecked(windows.frontWindow === frame, named: "window\(index)")
        }
        for light in LampApp.Light.allCases {
            menuBar.setChecked(lamp.light == light, named: light.rawValue)
        }
        menuBar.setChecked(isDarkMode, named: "darkMode")
        menuBar.setDisabled(!notes.hasChosenNote, named: "deleteNote")
        menuBar.setDisabled(windows.frontWindow == nil || windows.hasModal, named: "minimize")
        menuBar.setDisabled(windows.hasModal, named: "window")
    }

    private func handleMenuItem(_ name: String) {
        switch name {
        case "about":
            windows.open(aboutFrame, modal: true, dimsBehind: true) { [unowned self] event in
                if event == .view(.pressed(control: "ok")) || event == .closeRequested {
                    windows.close(aboutFrame)
                }
            }
        case "darkMode":
            setDarkMode(!isDarkMode)
        case "leave":
            isLeaving = true
        case "minimize":
            if let front = windows.frontWindow {
                windows.minimize(front)
            }
        case "desktopHelp":
            showHelp(title: "PearOS Help", text: Self.desktopHelp)
        case "inbox":
            menuBar.statusItems[0].hasBadge = false
            showHelp(title: "Inbox", text: Self.inboxMessage)
        case "uptime":
            break
        case let name where name.hasPrefix("window"):
            if let index = Int(name.dropFirst("window".count)), allFrames.indices.contains(index) {
                windows.restore(allFrames[index])
            }
        default:
            // Not one of PearOS's own, so it's from the front window's menus.
            windows.pressMenuItem(named: name)
        }
    }

    // Applies the appearance's light or dark theme, and hands it to the bar and every window, each
    // of which passes it on to its view.
    private func setDarkMode(_ isDark: Bool) {
        isDarkMode = isDark
        theme = baseTheme.withAppearance(appearance, mode: isDark ? .dark : .light, loadFont: loadAppearanceFont)
        menuBar.theme = theme
        for frame in allFrames + [aboutFrame] {
            frame.theme = theme
        }
    }

    private func showHelp(title: String, text: String) {
        helpFrame.title = title
        helpView.setText(text, named: "helpText")
        windows.open(helpFrame) { [unowned self, unowned windows] event in
            handleCloseAndMinimize(event, of: helpFrame, in: windows)
        }
    }

    // MARK: Update and draw

    private func update() {
        windows.workArea = workArea
        updateUptime()
        refreshMenus()
        // The bar comes first: an open menu sits over the windows, and takes the input from them.
        if let picked = menuBar.update(in: barBounds) {
            handleMenuItem(picked)
        }
        if !menuBar.tookInput {
            windows.update()
            if IsKeyPressed(.escape), !windows.hasModal {
                isLeaving = true
            }
        }
        refreshMenus()
    }

    private func draw() {
        BeginDrawing()
        drawSky()
        drawDesktopNote()
        windows.draw()
        // The bar draws over the windows, so its open menu does too. It fades as title bars do.
        DrawRectangleGradientV(0, 0, GetScreenWidth(), Int(Self.barHeight), theme.titleBar, theme.titleBarBottom ?? theme.titleBar)
        DrawRectangle(0, Int(Self.barHeight) - 1, GetScreenWidth(), 1, theme.border)
        menuBar.draw(in: barBounds)
        windows.drawTooltip()
        EndDrawing()
    }

    // How long PearOS has been up, in the last status item.
    private func updateUptime() {
        let seconds = Int(GetTime())
        menuBar.statusItems[1].title = String(format: "Up %d:%02d", seconds / 60, seconds % 60)
    }

    // The sky behind the windows takes the accent's hue, as Distro Tycoon 2's does: deep blue
    // to pale at the horizon in light mode, and night to dusk in dark.
    private func drawSky() {
        let hsv = ColorToHSV(theme.accent)
        func tint(_ share: Float, _ value: Float) -> Color {
            ColorFromHSV(hsv.x, hsv.y * share, value)
        }
        let (top, bottom) = isDarkMode ? (tint(0.85, 0.18), tint(0.45, 0.4)) : (tint(0.893, 0.549), tint(0.297, 0.949))
        DrawRectangleGradientV(0, 0, GetScreenWidth(), GetScreenHeight(), top, bottom)
    }

    private func drawDesktopNote() {
        let text = "PearOS: the menu bar follows the window in front."
        let size = theme.textSizes.tooltip
        let color = isDarkMode ? Color(r: 220, g: 225, b: 235, a: 200) : Color(r: 40, g: 50, b: 70, a: 200)
        theme.drawText(text, x: 16, y: Int(screen.y) - size - 12, size: size, color: color)
    }
}
