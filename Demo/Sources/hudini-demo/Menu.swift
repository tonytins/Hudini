import Hudini
import Raylib

/// The demos the opening menu offers.
enum DemoChoice: String, CaseIterable {
    /// The Sims-style demo in `main.swift`: a property chat, a control panel, and Maxis'
    /// `.uis` and CST formats.
    case sims

    /// The CityLimits-style demo in `CityDemo.swift`: a city map with HUD panels, and windows run
    /// by a `WindowManager`.
    case city

    /// The PearOS demo in `PearOS.swift`: a pretend desktop with a global menu bar that follows
    /// the window in front.
    case pearos

    /// The Opal 3.1 demo in `Opal.swift`: a pretend desktop with a menu bar inside each window.
    case opal

    /// The lemonade stand in `LemonadeStand.swift`: the tutorial's finished game, with a pause menu
    /// that slides in from the side.
    case lemonade

    /// The departure board in `DepartureBoard.swift`: a railway station's screen, whose trains are scenes that
    /// come, go, and change places.
    case station

    /// Its name on the menu.
    var title: String {
        switch self {
        case .sims: "The Sims style"
        case .city: "CityLimits style"
        case .pearos: "PearOS"
        case .opal: "Opal 3.1"
        case .lemonade: "Lemonade Stand"
        case .station: "Departure Board"
        }
    }

    /// What the menu says about it.
    var note: String {
        switch self {
        case .sims: "A chat over a control panel, and windows read from Maxis' files."
        case .city: "A city map with panels, windows, and a budget that pauses it."
        case .pearos: "A desktop with one menu bar, which follows the window in front."
        case .opal: "A desktop where each window has its own menu bar."
        case .lemonade: "The tutorial's game, with a pause menu that slides in."
        case .station: "A station's trains, which come, go, and run late when you hold them."
        }
    }
}

/// Whether the menu shows the light twin of Hudini's default look. It's kept while the demo runs, so
/// coming back to the menu finds it as it was left.
var isMenuLight = false

/// Shows the opening menu until the player picks a demo, and returns it, or `nil` to quit.
///
/// The menu is in Hudini's default look, as a game that hasn't chosen one gets it.
/// With a `screenshot` path, it draws a few frames, saves the screen there, and returns `nil`.
func showMenu(screenshot: String?) -> DemoChoice? {
    SetWindowTitle("Hudini Demos")
    let script = loadUIScript(named: "menu")
    let view = UIView(script: script)
    let size = Vector2(x: script.window.size.width, y: script.window.size.height)
    view.setRows(DemoChoice.allCases.map { demo in
        SceneRow(name: demo.rawValue, values: ["title": .text(demo.title), "note": .text(demo.note)])
    }, of: "demos")
    // An entry's title and note are on top of its button, so the menu draws only what's under them: a fill,
    // which is brighter for the entry with the keyboard or the pointer.
    view.drawButton = { [unowned view] name, bounds, state in
        guard name.hasPrefix("demos/") else {
            return false
        }
        let theme = view.theme
        let isLit = view.focusedControl == name || state != .normal
        theme.fillRectangle(bounds, isLit ? theme.selectedItem : theme.page)
        return true
    }
    showMenuLook(in: view)
    var frameCount = 0
    while !WindowShouldClose() {
        let origin = Vector2(
            x: ((Float(GetScreenWidth()) - size.x) / 2).rounded(),
            y: ((Float(GetScreenHeight()) - size.y) / 2).rounded()
        )
        // The first entry has the keyboard until Tab moves it, and again after a click takes it away.
        if view.focusedControl == nil {
            view.focus(named: "demos")
        }
        for event in view.update(at: origin) {
            switch event {
            case .pressed(control: "dark"):
                isMenuLight = false
                showMenuLook(in: view)
            case .pressed(control: "light"):
                isMenuLight = true
                showMenuLook(in: view)
            case .pressed(control: "quit"):
                return nil
            case let .pressed(control: name):
                if let demo = DemoChoice.allCases.first(where: { name == "demos/\($0.rawValue)/open" }) {
                    return demo
                }
            default:
                break
            }
        }

        BeginDrawing()
        ClearBackground(isMenuLight ? Color(r: 174, g: 183, b: 193, a: 255) : Color(r: 18, g: 22, b: 27, a: 255))
        let panel = Rectangle(x: origin.x, y: origin.y, width: size.x, height: size.y)
        view.theme.fillRectangle(panel, view.theme.panel)
        view.theme.outlineRectangle(panel, view.theme.border)
        view.draw(at: origin)
        EndDrawing()

        frameCount += 1
        if let screenshot, frameCount == 3 {
            saveScreenshot(to: screenshot)
            return nil
        }
    }
    return nil
}

/// Draws the menu in the look that's chosen, and fills that look's button.
private func showMenuLook(in view: UIView) {
    view.theme = isMenuLight ? .standardLight : .standard
    view.setSelected(!isMenuLight, named: "dark")
    view.setSelected(isMenuLight, named: "light")
}

/// Drops the click or key that left one screen, so it isn't also the next one's. The same press counts until
/// the frame ends.
func forgetPresses() {
    PollInputEvents()
}

/// Whether a `--screenshot` failed to save, so the demo can exit with an error.
var screenshotFailed = false

/// Saves the screen as an image for the demos' `--screenshot`, noting a failure in
/// `screenshotFailed`.
func saveScreenshot(to path: String) {
    let image = LoadImageFromScreen()
    defer {
        UnloadImage(image)
    }
    if !ExportImage(image, path) {
        screenshotFailed = true
    }
}
