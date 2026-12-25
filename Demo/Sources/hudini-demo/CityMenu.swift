// The city demo's main menu and credits, two shells that take the whole screen in turn.
//
// - The menu (city/mainmenu.uix) and the credits (city/credits.uix) are <Shell> documents, which a
//   WindowManager shows under its windows. Opening the credits puts them in the menu's place.
// - Settings opens the same window as in the city, over the menu. The shell takes only the clicks the window
//   leaves, and a question over the settings makes it wait.
// - The credits' toolbar items switch its tabs with no code of the demo's.
// - The skyline behind them is the demo's own drawing, since neither shell has a style to fill it.
// - The menu slides in from the left, through the manager's shellOffset, and takes no input until it's there.
//
// Scenes for screenshots: citymenu (the main menu), citymenusettings (the settings over it),
// citycredits, and citylicense (the credits' last tab).

import Foundation
import Hudini
import Raylib

/// Runs the city demo from its main menu until the player leaves it, and returns whether to go back to the demo
/// menu, rather than quit. A `scene` of the city's own skips the main menu.
func runCity(theme: InterfaceTheme, scene: String?, screenshot: String?) -> Bool {
    var settings = CitySettings()
    if let scene, !CityMenu.scenes.contains(scene) {
        let city = CityDemo(theme: theme, settings: settings)
        guard city.run(scene: scene, screenshot: screenshot) == .menu else {
            return false
        }
        settings = city.settings
    }
    var scene = scene.flatMap { CityMenu.scenes.contains($0) ? $0 : nil }
    var slidesIn = scene == nil
    while true {
        let menu = CityMenu(theme: theme, settings: settings)
        let ending = menu.run(scene: scene, screenshot: screenshot, slidesIn: slidesIn)
        settings = menu.settings
        switch ending {
        case .demos: return true
        case .quit: return false
        case .newCity: break
        }
        forgetPresses()
        let city = CityDemo(theme: theme, settings: settings)
        guard city.run(scene: nil, screenshot: screenshot) == .menu else {
            return false
        }
        settings = city.settings
        forgetPresses()
        (scene, slidesIn) = (nil, false)
    }
}

/// The main menu and the credits, with the settings window over them.
final class CityMenu {
    /// How the menu ended.
    enum Ending {
        /// The player started a city.
        case newCity

        /// The player went back to the demo menu.
        case demos

        /// The window closed, or a screenshot was taken.
        case quit
    }

    /// The scenes this shows, rather than the city.
    static let scenes = ["citymenu", "citymenusettings", "citycredits", "citylicense"]

    private static let slideLength: Float = 0.35

    private var theme: InterfaceTheme
    private var scale = InterfaceScale.normal
    private let windows = WindowManager()
    private let menu: WindowFrame
    private let credits: WindowFrame
    private let confirm: ConfirmWindow
    private let settingsWindow: SettingsWindow
    private var ending: Ending?
    private var clock: Float = 0

    init(theme: InterfaceTheme, settings: CitySettings) {
        self.theme = theme
        menu = WindowFrame(view: makeCityView(loadCityScript(named: "mainmenu"), theme: theme))
        credits = WindowFrame(view: makeCityView(loadCityScript(named: "credits"), theme: theme))
        confirm = ConfirmWindow(theme: theme)
        settingsWindow = SettingsWindow(theme: theme, confirm: confirm, settings: settings)
        // Nothing here would show it minimized.
        settingsWindow.frame.showsMinimizeButton = false
        menu.view?.setDisabled(true, named: "loadCity")
        credits.view?.setText(Self.fontLicense, named: "licenseText")
    }

    /// What's chosen in the settings.
    var settings: CitySettings {
        settingsWindow.settings
    }

    private static var fontLicense: String {
        guard let url = Bundle.module.url(forResource: "Figtree-OFL", withExtension: "txt", subdirectory: "fonts"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            log("Couldn't read fonts/Figtree-OFL.txt")
            return "The license is missing from this copy. It's the SIL Open Font License, Version 1.1."
        }
        return text
    }

    /// Runs the menu until the player picks a way out of it.
    ///
    /// - Parameters:
    ///   - scene: What a screenshot shows, one of ``scenes``.
    ///   - screenshot: Where to save the screen, which then ends the menu.
    ///   - slidesIn: Whether the menu slides in from the side.
    func run(scene: String?, screenshot: String?, slidesIn: Bool) -> Ending {
        SetWindowTitle("Hudini Demo - CityLimits Style")
        showMainMenu()
        setUp(scene: scene)
        clock = slidesIn ? 0 : Self.slideLength
        var frameCount = 0
        while !WindowShouldClose() {
            update()
            if let ending {
                return ending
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
        switch scene {
        case "citymenusettings":
            settingsWindow.open(in: windows)
        case "citycredits":
            showCredits()
        case "citylicense":
            showCredits()
            credits.view?.setSelected(true, named: "licenseTab")
        default:
            break
        }
    }

    // MARK: Shells

    private func showMainMenu() {
        windows.showShell(menu) { [unowned self] event in
            switch event {
            case .view(.pressed(control: "newCity")): ending = .newCity
            case .view(.pressed(control: "settings")): settingsWindow.open(in: windows)
            case .view(.pressed(control: "credits")): showCredits()
            case .view(.pressed(control: "quit")): ending = .demos
            default: break
            }
        }
    }

    private func showCredits() {
        windows.showShell(credits) { [unowned self] event in
            if event == .view(.pressed(control: "back")) {
                showMainMenu()
            }
        }
    }

    // MARK: Update and draw

    private func update() {
        // The first frame counts the time spent loading, which would be the whole slide.
        clock += min(GetFrameTime(), 1 / 30)
        followTextSize()
        scale.apply {
            // Quick at first, and slowing as it arrives.
            let left = max(0, 1 - (clock / Self.slideLength))
            windows.shellOffset = Vector2(x: -400 * left * left * left, y: 0)
            windows.shellTakesInput = left == 0
            windows.update()
        }
    }

    // The settings' text size counts here too.
    private func followTextSize() {
        let used = settingsWindow.updateTextSize()
        guard used != scale else {
            return
        }
        scale = used
        theme = cityTheme(theme, at: used)
        for frame in [menu, credits, confirm.frame, settingsWindow.frame] {
            show(theme, in: frame, at: used)
        }
    }

    private func draw() {
        BeginDrawing()
        drawSkyline()
        scale.apply {
            windows.draw()
            windows.drawTooltip()
        }
        EndDrawing()
    }

    // A pale sky, and two rows of buildings that go by, the near one faster. It's in the screen's pixels, as
    // the map is, so the text size leaves it alone.
    private func drawSkyline() {
        let (width, height) = (Float(GetScreenWidth()), Float(GetScreenHeight()))
        DrawRectangleGradientV(0, 0, Int(width), Int(height), Color(r: 150, g: 190, b: 222, a: 255), Color(r: 226, g: 236, b: 242, a: 255))
        let rows: [(speed: Float, tallest: Float, step: Float, color: Color)] = [
            (6, 0.34, 58, Color(r: 170, g: 192, b: 212, a: 255)),
            (14, 0.2, 84, Color(r: 122, g: 146, b: 172, a: 255)),
        ]
        for row in rows {
            let travelled = Float(GetTime()) * row.speed
            let first = Int(travelled / row.step)
            for index in first...(first + Int(width / row.step) + 1) {
                // Any repeating mix of heights will do.
                let share = Float((index * 37 + index * index * 11) % 100) / 100
                let tall = height * row.tallest * (0.45 + (0.55 * share))
                let left = (Float(index) * row.step) - travelled
                DrawRectangleRec(Rectangle(x: left, y: height - tall, width: row.step - 6, height: tall), row.color)
            }
        }
    }
}
