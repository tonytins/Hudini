// Opal 3.1: a pretend desktop in the style of early-1990s desktops, for trying menu bars inside
// windows, the other choice PearOS's global menu bar leaves a host.
//
// - There's no global menu bar. The WindowManager's showsMenusInWindows puts each window's menus
//   in a bar of its own, under its title bar, from its document (Resources/opal).
// - A picked item reaches the window's handler as a press, the same as PearOS's apps take theirs
//   through pressMenuItem(named:), so the apps' code doesn't change with the style.
// - Shortcuts belong to the window in front: Ctrl+T stamps the time in Jotter only while Jotter is
//   in front, and Ctrl+Q leaves only from the launcher.
// - The launcher is a grid of apps. A double click, or File > Open, opens the chosen one. Tally's
//   Step menu selects one of its items, and Clock's Settings menu checks items, through the
//   window's own menuBar.
// - The theme highlights menus in navy with white text, through its menuHighlight and
//   menuHighlightedText.
// - Minimized windows sit as icons along the desktop's bottom, and a click brings one back.
//
// Scenes for screenshots: opal (the desktop), opalmenu (Jotter's Edit menu open), and opalstep
// (Tally's Step menu open, By Five selected).

import Foundation
import Hudini
import Raylib

/// Loads one of Opal's documents from `Resources/opal`.
func loadOpalScript(named name: String) -> UIScript {
    do {
        guard let url = Bundle.module.url(forResource: name, withExtension: "uix", subdirectory: "opal") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let script = try UIScript(contentsOf: url)
        logProblems(in: script, file: "opal/\(name).uix")
        return script
    } catch {
        fail("Unable to load opal/\(name).uix: \(error.localizedDescription)")
    }
}

/// Opal's look: grey windows with black text, pale blue title bars, a navy accent, menus
/// highlighted in navy with white text, and square corners, after the desktops of the early 1990s. It takes the demo's fonts, so call it after they
/// load.
func makeOpalTheme() -> InterfaceTheme {
    InterfaceTheme(
        accent: Color(r: 0, g: 0, b: 128, a: 255),
        inputBackground: Color(r: 255, g: 255, b: 255, a: 255),
        closeButton: Color(r: 150, g: 150, b: 150, a: 255),
        closeMark: Color(r: 0, g: 0, b: 0, a: 255),
        minimizeButton: Color(r: 150, g: 150, b: 150, a: 255),
        minimizeMark: Color(r: 0, g: 0, b: 0, a: 255),
        overlay: Color(r: 0, g: 0, b: 0, a: 60),
        error: Color(r: 170, g: 0, b: 0, a: 255),
        panel: Color(r: 192, g: 192, b: 192, a: 255),
        border: Color(r: 64, g: 64, b: 64, a: 255),
        text: Color(r: 0, g: 0, b: 0, a: 255),
        secondaryText: Color(r: 80, g: 80, b: 80, a: 255),
        titleBar: Color(r: 176, g: 196, b: 232, a: 255),
        selectedItem: Color(r: 206, g: 216, b: 244, a: 255),
        menuHighlight: Color(r: 0, g: 0, b: 128, a: 255),
        menuHighlightedText: Color(r: 255, g: 255, b: 255, a: 255),
        font: font,
        monospaceFont: monospaceFont
    )
}

/// A page of text, with the time stamped in from its Edit menu.
final class JotterApp {
    let frame: WindowFrame
    private let view: UIView

    init(theme: InterfaceTheme) {
        view = UIView(script: loadOpalScript(named: "jotter"), theme: theme)
        view.setText("Shopping:\n- opals\n- a new ribbon for the printer\n", named: "page")
        frame = WindowFrame(view: view, title: "Jotter")
        frame.showsMinimizeButton = true
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case .view(.pressed(control: "newPage")), .view(.pressed(control: "clear")):
                view.setText("", named: "page")
            case .view(.pressed(control: "insertTime")):
                let time = Date().formatted(date: .omitted, time: .shortened)
                view.setText((view.text(named: "page") ?? "") + time, named: "page")
            case .view(.pressed(control: "close")):
                windows.close(frame)
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }
}

/// A counter, which counts by the step its Step menu selects, one of a group.
final class TallyApp {
    let frame: WindowFrame
    private let view: UIView
    private var count = 0
    private var step = 1
    private static let steps = ["stepOne": 1, "stepFive": 5, "stepTen": 10]

    init(theme: InterfaceTheme) {
        view = UIView(script: loadOpalScript(named: "tally"), theme: theme)
        frame = WindowFrame(view: view, title: "Tally")
        frame.showsMinimizeButton = true
        setStep(1)
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case .view(.pressed(control: "up")), .view(.pressed(control: "countUp")):
                setCount(count + step)
            case .view(.pressed(control: "down")), .view(.pressed(control: "countDown")):
                setCount(count - step)
            case .view(.pressed(control: "reset")), .view(.pressed(control: "countReset")):
                setCount(0)
            case let .view(.pressed(control: name)) where Self.steps[name] != nil:
                setStep(Self.steps[name] ?? step)
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }

    // Selects the step's item in the window's own menu bar, which clears the group's others.
    func setStep(_ value: Int) {
        step = value
        let name = Self.steps.first { $0.value == step }?.key
        frame.menuBar?.setSelected(name, inGroup: Array(Self.steps.keys))
    }

    private func setCount(_ value: Int) {
        count = value
        view.setText(String(count), named: "count")
    }
}

/// The time, drawn into its region, with seconds and a 24-hour face set from its Settings menu.
final class ClockApp {
    let frame: WindowFrame
    private let view: UIView
    private var showsSeconds = true
    private var isTwentyFourHour = false

    init(theme: InterfaceTheme) {
        view = UIView(script: loadOpalScript(named: "clock"), theme: theme)
        frame = WindowFrame(view: view, title: "Clock")
        frame.showsMinimizeButton = true
        frame.drawRegion = { [unowned self] name, bounds in
            if name == "face" {
                drawFace(in: bounds)
            }
        }
        refreshChecks()
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case .view(.pressed(control: "seconds")):
                showsSeconds.toggle()
                refreshChecks()
            case .view(.pressed(control: "twentyFour")):
                isTwentyFourHour.toggle()
                refreshChecks()
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }

    private func refreshChecks() {
        frame.menuBar?.setChecked(showsSeconds, named: "seconds")
        frame.menuBar?.setChecked(isTwentyFourHour, named: "twentyFour")
    }

    private func drawFace(in bounds: Rectangle) {
        let theme = view.theme
        theme.fillRectangle(bounds, theme.inputBackground)
        theme.outlineRectangle(bounds, theme.border)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = (isTwentyFourHour ? "HH:mm" : "h:mm") + (showsSeconds ? ":ss" : "") + (isTwentyFourHour ? "" : " a")
        let text = formatter.string(from: Date())
        let size = theme.textSizes.largeTitle
        let width = theme.textWidth(of: text, size: size)
        theme.drawText(
            text,
            x: Int(bounds.x + (bounds.width - Float(width)) / 2),
            y: Int(bounds.y + (bounds.height - Float(size)) / 2),
            size: size,
            color: theme.accent
        )
    }
}

// MARK: - The desktop

/// The desktop: the launcher, its apps, and minimized windows as icons along the bottom.
final class Opal {
    private static let iconSize = Vector2(x: 72, y: 44)
    private static let iconGap: Float = 12

    private let theme: InterfaceTheme
    private let windows = WindowManager()
    private let launcherView: UIView
    private let launcher: WindowFrame
    private let jotter: JotterApp
    private let tally: TallyApp
    private let clock: ClockApp
    private let aboutFrame: WindowFrame
    private var isLeaving = false

    init(theme: InterfaceTheme) {
        self.theme = theme
        windows.showsMenusInWindows = true
        launcherView = UIView(script: loadOpalScript(named: "launcher"), theme: theme)
        launcher = WindowFrame(view: launcherView, title: "Opal Launcher")
        launcher.showsCloseButton = false
        launcher.showsMinimizeButton = true
        jotter = JotterApp(theme: theme)
        tally = TallyApp(theme: theme)
        clock = ClockApp(theme: theme)
        aboutFrame = WindowFrame(view: UIView(script: loadOpalScript(named: "about"), theme: theme), title: "About Opal")
    }

    /// Runs the desktop until the player leaves or the window closes. A `scene` sets up what a
    /// screenshot shows: opal, opalmenu, or opalstep.
    func run(scene: String?, screenshot: String?) -> DesktopEnding {
        SetWindowTitle("Hudini Demo - Opal 3.1")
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
        windows.open(launcher, at: Vector2(x: 40, y: 40)) { [unowned self] event in
            handleLauncher(event)
        }
        clock.open(in: windows, at: Vector2(x: 760, y: 40))
        tally.open(in: windows, at: Vector2(x: 520, y: 300))
        jotter.open(in: windows, at: Vector2(x: 140, y: 250))
        launcherView.grid(named: "apps")?.selectedIndex = 0
        refreshLauncher()
        switch scene {
        case "opalmenu":
            jotter.frame.menuBar?.open(menuNamed: "edit")
        case "opalstep":
            windows.bringToFront(tally.frame)
            tally.setStep(5)
            tally.frame.menuBar?.open(menuNamed: "step")
        default:
            break
        }
    }

    private var workArea: Rectangle {
        Rectangle(x: 0, y: 0, width: Float(GetScreenWidth()), height: Float(GetScreenHeight()) - Self.iconSize.y - 28)
    }

    // MARK: The launcher

    private var appFrames: [String: WindowFrame] {
        ["jotter": jotter.frame, "tally": tally.frame, "clock": clock.frame]
    }

    private func handleLauncher(_ event: WindowFrame.Event) {
        switch event {
        case let .view(.submittedItem(control: "apps", index: _, item: name?)):
            openApp(named: name)
        case .view(.pressed(control: "open")):
            if let index = launcherView.grid(named: "apps")?.selectedIndex,
               let name = launcherView.grid(named: "apps")?.items[index].name {
                openApp(named: name)
            }
        case let .view(.pressed(control: name)) where name.hasPrefix("show"):
            openApp(named: name.dropFirst("show".count).lowercased())
        case .view(.pressed(control: "exit")):
            isLeaving = true
        case .view(.pressed(control: "about")):
            windows.open(aboutFrame, modal: true, dimsBehind: true) { [unowned self] event in
                if event == .view(.pressed(control: "ok")) || event == .closeRequested {
                    windows.close(aboutFrame)
                }
            }
        case .minimizeRequested:
            windows.minimize(launcher)
        default:
            break
        }
    }

    private func openApp(named name: String) {
        switch name {
        case "jotter": windows.isOpen(jotter.frame) ? windows.restore(jotter.frame) : jotter.open(in: windows)
        case "tally": windows.isOpen(tally.frame) ? windows.restore(tally.frame) : tally.open(in: windows)
        case "clock": windows.isOpen(clock.frame) ? windows.restore(clock.frame) : clock.open(in: windows)
        default: break
        }
    }

    // Open needs a chosen app, and the Window menu checks the apps that are open.
    private func refreshLauncher() {
        launcher.menuBar?.setDisabled(launcherView.grid(named: "apps")?.selectedIndex == nil, named: "open")
        for (name, frame) in appFrames {
            launcher.menuBar?.setChecked(windows.isOpen(frame), named: "show" + name.prefix(1).uppercased() + name.dropFirst())
        }
    }

    // MARK: Update and draw

    // Where each minimized window's icon sits, left to right along the bottom.
    private func iconBounds(_ index: Int) -> Rectangle {
        Rectangle(
            x: Self.iconGap + Float(index) * (Self.iconSize.x + Self.iconGap),
            y: Float(GetScreenHeight()) - Self.iconSize.y - 14,
            width: Self.iconSize.x,
            height: Self.iconSize.y
        )
    }

    private func update() {
        windows.workArea = workArea
        // Escape leaves Opal, unless it closes a window's menu or a modal window is open.
        let hadOpenMenu = windows.frontWindow?.menuBar?.openMenu != nil
        if IsMouseButtonPressed(.left), !windows.hasModal, !hadOpenMenu,
           let index = windows.minimizedWindows.indices.first(where: { CheckCollisionPointRec(GetMousePosition(), iconBounds($0)) }) {
            windows.restore(windows.minimizedWindows[index])
        } else {
            windows.update()
        }
        if IsKeyPressed(.escape), !hadOpenMenu, !windows.hasModal {
            isLeaving = true
        }
        refreshLauncher()
    }

    private func draw() {
        BeginDrawing()
        ClearBackground(Color(r: 0, g: 112, b: 112, a: 255))
        drawIcons()
        windows.draw()
        windows.drawTooltip()
        EndDrawing()
    }

    // Each minimized window as a small framed tile with its title under it.
    private func drawIcons() {
        let size = theme.textSizes.tooltip
        for (index, frame) in windows.minimizedWindows.enumerated() {
            let icon = iconBounds(index)
            let tile = Rectangle(x: icon.x + 20, y: icon.y, width: 32, height: 26)
            theme.fillRectangle(tile, theme.panel)
            theme.fillTitleBar(Rectangle(x: tile.x, y: tile.y, width: tile.width, height: 7))
            theme.outlineRectangle(tile, theme.border)
            let width = theme.textWidth(of: frame.title, size: size)
            theme.drawText(frame.title, x: Int(icon.x + (icon.width - Float(width)) / 2), y: Int(tile.y + tile.height + 4), size: size, color: Color(r: 255, g: 255, b: 255, a: 255))
        }
    }
}
