// The lemonade stand demo: the tutorial's finished game, with a pause menu.
//
// - The stand's window, the book, the question, the rules, and the look are the tutorial's. See its files in
//   Hudini.docc/Tutorials/Code, which stay a first game with no drawer in it.
// - PauseMenu, in stand/pause.uix, is a <Drawer>. Escape or the Pause button slides it in, and the game stops its own
//   clock while it's open, since a drawer never pauses anything.
// - Closing the stand's window only puts it away: customers keep coming, and the pause menu brings it back to the
//   middle. In the tutorial it ends the day. Here the pause menu's Back to Demos does, and asks first.
// - The Pause button is on a <Shell> (stand/hud.uix), under the drawer and the windows.
//
// Scenes for screenshots: lemonade (the stand, open), lemonadepause (the pause menu, with the stand's window put
// away), and lemonadeevening (the same in the evening, with both windows open).

import Foundation
import Hudini
import Raylib

/// What the stand has. Money is in cents, so it always adds up.
struct Stand {
    var money = 500
    var cups = 8
    var price = 100

    /// Low enough to sell, and high enough that a batch always pays for
    /// the next one.
    static let prices = 25...300
    static let batch = 10
    static let batchCost = 200

    var canSqueeze: Bool {
        money >= Self.batchCost
    }

    /// Buys lemons and makes a batch, if there's money for it.
    mutating func squeeze() {
        guard canSqueeze else {
            return
        }
        money -= Self.batchCost
        cups += Self.batch
    }

    /// Seconds until the next customer. A low price brings them sooner.
    var wait: Double {
        1 + Double(price) / 50
    }

    /// Sells a cup, and returns whether there was one.
    @discardableResult mutating func serve() -> Bool {
        guard cups > 0 else {
            return false
        }
        cups -= 1
        money += price
        return true
    }
}

/// Writes cents as dollars, such as $1.25.
func dollars(_ cents: Int) -> String {
    String(format: "$%.2f", Double(cents) / 100)
}

/// The stand, its windows, and its loop.
final class LemonadeStand {
    static let scenes = ["lemonade", "lemonadepause", "lemonadeevening"]

    private let daylight: InterfaceTheme
    private let dusk: InterfaceTheme
    private let windows = WindowManager()
    private let hud: WindowFrame
    private let pauseMenu: WindowFrame
    private let standWindow: WindowFrame
    private let bookWindow: WindowFrame
    private let questionWindow: WindowFrame

    private var stand = Stand()
    private var untilCustomer: Double
    private var isEvening = false
    private var isLeaving = false

    init() {
        let look = Self.loadLook()
        daylight = InterfaceTheme.standardLight.withAppearance(look, mode: .light, loadFont: { _ in nil })
        dusk = InterfaceTheme.standard.withAppearance(look, mode: .dark, loadFont: { _ in nil })
        let theme = daylight
        func makeFrame(_ name: String, title: String = "") -> WindowFrame {
            WindowFrame(view: UIView(script: Self.loadScript(name, look: look), theme: theme), title: title)
        }
        hud = makeFrame("hud")
        pauseMenu = makeFrame("pause")
        standWindow = makeFrame("stand", title: "Lemonade Stand")
        bookWindow = makeFrame("book", title: "The Book")
        questionWindow = makeFrame("question", title: "Closing Time")
        untilCustomer = stand.wait
        standWindow.view?.setValue(Float(stand.price), named: "price")
        note("Opened with \(dollars(stand.money))")
    }

    /// Runs the stand until the player leaves or the window closes.
    ///
    /// - Parameters:
    ///   - scene: What a screenshot shows, one of ``scenes``.
    ///   - screenshot: Where to save the screen, which then ends the demo.
    /// - Returns: Whether to go back to the demo menu, rather than quit.
    func run(scene: String?, screenshot: String?) -> Bool {
        SetWindowTitle("Hudini Demo - Lemonade Stand")
        setUp(scene: scene)
        var frameCount = 0
        while !WindowShouldClose() {
            update()
            draw()
            // After the drawing, so the click that leaves isn't the demo menu's too.
            if isLeaving {
                return true
            }
            frameCount += 1
            if let screenshot, frameCount == 3 {
                saveScreenshot(to: screenshot)
                return false
            }
        }
        return false
    }

    private func setUp(scene: String?) {
        windows.showShell(hud) { [unowned self] event in
            // Pressed again, it carries on.
            if event == .view(.pressed(control: "pause")), !windows.closeDrawer() {
                pause()
            }
        }
        // Clear of where the pause menu slides in.
        openStand(at: Vector2(x: 310, y: 150))
        guard let scene else {
            return
        }
        // A picture shows a drawer in place, and a player sees it slide.
        windows.drawerSlideTime = 0
        if scene == "lemonadeevening" {
            isEvening = true
            pauseMenu.view?.setSelected(true, named: "evening")
            followTheSun()
            openBook()
        }
        if scene == "lemonadepause" {
            windows.close(standWindow)
        }
        if scene != "lemonade" {
            pause()
        }
    }

    // MARK: Windows

    // Closing it puts it away, and the pause menu brings it back. The day goes on meanwhile.
    private func openStand(at start: Vector2? = nil) {
        windows.open(standWindow, at: start) { [unowned self] event in
            switch event {
            case .view(.pressed(control: "squeeze")):
                stand.squeeze()
                note("Bought lemons for \(dollars(Stand.batchCost))")
            case .view(.pressed(control: "book")):
                openBook()
            case let .view(.changed(control: "price", value: value)):
                stand.price = Int(value)
            case .closeRequested:
                windows.close(standWindow)
            default:
                break
            }
        }
        windows.bringToFront(standWindow)
    }

    private func openBook() {
        windows.open(bookWindow, at: Vector2(x: 310, y: 390)) { [unowned self] event in
            if event == .closeRequested {
                windows.close(bookWindow)
            }
        }
        windows.bringToFront(bookWindow)
    }

    private func pause() {
        windows.openDrawer(pauseMenu) { [unowned self] event in
            switch event {
            // Its handle and Escape carry on too.
            case .view(.pressed(control: "resume")), .closeRequested:
                windows.closeDrawer()
            case .view(.pressed(control: "showStand")):
                windows.closeDrawer()
                openStand()
                windows.center(standWindow)
            case .view(.pressed(control: "showBook")):
                windows.closeDrawer()
                openBook()
                windows.center(bookWindow)
            case let .view(.toggled(control: "evening", isOn: isOn)):
                isEvening = isOn
                followTheSun()
            case .view(.pressed(control: "leave")):
                askToLeave()
            default:
                break
            }
        }
    }

    // Asks before the day ends, since leaving loses it.
    private func askToLeave() {
        windows.open(questionWindow, modal: true, dimsBehind: true) { [unowned self] event in
            switch event {
            case .view(.pressed(control: "close")):
                isLeaving = true
            case .view(.pressed(control: "keep")), .closeRequested:
                windows.close(questionWindow)
            default:
                break
            }
        }
        windows.center(questionWindow)
    }

    // Changes every window's look, open or not.
    private func followTheSun() {
        for frame in [hud, pauseMenu, standWindow, bookWindow, questionWindow] {
            frame.theme = isEvening ? dusk : daylight
            frame.view?.theme = frame.theme
        }
    }

    // MARK: The day

    private func update() {
        windows.update()
        // A window in front has the keyboard rather than the drawer, so an Escape nobody used is the game's to act on.
        if IsKeyPressed(.escape), !windows.tookInput, !windows.hasModal, !windows.closeDrawer() {
            pause()
        }
        if windows.drawer == nil {
            untilCustomer -= Double(GetFrameTime())
        }
        if untilCustomer <= 0 {
            if stand.serve() {
                note("Sold a cup for \(dollars(stand.price))")
            }
            untilCustomer = stand.wait
        }
        showStand()
    }

    private func note(_ line: String) {
        bookWindow.view?.list(named: "lines")?.items.append(line)
    }

    private func showStand() {
        let money = dollars(stand.money)
        let cost = dollars(Stand.batchCost)
        questionWindow.view?.setText("You have \(money) in the till.", named: "made")
        pauseMenu.view?.setText("\(money) in the till, and \(stand.cups) \(stand.cups == 1 ? "cup" : "cups") left.", named: "about")
        let view = standWindow.view
        view?.setText(money, named: "money")
        view?.setText("Cups left: \(stand.cups)", named: "cups")
        view?.setText(dollars(stand.price), named: "priceValue")
        view?.setDisabled(!stand.canSqueeze, named: "squeeze")
        view?.setText(stand.canSqueeze ? "\(Stand.batch) more cups for \(cost)" : "You need \(cost) for lemons", named: "cost")
    }

    // MARK: Drawing

    private func draw() {
        BeginDrawing()
        drawLawn()
        windows.draw()
        windows.drawTooltip()
        EndDrawing()
    }

    // The tutorial's lawn, which was 640 by 400, as large as the screen has room for and against its right side.
    private func drawLawn() {
        let (width, height) = (Float(GetScreenWidth()), Float(GetScreenHeight()))
        let scale = min(width / 640, height / 400)
        let horizon = height * 0.425
        func fill(_ x: Float, _ y: Float, _ wide: Float, _ tall: Float, _ color: Color) {
            DrawRectangleRec(
                Rectangle(x: width - ((640 - x) * scale), y: horizon + ((y - 170) * scale), width: wide * scale, height: tall * scale),
                color
            )
        }
        ClearBackground(isEvening ? Color(r: 48, g: 74, b: 62, a: 255) : Color(r: 126, g: 176, b: 98, a: 255))
        let sky = isEvening ? Color(r: 44, g: 48, b: 84, a: 255) : Color(r: 150, g: 200, b: 226, a: 255)
        DrawRectangleRec(Rectangle(x: 0, y: 0, width: width, height: horizon), sky)

        let wood = Color(r: 150, g: 104, b: 64, a: 255)
        fill(408, 130, 8, 190, wood)
        fill(584, 130, 8, 190, wood)
        fill(396, 230, 208, 90, wood)
        // The counter has room for nine.
        for cup in 0..<min(stand.cups, 9) {
            fill(404 + (Float(cup) * 22), 212, 12, 18, Color(r: 250, g: 226, b: 120, a: 255))
        }
        for stripe in 0..<8 {
            let color = stripe.isMultiple(of: 2) ? Color(r: 244, g: 206, b: 84, a: 255) : Color(r: 250, g: 246, b: 232, a: 255)
            fill(388 + (Float(stripe) * 28), 100, 28, 44, color)
        }
    }

    // MARK: Files

    private static func url(_ name: String, _ kind: String) -> URL {
        guard let url = Bundle.module.url(forResource: name, withExtension: kind, subdirectory: "stand") else {
            fail("The demo's stand/\(name).\(kind) is missing.")
        }
        return url
    }

    private static func loadLook() -> Appearance {
        do {
            return try Appearance(contentsOf: url("appearance", "xml"))
        } catch {
            fail("Unable to load stand/appearance.xml: \(error.localizedDescription)")
        }
    }

    private static func loadScript(_ name: String, look: Appearance) -> UIScript {
        do {
            let script = try UIScript(contentsOf: url(name, "uix"), appearance: look)
            logProblems(in: script, file: "stand/\(name).uix")
            return script
        } catch {
            fail("Unable to load stand/\(name).uix: \(error.localizedDescription)")
        }
    }
}
