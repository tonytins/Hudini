// Hudini's demos. The demo opens on a menu (Menu.swift, Resources/menu.uix) offering six:
//
// - The Sims style, the rest of this file: a property chat window over a control panel that
//   swaps between modes, with a lemonade stand that sits inside the control panel or in its own
//   window, and an auto-hiding debug bar. The options open a window for moving to another lot.
//   The chat, control panel, and windows are UIScript XML. The control panel is one <Panel>, and
//   its parts are scenes in Resources/panel. The stand and the bar are Maxis' .uis format, and the
//   stand is a scene that the control panel and its window each place. The text comes from CST
//   tables.
// - CityLimits style, in CityDemo.swift with its documents in Resources/city: a city map under HUD
//   panels, with windows run by a WindowManager, each with its own handler. It's the shape a Swift
//   port of CityLimits, the game Hudini grew out of, could take.
// - PearOS, in PearOS.swift with its documents in Resources/pearos: a pretend desktop whose global
//   menu bar shows its own menus, then the menus of the window in front.
// - Opal 3.1, in Opal.swift with its documents in Resources/opal: a pretend desktop with a menu bar
//   inside each window instead.
// - Lemonade Stand, in LemonadeStand.swift with its documents in Resources/stand: the tutorial's finished
//   game, with a pause menu that slides in from the side.
// - Departure Board, in DepartureBoard.swift with its documents in Resources/station: a railway station's
//   screen, whose trains are scenes that come, go, and change places. Its rules are in Timetable.swift.
//
// All but the Sims demo can go back to the menu. The Sims demo runs to the end of this file, so
// it can't.
//
// Usage: hudini-demo [--demo sims|city|pearos|opal|lemonade|station] [--screenshot <file.png>] [--scene <name>] [--pointer <x> <y>]
//                    [--font <file>] [--monospace-font <file>]
//
// --demo skips the menu. A scene also picks its demo, and a screenshot with neither shows the Sims
// demo's live scene. Scenes are for checking the interface without input:
// - menu and menulight: the opening menu, in the default look and its light twin.
// - The Sims demo: live, stats, options, stand, standwindow, movelot, and accent, which shows the
//   options panel after its Accent Color button is pressed.
// - The city demo's main menu: citymenu, citymenusettings, citycredits, and citylicense. See
//   CityMenu.swift.
// - The city demo: city, citybudget, cityconfirm, cityordinances, citylevels, citypetition,
//   citymilestones, cityearned, citymeet, cityadvisors, citysettings, and citylarge. See CityDemo.swift.
// - PearOS: pearos, pearosmenu, pearoshelp, pearoswindow, and pearosdark. See PearOS.swift.
// - Opal 3.1: opal, opalmenu, and opalstep. See Opal.swift.
// - Lemonade Stand: lemonade, lemonadepause, and lemonadeevening. See LemonadeStand.swift.
// - Departure Board: station, stationboarding, and stationnight. See DepartureBoard.swift.
// --pointer holds the pointer in place, and a screenshot then waits long enough to show a tooltip.
// --font draws the interface in a font file, such as a .ttf. The menu shows Hudini's own font, and the
// city, the Sims demo, and PearOS take theirs from their appearances, which win over --font, so it shows on Opal.
// --monospace-font draws text whose style asks for `font="monospace"`, such as the options panel's
// notes, in a fixed-width font file.

import Foundation
import Hudini
import Raylib
import SwiftCST


func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

func log(_ message: String) {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
}

func logProblems(in script: UIScript, file: String) {
    for ignored in script.ignoredAttributes {
        log("\(ignored.scene ?? file) line \(ignored.line): \(ignored.element) ignores '\(ignored.attribute)'")
    }
    for note in script.conversionNotes {
        log("\(note.scene ?? file) line \(note.line): \(note.message)")
    }
}

/// The Sims demo's shared appearance: its windows' colors, fonts, styles, and scroll bar art.
func loadAppearance() -> Appearance {
    do {
        guard let url = Bundle.module.url(forResource: "appearance", withExtension: "xml") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let appearance = try Appearance(contentsOf: url)
        for ignored in appearance.ignoredAttributes {
            log("appearance.xml line \(ignored.line): \(ignored.element) ignores '\(ignored.attribute)'")
        }
        return appearance
    } catch {
        fail("Unable to load appearance.xml: \(error.localizedDescription)")
    }
}

func loadUIScript(named name: String, appearance: Appearance? = nil) -> UIScript {
    do {
        guard let url = Bundle.module.url(forResource: name, withExtension: "uix") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let script = try UIScript(contentsOf: url, appearance: appearance)
        logProblems(in: script, file: "\(name).uix")
        return script
    } catch {
        fail("Unable to load \(name).uix: \(error.localizedDescription)")
    }
}

func loadUIS(named name: String) -> UIScript {
    do {
        guard let url = Bundle.module.url(forResource: name, withExtension: "uis") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let script = try UIScript(uisContentsOf: url)
        logProblems(in: script, file: "\(name).uis")
        return script
    } catch {
        fail("Unable to load \(name).uis: \(error.localizedDescription)")
    }
}

func drawPropertyLot(groundBottom height: Int) {
    let width = GetScreenWidth()
    ClearBackground(Color(r: 116, g: 173, b: 212, a: 255))
    DrawRectangle(0, height / 2, width, height / 2, Color(r: 91, g: 148, b: 85, a: 255))
    DrawRectangle(0, height - 90, width, 90, Color(r: 177, g: 157, b: 120, a: 255))
    DrawRectangle(0, height - 83, width, 3, Color(r: 219, g: 203, b: 164, a: 255))
    DrawRectangle(70, height - 238, 210, 150, Color(r: 222, g: 206, b: 174, a: 255))
    DrawRectangle(52, height - 251, 246, 20, Color(r: 112, g: 69, b: 58, a: 255))
    DrawRectangle(148, height - 166, 52, 78, Color(r: 92, g: 68, b: 52, a: 255))
    DrawRectangle(91, height - 206, 38, 40, Color(r: 101, g: 165, b: 198, a: 255))
    DrawRectangle(219, height - 206, 38, 40, Color(r: 101, g: 165, b: 198, a: 255))
    DrawCircle(380, height - 107, 18, Color(r: 69, g: 132, b: 75, a: 255))
    DrawRectangle(375, height - 105, 10, 34, Color(r: 112, g: 78, b: 53, a: 255))
    DrawCircle(465, height - 107, 20, Color(r: 75, g: 140, b: 80, a: 255))
    DrawRectangle(460, height - 105, 10, 34, Color(r: 112, g: 78, b: 53, a: 255))
    DrawCircle(530, height - 108, 8, Color(r: 236, g: 197, b: 160, a: 255))
    DrawRectangle(525, height - 100, 10, 29, Color(r: 70, g: 100, b: 176, a: 255))
    theme.drawText("Maya is visiting", x: 543, y: height - 123, size: 14, color: Color(r: 28, g: 38, b: 48, a: 255))
    theme.drawText("EXAMPLE HOST", x: 20, y: 36, size: 16, color: Color(r: 255, g: 255, b: 255, a: 255))
    let stand = standLotBounds(groundBottom: height)
    DrawRectangleRec(stand, Color(r: 240, g: 214, b: 90, a: 255))
    DrawRectangle(Int(stand.x) - 4, Int(stand.y) - 8, Int(stand.width) + 8, 8, Color(r: 196, g: 74, b: 66, a: 255))
    theme.drawText("Lemonade", x: Int(stand.x) + 4, y: Int(stand.y) + 8, size: 12, color: Color(r: 28, g: 38, b: 48, a: 255))
    theme.drawText("Click the stand to use it", x: Int(stand.x) - 30, y: Int(stand.y) - 26, size: 12, color: Color(r: 28, g: 38, b: 48, a: 255))
}

func standLotBounds(groundBottom height: Int) -> Rectangle {
    Rectangle(x: 720, y: Float(height) - 130, width: 70, height: 56)
}

/// Generates original placeholder art for a resource, because Hudini ships no game assets.
///
/// Controls without a size take it from these images, so their sizes shape the interface.
/// A multi-state image holds its slices left to right: normal, pressed, hovered, disabled.
func makePlaceholderTexture(for resource: UIScript.ImageResource) -> Texture2D {
    let path = resource.path ?? ""
    if path.hasPrefix("scroll/") {
        return makeScrollBarPlaceholder(path: path, stateCount: resource.stateCount)
    }
    if resource.stateCount >= 4 {
        return makeButtonPlaceholder(path: path, stateCount: resource.stateCount)
    }
    let (width, height) = placeholderSize(forPath: path)
    var image = GenImageColor(width, height, placeholderColor(forPath: path))
    defer { UnloadImage(image) }
    if height > 2 {
        ImageDrawRectangle(&image, 0, 0, width, 2, Color(r: 255, g: 255, b: 255, a: 60))
    }
    return LoadTextureFromImage(image)
}

/// Placeholder scroll bar art for appearance.xml, shaped like The Sims Online's gizmo bar. Arrows
/// are four 21x8 slices (normal, pressed, hovered, disabled) with a flat triangle in each. The
/// slider is one 13x96 image: a channel with rounded ends in its top 72 rows, which the bar cuts in
/// thirds so the ends keep their shape, and an 11x18 thumb in its bottom 24.
/// Find a Lot's own slider has a blue thumb.
func makeScrollBarPlaceholder(path: String, stateCount: Int) -> Texture2D {
    let ink = Color(r: 255, g: 255, b: 255, a: 255)
    let clear = Color(r: 0, g: 0, b: 0, a: 0)
    if path.contains("up") || path.contains("down") {
        let (width, height) = (21, 8)
        let states = [
            Color(r: 85, g: 96, b: 188, a: 255),
            Color(r: 67, g: 77, b: 166, a: 255),
            Color(r: 95, g: 107, b: 200, a: 255),
            Color(r: 135, g: 146, b: 210, a: 255),
        ]
        var image = GenImageColor(width * max(stateCount, 1), height, clear)
        defer { UnloadImage(image) }
        for slice in 0..<max(stateCount, 1) {
            let x = slice * width
            let color = states[min(slice, states.count - 1)]
            drawRounded(&image, x: x, y: 0, width: width, height: height, color)
            let triangleInk = slice == 3 ? Color(r: 198, g: 206, b: 243, a: 255) : ink
            // Four rows, 1 to 7 pixels wide, wide and flat like TSO's.
            for row in 0..<4 {
                let half = path.contains("up") ? row : 3 - row
                ImageDrawRectangle(&image, x + 10 - half, 2 + row, (half * 2) + 1, 1, triangleInk)
            }
        }
        return LoadTextureFromImage(image)
    }
    // The slider: track above, thumb below, on a transparent ground.
    let (width, height) = (13, 96)
    var image = GenImageColor(width, height, clear)
    defer { UnloadImage(image) }
    // A channel narrower than the thumb, so the thumb stands out on it.
    drawRounded(&image, x: 3, y: 0, width: 7, height: 72, Color(r: 135, g: 146, b: 210, a: 255))
    let fill = path.contains("private") ? Color(r: 67, g: 77, b: 166, a: 255) : Color(r: 28, g: 122, b: 60, a: 255)
    // The thumb fills rows 75 to 92, 11 wide and centered, as TSO's art does.
    drawRounded(&image, x: 1, y: 75, width: 11, height: 18, fill)
    return LoadTextureFromImage(image)
}

/// Fills a rectangle of placeholder art with its corners cut by two pixels.
func drawRounded(_ image: inout Image, x: Int, y: Int, width: Int, height: Int, _ color: Color) {
    ImageDrawRectangle(&image, x + 2, y, width - 4, height, color)
    ImageDrawRectangle(&image, x + 1, y + 1, width - 2, height - 2, color)
    ImageDrawRectangle(&image, x, y + 2, width, height - 4, color)
}

func makeButtonPlaceholder(path: String, stateCount: Int) -> Texture2D {
    let sliceSize = placeholderSliceSize(forPath: path)
    // The debug bar's buttons sit on its own gray, and the rest on whatever is behind them.
    let ground = path.contains("debug") ? placeholderColor(forPath: "bar") : Color(r: 0, g: 0, b: 0, a: 0)
    var image = GenImageColor(sliceSize * stateCount, sliceSize, ground)
    defer { UnloadImage(image) }
    for (slice, color) in placeholderStateColors(forPath: path).enumerated() {
        let x = slice * sliceSize
        if path.contains("debugSpeedArrow") {
            // A right-pointing triangle, drawn a column at a time.
            for column in 0..<sliceSize {
                let inset = (column * sliceSize) / (2 * sliceSize)
                ImageDrawRectangle(&image, x + column, inset, 1, sliceSize - (inset * 2), color)
            }
        } else if path.contains("debugHelp") {
            ImageDrawCircle(&image, x + (sliceSize / 2), sliceSize / 2, sliceSize / 2, color)
        } else {
            // These buttons carry their own labels.
            drawRounded(&image, x: x, y: 0, width: sliceSize, height: sliceSize, color)
        }
    }
    return LoadTextureFromImage(image)
}

func placeholderStateColors(forPath path: String) -> [Color] {
    if path.contains("debugSpeedArrow") {
        return [
            Color(r: 217, g: 217, b: 217, a: 255),
            Color(r: 62, g: 110, b: 190, a: 255),
            Color(r: 255, g: 255, b: 255, a: 255),
            Color(r: 120, g: 120, b: 120, a: 255)
        ]
    }
    if path.contains("debugHelp") {
        return [
            Color(r: 74, g: 138, b: 66, a: 255),
            Color(r: 50, g: 100, b: 44, a: 255),
            Color(r: 100, g: 170, b: 90, a: 255),
            Color(r: 90, g: 90, b: 90, a: 255)
        ]
    }
    return [
        Color(r: 85, g: 96, b: 188, a: 255),
        Color(r: 67, g: 77, b: 166, a: 255),
        Color(r: 95, g: 107, b: 200, a: 255),
        Color(r: 135, g: 146, b: 210, a: 255)
    ]
}

func placeholderColor(forPath path: String) -> Color {
    if path.contains("standOpen") {
        return Color(r: 240, g: 214, b: 90, a: 255)
    }
    if path.contains("standClosed") {
        return Color(r: 110, g: 110, b: 116, a: 255)
    }
    if path.contains("debugBackground") || path == "bar" {
        return Color(r: 59, g: 59, b: 59, a: 255)
    }
    return Color(r: 45, g: 62, b: 84, a: 255)
}

func placeholderSize(forPath path: String) -> (width: Int, height: Int) {
    if path.contains("debugBackground") {
        return (2, 2)
    }
    if path.contains("stand") {
        return (90, 104)
    }
    return (490, 60)
}

func placeholderSliceSize(forPath path: String) -> Int {
    if path.contains("debugSpeedArrow") {
        return 14
    }
    if path.contains("debugHelp") {
        return 20
    }
    return 23
}

// The host's game state.

let needNames = ["Hunger", "Comfort", "Hygiene", "Bladder", "Energy", "Fun", "Social", "Room"]
let needLevels: [Float] = [0.8, 0.55, 0.9, 0.35, 0.65, 0.5, 0.75, 0.6]
let residents = [
    "Maya", "Jordan", "Sam", "Riley", "Alex", "Casey", "Drew", "Taylor", "Morgan", "Quinn",
    "Avery", "Parker", "Reese", "Rowan", "Skyler", "Emery", "Finley", "Harper", "Jules", "Kai"
]
let peoplePerPage = 15
let personStep: Float = 32
let personRadius: Float = 14
let lastPeoplePage = (residents.count - 1) / peoplePerPage
var peoplePage = 0

/// Draws text centered on `x`, in the theme's title font when it's bold.
func drawCentered(_ text: String, x: Float, y: Float, size: Int, color: Color, isBold: Bool) {
    let width = if isBold, let font = theme.titleFont {
        MeasureTextEx(font, text, Float(size), theme.fontSpacing).x
    } else {
        Float(theme.textWidth(of: text, size: size))
    }
    drawText(text, x: x - (width / 2), y: y, size: size, color: color, isBold: isBold)
}

/// Draws text from `x`, in the theme's title font when it's bold.
func drawText(_ text: String, x: Float, y: Float, size: Int, color: Color, isBold: Bool) {
    if isBold, let font = theme.titleFont {
        DrawTextEx(font, text, Vector2(x: x.rounded(), y: y.rounded()), Float(size), theme.fontSpacing, color)
    } else {
        theme.drawText(text, x: Int(x), y: Int(y), size: size, color: color)
    }
}

/// Draws the face of whoever is being played, as their first initial, in a green ring while they're happy.
func drawFace(in bounds: Rectangle) {
    let center = Vector2(x: bounds.x + (bounds.width / 2), y: bounds.y + (bounds.height / 2))
    let radius = min(bounds.width, bounds.height) / 2
    DrawCircleV(center, radius, Color(r: 28, g: 122, b: 60, a: 255))
    DrawCircleV(center, radius - 3, Color(r: 240, g: 201, b: 160, a: 255))
    drawCentered(String(residents[0].prefix(1)), x: center.x, y: center.y - 14, size: 28, color: theme.text, isBold: true)
}

/// Draws each need over its bar. One that's low says so, and turns red.
func drawNeeds(in bounds: Rectangle) {
    let columnWidth = bounds.width / 2
    let rowHeight = bounds.height / 4
    for (index, name) in needNames.enumerated() {
        let x = bounds.x + (Float(index % 2) * (columnWidth + 6))
        let y = bounds.y + (Float(index / 2) * rowHeight)
        let isLow = needLevels[index] < 0.4
        drawText(isLow ? "\(name) is low" : name, x: x, y: y, size: 13, color: isLow ? theme.error : theme.text, isBold: isLow)
        let bar = Rectangle(x: x, y: y + 18, width: columnWidth - 6, height: 7)
        theme.fillRectangle(bar, Color(r: 135, g: 146, b: 210, a: 255))
        var level = bar
        level.width *= needLevels[index]
        theme.fillRectangle(level, isLow ? theme.error : Color(r: 46, g: 154, b: 80, a: 255))
    }
}

/// Draws this page's people as their initials, and names the one under the pointer, or the first.
func drawPeople(in bounds: Rectangle) {
    let first = peoplePage * peoplePerPage
    let onPage = Array(residents[first..<min(first + peoplePerPage, residents.count)])
    func center(_ offset: Int) -> Vector2 {
        Vector2(x: bounds.x + personRadius + (Float(offset) * personStep), y: bounds.y + personRadius)
    }
    let pointer = GetMousePosition()
    let named = onPage.indices.first { CheckCollisionPointCircle(pointer, center($0), personRadius) } ?? 0
    for (offset, resident) in onPage.enumerated() {
        let place = center(offset)
        let hue = Float((first + offset) * 47 % 360)
        DrawCircleV(place, personRadius, offset == named ? theme.text : theme.titleBarBottom ?? theme.border)
        DrawCircleV(place, personRadius - (offset == named ? 2 : 1), ColorFromHSV(hue, 0.4, 0.88))
        drawCentered(String(resident.prefix(1)), x: place.x, y: place.y - 6, size: 12, color: theme.text, isBold: false)
    }
    // Kept inside the box at its left edge, where a long name would hang out of it.
    let place = center(named)
    drawCentered(onPage[named], x: max(place.x, bounds.x + 14), y: place.y + personRadius + 6, size: 14, color: theme.text, isBold: true)
}

var screenshot: String?
var requestedDemo: DemoChoice?
var sceneArgument: String?
var heldPointer: Vector2?
var fontPath: String?
var monospaceFontPath: String?
var arguments = CommandLine.arguments.dropFirst()
while let argument = arguments.popFirst() {
    switch argument {
    case "--screenshot":
        guard let path = arguments.popFirst() else {
            fail("--screenshot needs a file")
        }
        screenshot = path
    case "--demo":
        guard let name = arguments.popFirst(), let demo = DemoChoice(rawValue: name) else {
            fail("--demo needs sims, city, pearos, opal, lemonade, or station")
        }
        requestedDemo = demo
    case "--scene":
        guard let name = arguments.popFirst() else {
            fail("--scene needs a name")
        }
        sceneArgument = name
    case "--pointer":
        guard let x = arguments.popFirst().flatMap(Float.init), let y = arguments.popFirst().flatMap(Float.init) else {
            fail("--pointer needs an x and a y")
        }
        heldPointer = Vector2(x: x, y: y)
    case "--font":
        guard let path = arguments.popFirst() else {
            fail("--font needs a file")
        }
        fontPath = path
    case "--monospace-font":
        guard let path = arguments.popFirst() else {
            fail("--monospace-font needs a file")
        }
        monospaceFontPath = path
    default:
        fail("usage: hudini-demo [--demo sims|city|pearos|opal|lemonade|station] [--screenshot <file.png>] [--scene <name>] [--pointer <x> <y>] [--font <file>] [--monospace-font <file>]")
    }
}
let menuScenes = ["menu", "menulight"]
let simsScenes = ["live", "stats", "options", "stand", "standwindow", "movelot", "accent"]
let cityScenes = CityMenu.scenes + ["city", "citybudget", "cityconfirm", "cityordinances", "citylevels", "citypetition", "citymilestones", "cityearned", "citymeet", "cityadvisors", "citysettings", "citylarge"]
let pearScenes = ["pearos", "pearosmenu", "pearoshelp", "pearoswindow", "pearosdark"]
let opalScenes = ["opal", "opalmenu", "opalstep"]
if let sceneArgument {
    let sceneDemo: DemoChoice?
    if menuScenes.contains(sceneArgument) {
        sceneDemo = nil
    } else if simsScenes.contains(sceneArgument) {
        sceneDemo = .sims
    } else if cityScenes.contains(sceneArgument) {
        sceneDemo = .city
    } else if pearScenes.contains(sceneArgument) {
        sceneDemo = .pearos
    } else if opalScenes.contains(sceneArgument) {
        sceneDemo = .opal
    } else if LemonadeStand.scenes.contains(sceneArgument) {
        sceneDemo = .lemonade
    } else if DepartureBoard.scenes.contains(sceneArgument) {
        sceneDemo = .station
    } else {
        fail("Unknown scene '\(sceneArgument)'.")
    }
    if let requestedDemo, requestedDemo != sceneDemo {
        fail("The scene '\(sceneArgument)' isn't part of the \(requestedDemo.rawValue) demo.")
    }
    requestedDemo = sceneDemo
} else if screenshot != nil, requestedDemo == nil {
    // A bare screenshot shows the Sims demo's live scene, as it did before the menu.
    requestedDemo = .sims
}
let scene = sceneArgument ?? "live"

// The host's localized text, in the same kind of tables The Sims Online uses, read with SwiftCST.
// Hudini leaves text to the host, which hands each view a closure that looks strings up.
guard let textDirectory = Bundle.module.url(forResource: "uitext", withExtension: nil) else {
    fail("The demo's text is missing.")
}
let demoText = UIText(directory: textDirectory)

/// Returns the text a document's string refers to, or `nil` so the view reports it as missing.
/// The table ID is the number at the end of the string's table, such as `DemoText:6`.
func demoString(_ resource: UIScript.StringResource) -> String? {
    guard let id = resource.table.split(separator: ":").last.flatMap({ Int($0) }) else {
        return nil
    }
    return demoString(resource.index, inTable: id)
}

/// Returns a line of one of the demo's text tables, or `nil` when it isn't there.
func demoString(_ index: Int, inTable id: Int) -> String? {
    do {
        return try demoText.textIfPresent(for: id, key: index)
    } catch {
        log("Unable to read text table \(id): \(error.localizedDescription)")
        return nil
    }
}

// Every Sims window shares this appearance's scroll bar art.
let appearance = loadAppearance()
let chatScript = loadUIScript(named: "chatdialog", appearance: appearance)
let panelScript = loadUIScript(named: "controlpanel", appearance: appearance)
let modesScript = loadUIScript(named: "modes", appearance: appearance)
let moveLotScript = loadUIScript(named: "movelot", appearance: appearance)
let barScript = loadUIS(named: "debugbar")
let standScript = loadUIScript(named: "standwindow", appearance: appearance)

SetTraceLogLevel(.warning)
// Rounded corners are jagged without the last flag.
SetConfigFlags(screenshot == nil ? [.windowResizable, .vsyncHint, .msaa4xHint] : [.windowHidden, .msaa4xHint])
InitWindow(1024, 768, "Hudini Demos")
// The host owns the fonts: they load after InitWindow and unload before CloseWindow.
func loadFont(at path: String) -> Font {
    let font = LoadFontEx(path, 32, nil, 0)
    guard IsFontValid(font) else {
        fail("Couldn't load the font at '\(path)'.")
    }
    SetTextureFilter(font.texture, .bilinear)
    return font
}
let font: Font? = fontPath.map(loadFont(at:))
let monospaceFont: Font? = monospaceFontPath.map(loadFont(at:))
// The fonts the appearances name, by the file and size they give, so each loads once however many
// windows and themes use it. Paths are relative to the demo's resources.
var appearanceFonts: [UIScript.FontResource: Font] = [:]
func loadAppearanceFont(_ resource: UIScript.FontResource) -> Font? {
    if let font = appearanceFonts[resource] {
        return font
    }
    guard let url = Bundle.module.resourceURL?.appendingPathComponent(resource.path),
          FileManager.default.fileExists(atPath: url.path) else {
        log("An appearance names the font '\(resource.path)', which the demo doesn't have")
        return nil
    }
    var font = LoadFontEx(url.path, resource.size, nil, 0)
    guard IsFontValid(font) else {
        log("Couldn't load the font at '\(url.path)'")
        return nil
    }
    // Text is drawn smaller than the font is loaded, and without mipmaps thin strokes such as an
    // "l" drop out when scaled down.
    GenTextureMipmaps(&font.texture)
    SetTextureFilter(font.texture, .trilinear)
    appearanceFonts[resource] = font
    return font
}

// The accents the options panel's Accent Color button steps through. White words read on each, and each
// stands out from the pale windows.
let accents = [
    Color(r: 28, g: 122, b: 60, a: 255),
    Color(r: 10, g: 82, b: 122, a: 255),
    Color(r: 122, g: 58, b: 10, a: 255),
    Color(r: 138, g: 30, b: 92, a: 255),
]
var accentIndex = 0

/// The city's look. The Sims demo makes its own once it starts.
var theme = InterfaceTheme(monospaceFont: monospaceFont)
    .withAppearance(cityAppearance, mode: nil, loadFont: loadAppearanceFont)
SetExitKey(.null)
SetTargetFPS(60)

/// Unloads the fonts and closes the window, for a run that ends before the Sims demo starts.
func finishWithoutSimsDemo() -> Never {
    for font in [font, monospaceFont].compactMap({ $0 }) + appearanceFonts.values {
        UnloadFont(font)
    }
    CloseWindow()
    exit(screenshotFailed ? 1 : 0)
}

isMenuLight = sceneArgument == "menulight"
// The menu picks a demo, unless --demo or --scene already did. The city demo and the desktops run
// here and can come back to the menu. The Sims demo is the rest of this file, so it runs last.
var demo = requestedDemo ?? showMenu(screenshot: menuScenes.contains(sceneArgument ?? "") ? screenshot : nil)
var demoScene = sceneArgument
while let current = demo, current != .sims {
    let backToMenu = switch current {
    case .city:
        runCity(theme: theme, scene: demoScene, screenshot: screenshot)
    // The desktops take their looks from their appearance documents, over a theme that gives only
    // the fonts they don't name, so the other demos' colors don't reach them.
    case .pearos:
        PearOS(baseTheme: InterfaceTheme(font: font, monospaceFont: monospaceFont))
            .run(scene: demoScene, screenshot: screenshot) == .menu
    case .lemonade:
        LemonadeStand().run(scene: demoScene, screenshot: screenshot)
    case .station:
        DepartureBoard().run(scene: demoScene, screenshot: screenshot)
    case .opal, .sims:
        // Opal is as old as raylib's pixel font looks.
        Opal(theme: makeOpalTheme(baseTheme: InterfaceTheme(font: font ?? GetFontDefault(), monospaceFont: monospaceFont)))
            .run(scene: demoScene, screenshot: screenshot) == .menu
    }
    demoScene = nil
    forgetPresses()
    demo = backToMenu ? showMenu(screenshot: nil) : nil
}
guard demo == .sims else {
    finishWithoutSimsDemo()
}
SetWindowTitle("Hudini Demo - The Sims Style")

/// The Sims demo's theme: its appearance's look and Comic Neue, in this accent, which the
/// appearance leaves out. A chosen row in a list is filled with it.
func makeSimsTheme(accent: Color) -> InterfaceTheme {
    InterfaceTheme(accent: accent, selectedItem: accent, selectedItemText: .white, monospaceFont: monospaceFont)
        .withAppearance(appearance, mode: nil, loadFont: loadAppearanceFont)
}
theme = makeSimsTheme(accent: accents[accentIndex])

var placeholderTextures: [Texture2D] = []
func makeView(_ script: UIScript) -> UIView {
    let view = UIView(
        script: script,
        theme: theme,
        resolveString: demoString,
        loadImage: { resource in
            let texture = makePlaceholderTexture(for: resource)
            placeholderTextures.append(texture)
            return texture
        },
        loadFont: loadAppearanceFont
    )
    for name in view.missingStrings {
        log("No text for string '\(name)'")
    }
    for name in view.missingFonts {
        log("No font for '\(name)'")
    }
    return view
}

let chat = makeView(chatScript)
let panel = makeView(panelScript)
let modes = makeView(modesScript)
let moveLot = makeView(moveLotScript)
let bar = makeView(barScript)
let standView = makeView(standScript)
let notice = NoticePanel(theme: theme)

guard let history = chat.list(named: "chatHistory"),
      chat.textField(named: "chatEntry") != nil else {
    fail("chatdialog.uix is missing a required property-chat control")
}
let requiredPanelParts = ["person", "household", "object", "stand", "stats", "options"]
guard requiredPanelParts.allSatisfy({ panelScript.instance(named: $0) != nil }),
      Mode.allCases.allSatisfy({ modesScript.control(named: $0.rawValue) != nil }) else {
    fail("controlpanel.uix is missing a part, or modes.uix a button")
}
let barSpeedButtons = ["SpeedSlow", "SpeedMedium", "SpeedFast"]
let requiredBarControls = barSpeedButtons + ["LotName", "GameClock", "FloorName", "ObjectCount", "ErrorCount", "HelpButton"]
guard requiredBarControls.allSatisfy({ barScript.control(named: $0) != nil }),
      barScript.visual(named: "BarBackground") != nil else {
    fail("debugbar.uis is missing a required control")
}
bar.setHidden(false, named: "BarBackground")

let requiredStandControls = ["PriceSlider", "PriceValue", "StockBar", "Earnings", "ServeButton", "RestockButton", "SignEntry"]
guard requiredStandControls.allSatisfy({ standScript.control(named: "stand/\($0)") != nil }),
      standScript.visual(named: "stand/StandOpenArt") != nil,
      standScript.visual(named: "stand/StandClosedArt") != nil else {
    fail("lemonadestand.uis is missing a required control")
}

/// Gives a part of the control panel a value, and stops the demo if the part doesn't take it.
func setPanel(_ property: String, of part: String, to value: PropertyValue) {
    guard panel.setProperty(property, of: part, to: value) else {
        fail("controlpanel.uix has no '\(property)' in '\(part)' that takes \(value)")
    }
}

setPanel("person", of: "person", to: .text(residents[0]))
setPanel("mood", of: "person", to: "Happy")
setPanel("count", of: "household", to: .text("Here now, \(residents.count)"))

// The control panel shows one mode at a time, chosen from the strip over the lot. A mode's raw value is its
// button's name in modes.uix.
enum Mode: String, CaseIterable {
    case live, stats, options
}

var mode = Mode.live
modes.setSelected(true, named: mode.rawValue)

func showMode(_ newMode: Mode) {
    guard newMode != mode else {
        return
    }
    panel.clearFocus()
    modes.setSelected(false, named: mode.rawValue)
    modes.setSelected(true, named: newMode.rawValue)
    mode = newMode
    showPanelParts()
}

// The stand is placed by two documents, the control panel's and its window's, and shown in one at a time.
enum StandPlacement {
    case closed, inPanel, inWindow
}

var standPlacement = StandPlacement.closed

/// Shows the parts of the control panel that the mode and the stand call for.
func showPanelParts() {
    let isStandHere = standPlacement == .inPanel
    let parts = [
        "person": mode == .live,
        "household": mode == .live && !isStandHere,
        "object": mode == .live && isStandHere,
        "stand": mode == .live && isStandHere,
        "stats": mode == .stats,
        "options": mode == .options,
    ]
    for (part, isShown) in parts {
        panel.setHidden(!isShown, named: part)
    }
}

func placeStand(_ placement: StandPlacement) {
    // A sign that's half typed goes along. The rest of what the stand shows is the game's.
    let draft = (standPlacement == .inWindow ? standView : panel).text(named: "stand/SignEntry") ?? ""
    for view in [panel, standView] {
        view.setText(draft, named: "stand/SignEntry")
        view.clearFocus()
    }
    standPlacement = placement
    showPanelParts()
}

showPanelParts()

let standCapacity: Float = 10
var standCups = standCapacity
var standPrice: Float = 3
var standEarnings: Float = 0

func showStand() {
    for view in [panel, standView] {
        view.setValue(standPrice, named: "stand/PriceSlider")
        view.setText(String(format: "$%.2f", standPrice), named: "stand/PriceValue")
        view.setText(String(format: "$%.2f", standEarnings), named: "stand/Earnings")
        view.setValue(standCups, named: "stand/StockBar")
        view.setDisabled(standCups == 0, named: "stand/ServeButton")
        view.setHidden(standCups == 0, named: "stand/StandOpenArt")
        view.setHidden(standCups > 0, named: "stand/StandClosedArt")
    }
    setPanel("message", of: "object", to: .text(standCups > 0 ? "Thirsty customers are waiting." : "The jug is empty."))
}
showStand()

/// Runs the stand, wherever it's shown.
func handleStand(_ event: UIView.Event) {
    switch event {
    case .pressed(control: "stand/ServeButton") where standCups > 0:
        standCups -= 1
        standEarnings += standPrice
        showStand()
    case .pressed(control: "stand/RestockButton"):
        standCups = standCapacity
        showStand()
    case let .changed(control: "stand/PriceSlider", value: price):
        standPrice = price
        showStand()
    case let .submitted(control: "stand/SignEntry", text: sign):
        setPanel("message", of: "object", to: .text("The sign now reads: \(sign)"))
    default:
        break
    }
}

// The rooms are named in the demo's text, as the rest of the panel's words are.
let scores: [(room: Int, score: Float)] = [(2, 72), (3, 45), (4, 88), (5, 30)]
setPanel("scores", of: "stats", to: .rows(scores.map { room, score in
    let isLow = score < 40
    return SceneRow(name: "\(room)", values: [
        "room": .text(demoString(room, inTable: 2) ?? ""),
        "score": .number(score),
        "barStyle": .text(isLow ? "lowScore" : "score"),
        "figure": .text("\(Int(score))"),
        "figureStyle": .text(isLow ? "warning" : "value"),
    ])
}))

func showVolume(_ value: Float, of slider: String) {
    setPanel("\(slider)Figure", of: "options", to: .text("\(Int(value + 0.5))%"))
}

for (name, volume) in [("music", 60), ("sound", 80)] as [(String, Float)] {
    setPanel(name, of: "options", to: .number(volume))
    showVolume(volume, of: name)
}

func showPeoplePage(_ page: Int) {
    peoplePage = min(max(page, 0), lastPeoplePage)
    setPanel("hasPrevious", of: "household", to: .flag(peoplePage > 0))
    setPanel("hasNext", of: "household", to: .flag(peoplePage < lastPeoplePage))
}
showPeoplePage(0)

var chatMessages = [
    "Maya: Welcome to the neighborhood!",
    "Jordan: Your garden looks great.",
    "System: Maya is visiting the property.",
    "Maya: I was hoping to meet the new neighbor.",
    "You: Thanks for stopping by!",
    "Jordan: We are having a garden party this weekend.",
    "Maya: Would you like to come?",
    "System: Jordan is online.",
    "You: That sounds like fun!",
    "Maya: I'll tell everyone you are coming."
]
let residentReplies = [
    "That sounds like a lovely idea.",
    "I'll come by again soon!",
    "It's nice having friendly neighbors."
]
history.items = chatMessages
var residentReplyIndex = 0

// The debug bar's state. One real second is one game minute at the slowest speed.
let speedRates: [Double] = [1, 2, 4]
var speedIndex = 0
var gameMinutes: Double = 8 * 60
var simulatedErrors: [String] = []
var nextSimulatedError: Double = 60

// How far the bar has slid into view, from 0 to 1, and when a new error stops holding it open.
let barHeight = barScript.window.size.height
let barHotStripHeight: Float = 6
let barSlideSpeed: Float = 6
let errorRevealSeconds: Double = 3
var barReveal: Float = 1
var barHeldOpenUntil: Double = 0

func showSpeed(_ index: Int) {
    speedIndex = index
    for (button, name) in barSpeedButtons.enumerated() {
        bar.setSelected(button <= index, named: name)
    }
}

func showErrorCount() {
    let count = simulatedErrors.count
    bar.setHidden(count == 0, named: "ErrorCount")
    bar.setText("\(count) \(count == 1 ? "Error" : "Errors")", named: "ErrorCount")
}

func reportSimulatedError(_ message: String) {
    simulatedErrors.append(message)
    showErrorCount()
    barHeldOpenUntil = GetTime() + errorRevealSeconds
}

showSpeed(0)
bar.setText("1st Floor", named: "FloorName")
bar.setText("\(residents.count) Objects", named: "ObjectCount")
reportSimulatedError("A simulated error, so the demo can show the bar opening by itself.")

let window = WindowFrame(title: "Maple Street", theme: theme)
// A choice the player has to make or cancel on purpose, so the window has no close button. The
// document's title field finds lots, so the frame wraps the view and drives it.
let moveLotWindow = WindowFrame(view: moveLot)
moveLotWindow.showsCloseButton = false
guard let lotChoices = moveLot.list(named: "lotChoices"),
      let lotKey = moveLot.textField(named: "lotKey") else {
    fail("movelot.uix is missing a required control")
}
let allLots = [
    "Maple Street",
    "Oak Avenue",
    "Birch Lane",
    "Harbor Road",
    "Sunset Drive",
    "Willow Court",
    "Cedar Hill",
    "Lakeshore Way",
]
lotChoices.items = allLots
var isMoveLotOpen = false

/// Shows the lots whose names hold `search`, ignoring case, or every lot for an empty search.
func findLots(_ search: String) {
    lotChoices.items = search.isEmpty ? allLots : allLots.filter { $0.localizedCaseInsensitiveContains(search) }
    lotChoices.selectedIndex = nil
    moveLot.setDisabled(true, named: "moveConfirm")
}

func openMoveLot() {
    chat.clearFocus()
    standView.clearFocus()
    panel.clearFocus()
    moveLotWindow.cancelEdit()
    moveLot.setText("", named: "lotSearch")
    findLots("")
    lotKey.text = ""
    lotKey.setFocused(true)
    isMoveLotOpen = true
}

func closeMoveLot() {
    moveLot.clearFocus()
    isMoveLotOpen = false
}

// The demo takes any key. A real host would check it.
func confirmMoveLot() {
    guard let selected = lotChoices.selectedIndex else {
        return
    }
    window.title = lotChoices.items[selected]
    closeMoveLot()
}

let standWindow = WindowFrame(view: standView, title: "Lemonade Stand")

/// Gives every window, panel, and view the next accent. Nothing is rebuilt, so text, focus, and
/// where the player moved each window all stay.
func showNextAccent() {
    accentIndex = (accentIndex + 1) % accents.count
    theme = makeSimsTheme(accent: accents[accentIndex])
    for view in [chat, panel, modes, moveLot, bar, standView] {
        view.theme = theme
    }
    for frame in [window, moveLotWindow, standWindow] {
        frame.theme = theme
    }
    notice.theme = theme
}

switch scene {
case "stats":
    showMode(.stats)
case "options":
    showMode(.options)
case "stand":
    placeStand(.inPanel)
case "standwindow":
    placeStand(.inWindow)
case "accent":
    showMode(.options)
    showNextAccent()
case "movelot":
    showMode(.options)
    openMoveLot()
    lotChoices.selectedIndex = 2
    moveLot.setDisabled(false, named: "moveConfirm")
    lotKey.text = "maple"
default:
    break
}

/// Whether a view gets this frame's input: when nothing is between it and the pointer, or when it has the
/// keyboard, which a click somewhere else takes away.
func takesInput(_ view: UIView, isUnderPointer: Bool) -> Bool {
    if !isUnderPointer, IsMouseButtonPressed(MouseButton.left) {
        view.clearFocus()
    }
    return isUnderPointer || view.focusedControl != nil
}

var frameCount = 0
var running = true
var screenshotSaved = true

while running && !WindowShouldClose() {
    if let heldPointer {
        SetMousePosition(Int(heldPointer.x), Int(heldPointer.y))
    }
    let frameTime = GetFrameTime()
    let screenSize = Vector2(x: Float(GetScreenWidth()), y: Float(GetScreenHeight()))
    let pointer = GetMousePosition()

    guard let panelOrigin = panel.panelOrigin(onScreen: screenSize) else {
        fail("controlpanel.uix must describe a panel.")
    }
    let panelTop = panelOrigin.y
    let panelHeight = screenSize.y - panelTop
    let chatSize = Vector2(x: chatScript.window.size.width, y: chatScript.window.size.height)
    let bounds = window.place(
        size: chatSize,
        at: Vector2(x: (screenSize.x - chatSize.x) / 2, y: (panelTop - chatSize.y) / 2)
    )
    let chatOrigin = Vector2(x: bounds.x, y: bounds.y)
    let modesBounds = Rectangle(
        x: 12, y: panelTop - 12 - modes.windowSize.y, width: modes.windowSize.x, height: modes.windowSize.y
    )
    let modesOrigin = Vector2(x: modesBounds.x, y: modesBounds.y)
    let isOverModes = CheckCollisionPointRec(pointer, modesBounds)

    let standWindowBounds = standWindow.place(
        at: Vector2(x: screenSize.x - standScript.window.size.width - 24, y: 60)
    )
    let isOverStandWindow = standPlacement == .inWindow && CheckCollisionPointRec(pointer, standWindowBounds)
    let moveLotBounds = moveLotWindow.place(
        at: Vector2(x: screenSize.x - moveLotScript.window.size.width - 24, y: 60)
    )

    // The bar slides in from above while the pointer is at the top of the screen or over it.
    let isPointerNearBar = pointer.y < (barReveal > 0 ? barHeight : barHotStripHeight)
    let shouldReveal = isPointerNearBar || GetTime() < barHeldOpenUntil
    barReveal = min(max(barReveal + ((shouldReveal ? 1 : -1) * barSlideSpeed * frameTime), 0), 1)
    let barOrigin = Vector2(x: 0, y: -barHeight * (1 - barReveal))
    bar.setWindowSize(Vector2(x: screenSize.x, y: barHeight))
    let isOverBar = barReveal > 0 && bar.containsPoint(pointer, origin: barOrigin)

    if notice.isOpen {
        _ = notice.update()
    } else if isMoveLotOpen {
        for event in moveLotWindow.updateWindow(in: moveLotBounds) {
            switch event {
            case .view(.selected(control: "lotChoices", index: _, item: _)):
                moveLot.setDisabled(false, named: "moveConfirm")
            case .view(.pressed(control: "moveCancel")):
                closeMoveLot()
            // The Move button, Enter in the key, or a double-click on a lot.
            case .view(.submittedForm(form: "moveForm", texts: _)):
                confirmMoveLot()
            case let .view(.submitted(control: "lotSearch", text: search)):
                findLots(search)
            case .view(.pressed(control: "showAll")):
                moveLotWindow.cancelEdit()
                moveLot.setText("", named: "lotSearch")
                findLots("")
            default:
                break
            }
        }
    } else {
        // The bar draws over everything but the notice, and the stand's window over the chat
        // window, which draws over the panel. Each gets the pointer before what is beneath it.
        if standPlacement == .inWindow, takesInput(standView, isUnderPointer: !isOverBar || standWindow.isDragging) {
            for event in standWindow.updateWindow(in: standWindowBounds) {
                switch event {
                case .closeRequested:
                    placeStand(.closed)
                case .view(.pressed(control: "dock")):
                    placeStand(.inPanel)
                    showMode(.live)
                case let .view(event):
                    handleStand(event)
                default:
                    break
                }
            }
        }
        if (!isOverBar && !isOverStandWindow) || window.isDragging {
            _ = window.followPointer(in: bounds)
            if window.update(in: bounds) == .close {
                running = false
            }
        }
        if takesInput(chat, isUnderPointer: !isOverStandWindow) {
            for case let .submittedForm(form: "chatForm", texts: texts) in chat.update(at: chatOrigin) {
                guard let message = texts["chatEntry"], message.contains(where: { !$0.isWhitespace }) else {
                    continue
                }
                chatMessages.append("You: \(message)")
                chatMessages.append("Maya: \(residentReplies[residentReplyIndex])")
                history.items = chatMessages
                residentReplyIndex = (residentReplyIndex + 1) % residentReplies.count
            }
        }

        if !isOverBar, !isOverStandWindow, !CheckCollisionPointRec(pointer, bounds) {
            for case let .pressed(control: name) in modes.update(at: modesOrigin) {
                if let selected = Mode(rawValue: name) {
                    showMode(selected)
                }
            }
        }

        let isOverPanel = !CheckCollisionPointRec(pointer, bounds) && !isOverBar && !isOverStandWindow && !isOverModes
        if takesInput(panel, isUnderPointer: isOverPanel) {
            for event in panel.update(at: panelOrigin) {
                switch event {
                case .pressed(control: "options/moveLot"):
                    openMoveLot()
                case .pressed(control: "options/accent"):
                    showNextAccent()
                case let .changed(control: "options/music", value: value):
                    showVolume(value, of: "music")
                case let .changed(control: "options/sound", value: value):
                    showVolume(value, of: "sound")
                case .pressed(control: "household/previousPage"):
                    showPeoplePage(peoplePage - 1)
                case .pressed(control: "household/nextPage"):
                    showPeoplePage(peoplePage + 1)
                case .pressed(control: "object/eodClose"):
                    placeStand(.closed)
                case .pressed(control: "object/eodExpand"):
                    placeStand(.inWindow)
                case .pressed(control: "object/eodHelp"):
                    notice.show(title: "Lemonade Stand", message: "Set a price, then serve customers until the jug runs out.")
                default:
                    handleStand(event)
                }
            }
        }

        if barReveal == 1 {
            for event in bar.update(at: barOrigin) {
                switch event {
                case .pressed(control: "ErrorCount"):
                    notice.show(title: "Errors", message: simulatedErrors.joined(separator: " "))
                    simulatedErrors.removeAll()
                    showErrorCount()
                case .pressed(control: "HelpButton"):
                    notice.show(title: "Help", message: "Move the pointer to the top of the screen to show this bar. The arrows set the speed of the clock.")
                case let .pressed(control: name):
                    if let speed = barSpeedButtons.firstIndex(of: name) {
                        showSpeed(speed)
                    }
                default:
                    break
                }
            }
        }
    }

    let isOverInterface = isOverBar
        || isOverStandWindow
        || isOverModes
        || CheckCollisionPointRec(pointer, bounds)
        || pointer.y >= panelTop

    if !notice.isOpen, !isMoveLotOpen, !isOverInterface, IsMouseButtonPressed(MouseButton.left),
       CheckCollisionPointRec(pointer, standLotBounds(groundBottom: Int(panelTop))), standPlacement == .closed {
        placeStand(.inPanel)
        showMode(.live)
    }

    gameMinutes += Double(frameTime) * speedRates[speedIndex]
    let totalMinutes = Int(gameMinutes)
    let clock = String(format: "%02d:%02d", (totalMinutes / 60) % 24, totalMinutes % 60)
    setPanel("status", of: "household", to: .text("\(residents[0]) is visiting, \(clock)"))
    setPanel("time", of: "object", to: .text(clock))
    bar.setText(clock, named: "GameClock")

    if GetTime() > nextSimulatedError {
        nextSimulatedError += 60
        reportSimulatedError("Another simulated error.")
    }

    BeginDrawing()
    drawPropertyLot(groundBottom: Int(panelTop))
    theme.drawText(
        isOverInterface ? "Pointer: interface" : "Pointer: lot",
        x: 20,
        y: 58,
        size: 14,
        color: Color(r: 255, g: 255, b: 255, a: 255)
    )
    // As tall as the screen has left, and fading as the windows do, under a line that ends the lot.
    DrawRectangleGradientV(0, Int(panelTop), Int(screenSize.x), Int(panelHeight), theme.panel, theme.panelBottom ?? theme.panel)
    DrawRectangle(0, Int(panelTop), Int(screenSize.x), 2, theme.titleBarBottom ?? theme.titleBar)
    panel.draw(at: panelOrigin) { name, regionBounds in
        switch name {
        case "person/face":
            drawFace(in: regionBounds)
        case "household/motives":
            drawNeeds(in: regionBounds)
        case "household/peopleList":
            drawPeople(in: regionBounds)
        default:
            break
        }
    }
    theme.fillRectangle(modesBounds, theme.panel)
    theme.outlineRectangle(modesBounds, theme.border)
    modes.draw(at: modesOrigin)
    // The demo keeps these windows itself, so it says which is in front. The stand's is always over the chat.
    window.isInFront = !isMoveLotOpen && standPlacement != .inWindow
    standWindow.isInFront = !isMoveLotOpen
    window.draw(in: bounds)
    chat.draw(at: chatOrigin)
    if standPlacement == .inWindow {
        standWindow.draw(in: standWindowBounds)
    }
    if barReveal > 0 {
        bar.draw(at: barOrigin)
    }
    if isMoveLotOpen {
        moveLotWindow.draw(in: moveLotBounds)
        moveLotWindow.drawTooltip(in: moveLotBounds)
    }
    panel.drawTooltip(at: panelOrigin)
    chat.drawTooltip(at: chatOrigin)
    if standPlacement == .inWindow {
        standWindow.drawTooltip(in: standWindowBounds)
    }
    bar.drawTooltip(at: barOrigin)
    notice.draw()
    EndDrawing()

    frameCount += 1
    if let screenshot, frameCount == (heldPointer == nil ? 3 : 45) {
        let image = LoadImageFromScreen()
        screenshotSaved = ExportImage(image, screenshot)
        UnloadImage(image)
        running = false
    }
}

for texture in placeholderTextures {
    UnloadTexture(texture)
}
for font in [font, monospaceFont].compactMap({ $0 }) + appearanceFonts.values {
    UnloadFont(font)
}
CloseWindow()
if !screenshotSaved {
    exit(1)
}
