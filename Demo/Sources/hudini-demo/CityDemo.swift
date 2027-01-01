// The CityLimits-style demo: a city map under HUD panels, with windows run by a WindowManager.
//
// It shows how a game like CityLimits could be built on Hudini:
//
// - HUD panels that never stack, outside the WindowManager: the tool palette (city/tools.uix), the
//   overview with its minimap (city/overview.uix), and the status bar with its news ticker
//   (city/status.uix), a <Panel> along the screen's bottom. The host draws them under the windows and
//   keeps clicks on them off the map. The manager's work area ends above the status bar, so windows
//   can't be dragged under it. The tool palette is a <Grid> of buttons. The demo draws the
//   zones' buttons itself, as circles in their map colors, through UIView.drawButton. Pressing a
//   button chooses that tool, and the demo selects it, which fills it with the accent.
// - Windows run by a WindowManager, each a small class with its own handler, so its logic lives with
//   it rather than in one big switch in the game loop:
//   - BudgetWindow (city/budget.uix) is modal, and the city pauses while any modal window is open.
//   - ConfirmWindow (city/confirm.uix) is modal, dims what's behind it, and stacks over the budget.
//     One window answers every yes-or-no question: whoever asks passes what to do with the answer,
//     which is how play and an editor could share a window without mode checks.
//   - PetitionWindow (city/petition.uix) shows portraits the demo makes, through UIView.setImage,
//     with words of any length, which its stacks lay out and its window is sized to. An advisor's opinion (city/opinion.uix) opens as a sheet over it:
//     the petition waits for it, while the city and the other windows go on.
//   - DemandWindow, HelpWindow, and CityPanelWindow stay open beside the map and minimize to a row
//     of icons the host draws above the status bar. The help window resizes by its grip. The city
//     panel's title is the city's name, edited in place, and its toolbar items switch its tabs
//     with no code of the demo's. Its ordinances' levels are pop-up lists, which it fills each frame,
//     so a level opens up once the city is big enough for it. The demand window draws its chart into a region, through its
//     frame's drawRegion.
//   - SettingsWindow (city/settings.uix) stays open too. Its page is longer than the window, so it's in a
//     <Scroll>, which scrolls with no code of the demo's. The demo reads the choices each frame, so
//     they show at once. Its text size draws the HUD and the windows larger, through an InterfaceScale,
//     and leaves the map alone. The sizes the screen has no room for can't be picked.
//   - MilestonesDrawer (city/milestones.uix) and MeetDrawer (city/meet.uix) are drawers, which slide in from the
//     sides while the city goes on. The first is over a skyline the demo draws, and opens by itself when the city
//     earns a landmark. The second has tabs, and opens petitions in a window over it. The tools, the overview,
//     and the minimized windows move out of a drawer's way.
//
// It opens on a main menu, with credits, which are shells: documents that take the whole screen. See
// CityMenu.swift.
//
// Its look is CityLimits', from city/appearance.xml: pale blue windows in Figtree, bold for what
// matters, and the accent only for what can be clicked.
//
// Scenes for screenshots: city (windows open, help minimized), citybudget (the budget open),
// cityconfirm (a confirm stacked over the budget), cityordinances (the city panel on its
// Ordinances tab, with two passed), citylevels (the same, with an ordinance's list of levels open),
// citypetition (a petition over the Meet drawer, with an advisor asked), citymilestones (the milestones),
// cityearned (the same, opened by a new one), citymeet and cityadvisors (Meet's first and last tabs), citysettings (the settings, partway down), and
// citylarge (the settings, with the text at 150%).

import Foundation
import Hudini
import Raylib

/// The city's look, from CityLimits.
let cityAppearance: Appearance = {
    do {
        guard let url = Bundle.module.url(forResource: "appearance", withExtension: "xml", subdirectory: "city") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let appearance = try Appearance(contentsOf: url)
        for ignored in appearance.ignoredAttributes {
            log("city/appearance.xml line \(ignored.line): \(ignored.element) ignores '\(ignored.attribute)'")
        }
        return appearance
    } catch {
        fail("Unable to load city/appearance.xml: \(error.localizedDescription)")
    }
}()

/// Loads one of the city demo's documents from `Resources/city`.
func loadCityScript(named name: String) -> UIScript {
    do {
        guard let url = Bundle.module.url(forResource: name, withExtension: "uix", subdirectory: "city") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let script = try UIScript(contentsOf: url, appearance: cityAppearance)
        logProblems(in: script, file: "city/\(name).uix")
        return script
    } catch {
        fail("Unable to load city/\(name).uix: \(error.localizedDescription)")
    }
}

/// Makes a view of a document in the city's look, with the fonts its styles name.
func makeCityView(_ script: UIScript, theme: InterfaceTheme) -> UIView {
    UIView(script: script, theme: theme, loadFont: loadAppearanceFont)
}

/// The city's theme with fonts made for a text size, which keep the text sharp. The demo keeps each size's
/// until it ends, so going back to one loads nothing.
func cityTheme(_ theme: InterfaceTheme, at scale: InterfaceScale) -> InterfaceTheme {
    theme.withAppearance(cityAppearance, mode: nil) { loadAppearanceFont($0.scaled(by: scale)) }
}

/// Gives a view or window a theme made for a new scale, and loads its document's fonts for it.
func show(_ theme: InterfaceTheme, in view: UIView, at scale: InterfaceScale) {
    view.theme = theme
    view.reloadFonts { loadAppearanceFont($0.scaled(by: scale)) }
}

func show(_ theme: InterfaceTheme, in frame: WindowFrame, at scale: InterfaceScale) {
    frame.theme = theme
    if let view = frame.view {
        show(theme, in: view, at: scale)
    }
}

/// Writes money coming in or going out, such as +$35 or -$1,200.
func signed(_ amount: Int) -> String {
    "\(amount < 0 ? "-" : "+")$\(grouped(abs(amount)))"
}

/// Writes a whole number with thousands separators, such as 20,000.
func grouped(_ number: Int) -> String {
    let digits = String(abs(number))
    var result = ""
    for (index, digit) in digits.enumerated() {
        if index > 0, (digits.count - index) % 3 == 0 {
            result.append(",")
        }
        result.append(digit)
    }
    return number < 0 ? "-" + result : result
}

// MARK: - The city

/// What one square of the map holds.
enum Tile: Equatable {
    case water, land, trees, residential, commercial, industrial, road, park
    case landmark(Landmark)

    var color: Color {
        switch self {
        case .water: Color(r: 60, g: 90, b: 170, a: 255)
        case .land: Color(r: 150, g: 128, b: 96, a: 255)
        case .trees: Color(r: 70, g: 128, b: 70, a: 255)
        case .residential: Color(r: 90, g: 170, b: 95, a: 255)
        case .commercial: Color(r: 80, g: 130, b: 210, a: 255)
        case .industrial: Color(r: 205, g: 175, b: 80, a: 255)
        case .road: Color(r: 70, g: 70, b: 74, a: 255)
        case .park: Color(r: 120, g: 196, b: 110, a: 255)
        case .landmark: Color(r: 236, g: 232, b: 220, a: 255)
        }
    }

    var letter: String? {
        switch self {
        case .residential: "R"
        case .commercial: "C"
        case .industrial: "I"
        case let .landmark(landmark): String(landmark.title.prefix(1))
        default: nil
        }
    }

    var isZone: Bool {
        self == .residential || self == .commercial || self == .industrial
    }
}

/// A building the city earns the right to put up. Its raw value starts its controls' names in
/// city/milestones.uix.
enum Landmark: String, CaseIterable {
    case clockTower, garden, stadium, seaport

    var title: String {
        switch self {
        case .clockTower: "Clock Tower"
        case .garden: "Botanic Garden"
        case .stadium: "Stadium"
        case .seaport: "Seaport"
        }
    }

    var cost: Int {
        switch self {
        case .clockTower: 500
        case .garden: 800
        case .stadium: 3_000
        case .seaport: 5_000
        }
    }

    /// How many people the city needs, or parks for the garden.
    var goal: Int {
        switch self {
        case .clockTower: 300
        case .garden: 10
        case .stadium: 1_000
        case .seaport: 2_500
        }
    }

    var measure: String {
        self == .garden ? "park tiles" : "people"
    }
}

/// A tool in the palette. Its raw value is its button's name in city/tools.uix.
enum Tool: String, CaseIterable {
    case residential, commercial, industrial, road, park, bulldoze

    var tile: Tile {
        switch self {
        case .residential: .residential
        case .commercial: .commercial
        case .industrial: .industrial
        case .road: .road
        case .park: .park
        case .bulldoze: .land
        }
    }

    var cost: Int {
        switch self {
        case .residential, .commercial, .industrial: 100
        case .road: 10
        case .park: 50
        case .bulldoze: 1
        }
    }

    var label: String {
        switch self {
        case .residential: "Homes"
        case .commercial: "Shops"
        case .industrial: "Industry"
        case .road: "Road"
        case .park: "Park"
        case .bulldoze: "Bulldoze"
        }
    }
}

/// A small city: its map, money, people, and calendar. The model is only meant to make the
/// interface move, not to be a fair city simulation.
final class City {
    static let width = 64
    static let height = 45
    static let monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    static let defaultTaxRate: Float = 7

    private(set) var tiles: [Tile]
    var name = "Bridgeport"
    let founded = "January 1957"
    private(set) var month = 0
    private(set) var year = 1957
    private(set) var funds = 20_000
    private(set) var population = 400
    var taxRate: Float = City.defaultTaxRate
    var roadFunding: Float = 100
    var parkFunding: Float = 100
    private(set) var demand: (residential: Float, commercial: Float, industrial: Float) = (0.6, 0.4, 0.5)
    /// The landmarks the city may build. One stays earned if the city shrinks.
    private(set) var earned: Set<Landmark> = []

    init() {
        tiles = (0..<(City.width * City.height)).map { index in
            let (x, y) = (Float(index % City.width), Float(index / City.width))
            // A fixed blend of waves, so every run gets the same river and woods.
            let height = sin(x * 0.17) + cos(y * 0.23) + (sin((x + y) * 0.07) * 1.4)
            return height < -1.2 ? .water : height > 1.5 ? .trees : .land
        }
        // A starter town around two crossing roads.
        for x in 12...40 where tile(x, 24) != .water {
            set(.road, x, 24)
        }
        for y in 16...32 where tile(26, y) != .water {
            set(.road, 26, y)
        }
        for x in 20...25 {
            set(.residential, x, 23)
            set(.residential, x, 25)
        }
        for x in 27...31 {
            set(.commercial, x, 23)
        }
        for x in 33...38 {
            set(.industrial, x, 25)
        }
        set(.park, 27, 25)
        set(.park, 28, 25)
        updateDemand()
        noteEarned()
    }

    func tile(_ x: Int, _ y: Int) -> Tile {
        tiles[(y * City.width) + x]
    }

    private func set(_ tile: Tile, _ x: Int, _ y: Int) {
        tiles[(y * City.width) + x] = tile
    }

    func count(_ tile: Tile) -> Int {
        tiles.reduce(0) { $0 + ($1 == tile ? 1 : 0) }
    }

    var zonedCount: Int {
        tiles.reduce(0) { $0 + ($1.isZone ? 1 : 0) }
    }

    /// Uses `tool` on a square, if the city can afford it and it changes anything.
    @discardableResult
    func apply(_ tool: Tool, _ x: Int, _ y: Int) -> Bool {
        let current = tile(x, y)
        guard current != .water, current != tool.tile, funds >= tool.cost else {
            return false
        }
        set(tool.tile, x, y)
        funds -= tool.cost
        updateDemand()
        noteEarned()
        return true
    }

    /// Puts up an earned landmark, if the city can afford it and doesn't have one.
    func build(_ landmark: Landmark, _ x: Int, _ y: Int) -> Bool {
        guard earned.contains(landmark), !has(landmark), tile(x, y) != .water, funds >= landmark.cost else {
            return false
        }
        set(.landmark(landmark), x, y)
        funds -= landmark.cost
        updateDemand()
        return true
    }

    func has(_ landmark: Landmark) -> Bool {
        tiles.contains(.landmark(landmark))
    }

    /// How much of a landmark's goal the city has now.
    func progress(toward landmark: Landmark) -> Int {
        landmark == .garden ? count(.park) : population
    }

    private func noteEarned() {
        for landmark in Landmark.allCases where progress(toward: landmark) >= landmark.goal {
            earned.insert(landmark)
        }
    }

    var date: String {
        "\(City.monthNames[month]) \(year)"
    }

    /// What taxes bring in each month.
    var income: Int {
        Int(Float(population) * taxRate / 100 * 3)
    }

    /// What roads and parks cost each month, at their funding.
    var upkeep: Int {
        Int((Float(count(.road)) * roadFunding / 100) + (Float(count(.park)) * 5 * parkFunding / 100))
    }

    /// What's left each month, below zero when the city spends more than it takes in.
    var balance: Int {
        income - upkeep
    }

    func resetBudget() {
        taxRate = City.defaultTaxRate
        roadFunding = 100
        parkFunding = 100
    }

    /// Moves the calendar on a month: money comes and goes, and people move in or out.
    func advanceMonth() {
        funds += income - upkeep
        let homes = count(.residential) * 30
        let jobs = (count(.commercial) + count(.industrial)) * 24
        let taxDrag = 1 - (max(0, taxRate - City.defaultTaxRate) / 30)
        let target = count(.road) > 0 ? Float(min(homes, jobs + 200)) * taxDrag : 0
        population += Int((target - Float(population)) * 0.1)
        population = max(0, population)
        month += 1
        if month == 12 {
            month = 0
            year += 1
        }
        updateDemand()
        noteEarned()
    }

    private func updateDemand() {
        let homes = Float(count(.residential) * 30)
        let shops = Float(count(.commercial) * 24)
        let industry = Float(count(.industrial) * 24)
        func clamp(_ value: Float) -> Float {
            min(max(value, 0), 1)
        }
        demand = (
            residential: clamp(0.5 + ((shops + industry - homes) / max(homes + shops + industry, 1))),
            commercial: clamp(0.5 + (((Float(population) * 0.4) - shops) / max(Float(population), 1))),
            industrial: clamp(0.5 + (((Float(population) * 0.5) - industry) / max(Float(population), 1)))
        )
    }
}

// MARK: - Windows

/// Closes or minimizes a window that asks, the way most of the city's windows want.
func handleCloseAndMinimize(_ event: WindowFrame.Event, of frame: WindowFrame, in windows: WindowManager) {
    switch event {
    case .closeRequested:
        windows.close(frame)
    case .minimizeRequested:
        windows.minimize(frame)
    default:
        break
    }
}

/// A yes-or-no question in a modal window that dims what's behind it. One window serves every
/// question: whoever asks passes what to do with the answer.
final class ConfirmWindow {
    let frame: WindowFrame
    private let view: UIView
    private var answer: ((Bool) -> Void)?

    init(theme: InterfaceTheme) {
        view = makeCityView(loadCityScript(named: "confirm"), theme: theme)
        frame = WindowFrame(view: view)
        // A question needs an answer, so the window closes only through Yes or No.
        frame.showsCloseButton = false
    }

    func ask(_ title: String, _ question: String, in windows: WindowManager, then answer: @escaping (Bool) -> Void) {
        frame.title = title
        view.setText(question, named: "message")
        self.answer = answer
        windows.open(frame, modal: true, dimsBehind: true) { [unowned self, unowned windows] event in
            switch event {
            case .view(.pressed(control: "yes")):
                finish(true, in: windows)
            case .view(.pressed(control: "no")):
                finish(false, in: windows)
            default:
                break
            }
        }
    }

    private func finish(_ isYes: Bool, in windows: WindowManager) {
        windows.close(frame)
        let answer = self.answer
        self.answer = nil
        answer?(isYes)
    }
}

/// Someone's portrait: a head and shoulders the demo paints itself. A real game would load it from
/// its data or a mod. It's taller than wide, so a square button shows it keeping its shape.
private func portrait(skin: Color, coat: Color, background: Color) -> Texture2D {
    var image = GenImageColor(80, 100, background)
    ImageDrawCircle(&image, 40, 104, 38, coat)
    ImageDrawCircle(&image, 40, 42, 20, skin)
    defer { UnloadImage(image) }
    return LoadTextureFromImage(image)
}

/// The petitions: who's asking, what they want, and what each advisor thinks of it. The portraits
/// are textures of the demo's own, which the view shows by name.
final class PetitionWindow {
    private struct Petition {
        let petitioner: String
        let wanted: String
        let plea: String
        let effects: String
        let portrait: Texture2D
        // What each advisor thinks, in the order of their buttons.
        let opinions: [String]
    }

    struct Advisor {
        /// Its button's name in the petition, which also starts its controls' names in city/meet.uix.
        let button: String
        let name: String
        let portrait: Texture2D
    }

    let frame: WindowFrame
    private let view: UIView
    // An advisor's view, a sheet over the petition: the petition waits, and the city doesn't.
    private let opinion: UIView
    let opinionFrame: WindowFrame
    let advisors: [Advisor]
    private let petitions: [Petition]
    private var shown = 0
    // The petitions nobody has answered yet, by their places in `petitions`.
    private var waiting: [Int]
    /// What the player told each petitioner, oldest first.
    private(set) var answers: [String] = []
    /// Told when the player answers one.
    var onAnswer: () -> Void = {}

    /// Who's waiting, and what for, in order.
    var summaries: [String] {
        waiting.map { "\(petitions[$0].petitioner): \(petitions[$0].wanted)" }
    }

    init(theme: InterfaceTheme) {
        view = makeCityView(loadCityScript(named: "petition"), theme: theme)
        frame = WindowFrame(view: view, title: "Petition")
        opinion = makeCityView(loadCityScript(named: "opinion"), theme: theme)
        opinionFrame = WindowFrame(view: opinion)
        frame.showsMinimizeButton = true
        let slate = Color(r: 58, g: 70, b: 92, a: 255)
        advisors = [
            Advisor(button: "treasurer", name: "Odette Crane, Treasurer", portrait: portrait(skin: Color(r: 226, g: 180, b: 148, a: 255), coat: Color(r: 40, g: 120, b: 90, a: 255), background: slate)),
            Advisor(button: "planner", name: "Bram Okafor, Planner", portrait: portrait(skin: Color(r: 120, g: 80, b: 58, a: 255), coat: Color(r: 200, g: 150, b: 50, a: 255), background: slate)),
            Advisor(button: "sheriff", name: "June Halloway, Sheriff", portrait: portrait(skin: Color(r: 196, g: 146, b: 110, a: 255), coat: Color(r: 60, g: 80, b: 170, a: 255), background: slate)),
        ]
        petitions = [
            Petition(
                petitioner: "Wilhelmina Featherstonehaugh-Lindqvist",
                wanted: "street lamps on every road",
                plea: """
                    Mayor, my bakery opens at five, and the street outside is as dark as my rye. I've walked into \
                    the same mailbox four times this month. The mailbox is winning.

                    My neighbors feel the same. The florist carries a lantern. The butcher sings so that nobody \
                    bumps into him, and he only knows the one song.

                    Please, put up some street lamps. We'd pay our share, and I'd bring rolls to the opening.
                    """,
                effects: "Lights every road tile, which makes homes along them more popular. Costs $120 a month from next month.",
                portrait: portrait(skin: Color(r: 238, g: 200, b: 172, a: 255), coat: Color(r: 180, g: 70, b: 90, a: 255), background: Color(r: 90, g: 76, b: 60, a: 255)),
                opinions: [
                    "We can afford it, Mayor, but only just. Ask me again after tax day and I'll smile when I say so.",
                    "Lit streets get walked. Walked streets get shops. I'd have done it years ago.",
                    "Half my calls are people bumping into that mailbox. Please.",
                ]
            ),
            Petition(
                petitioner: "Theo Marsh",
                wanted: "a duck pond",
                plea: "Can we have a duck pond?",
                effects: "Turns one park tile into a pond.",
                portrait: portrait(skin: Color(r: 150, g: 104, b: 76, a: 255), coat: Color(r: 90, g: 160, b: 200, a: 255), background: Color(r: 60, g: 90, b: 70, a: 255)),
                opinions: ["Ducks pay no taxes.", "Yes.", "I have no quarrel with ducks."]
            ),
        ]
        waiting = Array(petitions.indices)
        for advisor in advisors {
            // The picture takes the text's place on the screen, but a snapshot still gives the name.
            view.setText(advisor.name, named: advisor.button)
            view.setImage(advisor.portrait, named: advisor.button)
        }
        showPetition()
    }

    /// Unloads the portraits. The view shows none of them afterward.
    func unload() {
        view.setImage(nil, named: "petitioner")
        opinion.setImage(nil, named: "advisor")
        for advisor in advisors {
            view.setImage(nil, named: advisor.button)
        }
        for texture in advisors.map(\.portrait) + petitions.map(\.portrait) {
            UnloadTexture(texture)
        }
    }

    /// Opens the petition in this row of `summaries`, closing an opinion on the last one.
    func open(row: Int, in windows: WindowManager, at start: Vector2? = nil) {
        guard waiting.indices.contains(row) else {
            return
        }
        windows.close(opinionFrame)
        for advisor in advisors {
            view.setSelected(false, named: advisor.button)
        }
        shown = waiting[row]
        showPetition()
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            if case let .view(.pressed(control: name)) = event {
                press(name, in: windows)
            }
            handleCloseAndMinimize(event, of: frame, in: windows)
        }
    }

    /// Shows what an advisor thinks of the petition, over it.
    func ask(_ button: String, in windows: WindowManager) {
        guard let index = advisors.firstIndex(where: { $0.button == button }) else {
            return
        }
        for advisor in advisors {
            view.setSelected(advisor.button == button, named: advisor.button)
        }
        let advisor = advisors[index]
        opinionFrame.title = advisor.name
        opinion.setImage(advisor.portrait, named: "advisor")
        opinion.setText(petitions[shown].opinions[index], named: "words")
        fitHeight(of: opinion)
        windows.open(opinionFrame, over: frame) { [unowned self, unowned windows] event in
            switch event {
            case .view(.pressed(control: "ok")), .closeRequested:
                windows.close(opinionFrame)
                // This also runs when the petition closes and takes the opinion with it.
                view.setSelected(false, named: button)
            default:
                break
            }
        }
    }

    private func press(_ name: String, in windows: WindowManager) {
        switch name {
        case "agree", "turnDown":
            // The demo's city only takes note: a real one would pass the petition or not.
            waiting.removeAll { $0 == shown }
            let wanted = petitions[shown].wanted
            answers.append("\(name == "agree" ? "Agreed to" : "Turned down") \(wanted)")
            windows.close(frame)
            onAnswer()
        default:
            ask(name, in: windows)
        }
    }

    private func showPetition() {
        let petition = petitions[shown]
        view.setText(petition.petitioner, named: "name")
        view.setText(petition.plea, named: "plea")
        view.setText(petition.effects, named: "effects")
        view.setImage(petition.portrait, named: "petitioner")
        fitHeight(of: view)
    }

    /// Fits the windows to their words again, which can wrap elsewhere in a font loaded at another size.
    func refit() {
        fitHeight(of: view)
        fitHeight(of: opinion)
    }

    // The stacks place everything, and the window is as tall as they come to.
    private func fitHeight(of view: UIView) {
        view.setWindowSize(Vector2(x: view.windowSize.x, y: view.fittingHeight(margin: 12)))
    }
}

/// Who the mayor can meet, in a drawer with tabs. A click on someone waiting opens their petition over it.
final class MeetDrawer {
    let frame: WindowFrame
    private let view: UIView
    private let petition: PetitionWindow

    init(theme: InterfaceTheme, petition: PetitionWindow) {
        view = makeCityView(loadCityScript(named: "meet"), theme: theme)
        frame = WindowFrame(view: view)
        self.petition = petition
        for advisor in petition.advisors {
            view.setImage(advisor.portrait, named: advisor.button + "Portrait")
            view.setText(advisor.name, named: advisor.button + "Name")
        }
        petition.onAnswer = { [unowned self] in showPetitions() }
        showPetitions()
    }

    func open(in windows: WindowManager) {
        windows.openDrawer(frame) { [unowned self, unowned windows] event in
            switch event {
            // A click opens a petition at once, but an arrow key only chooses one, for Enter to open.
            case .view(.selected(control: "waiting", index: _, item: _)):
                if IsMouseButtonPressed(.left) {
                    openPicked(in: windows)
                }
            // Enter, or a quick second click on a row, which is a double-click.
            case .view(.submitted(control: "waiting", text: _)):
                openPicked(in: windows)
            // Its handle, or Escape.
            case .closeRequested:
                windows.closeDrawer()
            default:
                break
            }
        }
    }

    /// Has the advisors say how the city is doing.
    func show(_ city: City) {
        let balance = city.balance
        view.setText(
            balance < 0
                ? "We lose \(signed(-balance).dropFirst()) a month. Taxes or upkeep, Mayor. Pick one."
                : "We're \(signed(balance).dropFirst()) ahead each month. I may smile.",
            named: "treasurerWords"
        )
        let wanted = max(city.demand.residential, city.demand.commercial, city.demand.industrial)
        let zone = wanted == city.demand.residential ? "homes" : wanted == city.demand.commercial ? "shops" : "industry"
        view.setText("If you're zoning, make it \(zone). That's what people ask me for.", named: "plannerWords")
        view.setText("\(grouped(city.population)) people, and I know most of them. Quiet week.", named: "sheriffWords")
    }

    /// Switches to a tab, for a scene.
    func showTab(_ item: String) {
        view.setSelected(true, named: item)
    }

    // The portraits are the petition's, which unloads them.
    func forgetPortraits() {
        for advisor in petition.advisors {
            view.setImage(nil, named: advisor.button + "Portrait")
        }
    }

    // Nothing stays selected, so the same row can be clicked again.
    private func openPicked(in windows: WindowManager) {
        guard let list = view.list(named: "waiting"), let row = list.selectedIndex else {
            return
        }
        list.selectedIndex = nil
        petition.open(row: row, in: windows)
    }

    private func showPetitions() {
        let summaries = petition.summaries
        view.list(named: "waiting")?.items = summaries
        view.setHidden(summaries.isEmpty, named: "heading")
        view.setHidden(summaries.isEmpty, named: "waiting")
        view.setHidden(!summaries.isEmpty, named: "nobody")
        view.list(named: "answered")?.items = petition.answers
        view.setHidden(petition.answers.isEmpty, named: "answered")
        view.setHidden(!petition.answers.isEmpty, named: "noAnswers")
    }
}

/// The landmarks the city has earned and is working toward, in a drawer over a skyline of the demo's own.
final class MilestonesDrawer {
    let frame: WindowFrame
    private let view: UIView
    // The landmark the drawer was opened for, whose card says so until it's opened again.
    private var news: Landmark?

    init(theme: InterfaceTheme) {
        view = makeCityView(loadCityScript(named: "milestones"), theme: theme)
        frame = WindowFrame(view: view)
        // The skyline stays where it is while the cards scroll over it.
        frame.drawBackground = drawDusk
        frame.drawRegion = { name, bounds in
            if name == "sign" {
                drawSign(in: bounds)
            }
        }
    }

    /// Opens the drawer, at the card of a landmark that was just earned, if there is one.
    ///
    /// - Parameters:
    ///   - windows: What runs the drawer.
    ///   - news: The landmark just earned.
    ///   - build: What to do when the player picks one to build.
    func open(in windows: WindowManager, news: Landmark? = nil, build: @escaping (Landmark) -> Void) {
        self.news = news
        if let news {
            view.scrollIntoView(news.rawValue + "Build")
        }
        windows.openDrawer(frame) { [unowned windows] event in
            switch event {
            case let .view(.pressed(control: name)):
                if let landmark = Landmark.allCases.first(where: { $0.rawValue + "Build" == name }) {
                    build(landmark)
                }
            // Its handle, or Escape.
            case .closeRequested:
                windows.closeDrawer()
            default:
                break
            }
        }
    }

    func show(_ city: City) {
        view.setText(city.name, named: "cityName")
        view.setText("Population \(grouped(city.population))", named: "population")
        for landmark in Landmark.allCases {
            show(landmark, in: city)
        }
    }

    private func show(_ landmark: Landmark, in city: City) {
        let name = landmark.rawValue
        let isEarned = city.earned.contains(landmark)
        let isBuilt = city.has(landmark)
        let done = min(city.progress(toward: landmark), landmark.goal)
        view.setStyle(isEarned ? "earnedCard" : "lockedCard", named: name + "Card")
        view.setHidden(isEarned, named: name + "Progress")
        view.setHidden(!isEarned || isBuilt, named: name + "Build")
        view.setDisabled(city.funds < landmark.cost, named: name + "Build")
        view.setValue(Float(done) / Float(landmark.goal), named: name + "Progress")
        view.setStyle(isEarned ? "earnedName" : "lockedName", named: name + "Name")
        view.setStyle(isEarned ? "earnedStatus" : "lockedStatus", named: name + "Status")
        view.setText(landmark == news ? "\(landmark.title) Approved" : landmark.title, named: name + "Name")
        let status = if !isEarned {
            "\(grouped(done)) of \(grouped(landmark.goal)) \(landmark.measure)"
        } else if isBuilt {
            "In the city"
        } else if city.funds < landmark.cost {
            "$\(grouped(landmark.cost)) to build, more than the city has"
        } else {
            "$\(grouped(landmark.cost)) to build"
        }
        view.setText(status, named: name + "Status")
    }
}

// A town at dusk: a sky, two rows of buildings with a few lit windows, the sign's posts, and a road with a taxi.
private func drawDusk(in bounds: Rectangle) {
    func fill(_ x: Float, _ y: Float, _ width: Float, _ height: Float, _ color: Color) {
        DrawRectangleRec(Rectangle(x: bounds.x + x, y: bounds.y + y, width: width, height: height), color)
    }
    let ground = bounds.height - 52
    fill(0, 0, bounds.width, bounds.height, Color(r: 76, g: 92, b: 186, a: 255))
    fill(0, bounds.height * 0.3, bounds.width, bounds.height, Color(r: 64, g: 78, b: 166, a: 255))
    let rows: [(share: Float, width: Float, color: Color)] = [
        (0.55, 46, Color(r: 52, g: 64, b: 144, a: 255)),
        (0.34, 62, Color(r: 38, g: 48, b: 112, a: 255)),
    ]
    for (rowIndex, row) in rows.enumerated() {
        for index in 0...Int(bounds.width / row.width) {
            // Any repeating mix of heights and lights will do.
            let mix = (index * 37) + (index * index * 11) + (rowIndex * 23)
            let tall = ground * row.share * (0.5 + (Float(mix % 100) / 200))
            let left = Float(index) * row.width
            fill(left, ground - tall, row.width - 3, tall, row.color)
            for light in 0..<3 where (mix + light) % 2 == 0 {
                fill(left + 10 + (Float(light) * 14), ground - tall + 14 + (Float((mix * (light + 3)) % 60)), 5, 6, Color(r: 255, g: 210, b: 63, a: 255))
            }
        }
    }
    for post in [bounds.width * 0.22, bounds.width * 0.78] {
        fill(post - 4, 100, 8, ground - 96, Color(r: 150, g: 160, b: 178, a: 255))
        fill(post - 4, 100, 3, ground - 96, Color(r: 184, g: 192, b: 206, a: 255))
    }
    fill(0, ground, bounds.width, 12, Color(r: 44, g: 120, b: 62, a: 255))
    fill(0, ground + 12, bounds.width, 40, Color(r: 58, g: 60, b: 70, a: 255))
    for dash in 0...Int(bounds.width / 40) {
        fill((Float(dash) * 40) + 6, ground + 31, 22, 3, Color(r: 255, g: 210, b: 63, a: 255))
    }
    // The taxi drives off the right side and comes back on the left.
    let taxi = Float((GetTime() * 28).truncatingRemainder(dividingBy: Double(bounds.width + 120))) - 60
    let yellow = Color(r: 255, g: 205, b: 40, a: 255)
    fill(taxi, ground + 25, 50, 12, yellow)
    fill(taxi + 11, ground + 16, 27, 10, yellow)
    fill(taxi + 14, ground + 18, 9, 7, Color(r: 44, g: 58, b: 110, a: 255))
    fill(taxi + 26, ground + 18, 9, 7, Color(r: 44, g: 58, b: 110, a: 255))
    for wheel in [taxi + 11, taxi + 39] {
        DrawCircleV(Vector2(x: bounds.x + wheel, y: bounds.y + ground + 38), 5, Color(r: 24, g: 26, b: 32, a: 255))
    }
}

// A green road sign with a white line inside its edge. The document writes on it.
private func drawSign(in bounds: Rectangle) {
    let inner = Rectangle(x: bounds.x + 4, y: bounds.y + 4, width: bounds.width - 8, height: bounds.height - 8)
    let face = Rectangle(x: bounds.x + 6, y: bounds.y + 6, width: bounds.width - 12, height: bounds.height - 12)
    let green = Color(r: 23, g: 99, b: 58, a: 255)
    DrawRectangleRounded(bounds, 0.18, 8, green)
    DrawRectangleRounded(inner, 0.16, 8, .white)
    DrawRectangleRounded(face, 0.14, 8, green)
}

/// The budget: taxes and funding, in a modal window that pauses the city.
final class BudgetWindow {
    let frame: WindowFrame
    private let view: UIView
    private let city: City
    private let confirm: ConfirmWindow

    init(theme: InterfaceTheme, city: City, confirm: ConfirmWindow) {
        view = makeCityView(loadCityScript(named: "budget"), theme: theme)
        frame = WindowFrame(view: view, title: "Budget")
        self.city = city
        self.confirm = confirm
    }

    func open(in windows: WindowManager) {
        showBudget()
        windows.open(frame, modal: true) { [unowned self, unowned windows] event in
            handle(event, in: windows)
        }
    }

    private func handle(_ event: WindowFrame.Event, in windows: WindowManager) {
        switch event {
        case let .view(.changed(control: "tax", value: value)):
            city.taxRate = value.rounded()
        case let .view(.changed(control: "roads", value: value)):
            city.roadFunding = value.rounded()
        case let .view(.changed(control: "parks", value: value)):
            city.parkFunding = value.rounded()
        case .view(.pressed(control: "reset")):
            // A second modal window stacks on this one, and dims what's behind it.
            confirm.ask("Reset the Budget", "Put taxes back to 7%, and fund roads and parks in full?", in: windows) { [unowned self] isYes in
                if isYes {
                    city.resetBudget()
                    showBudget()
                }
            }
        case .view(.pressed(control: "done")), .closeRequested:
            windows.close(frame)
        default:
            break
        }
        showFigures()
    }

    private func showBudget() {
        view.setValue(city.taxRate, named: "tax")
        view.setValue(city.roadFunding, named: "roads")
        view.setValue(city.parkFunding, named: "parks")
        showFigures()
    }

    private func showFigures() {
        view.setText("\(Int(city.taxRate))%", named: "taxValue")
        view.setText("\(Int(city.roadFunding))%", named: "roadsValue")
        view.setText("\(Int(city.parkFunding))%", named: "parksValue")
        view.setText("\(signed(city.balance)) a month", named: "balance")
        view.setStyle(city.balance < 0 ? "largeLoss" : "largeGain", named: "balance")
        view.setText("Taxes bring in $\(grouped(city.income)), and upkeep costs $\(grouped(city.upkeep))", named: "summary")
    }
}

/// Demand for each zone, in a window that stays open and minimizes.
final class DemandWindow {
    let frame: WindowFrame
    private let view: UIView
    private let script: UIScript
    private var demand: (residential: Float, commercial: Float, industrial: Float) = (0.5, 0.5, 0.5)

    init(theme: InterfaceTheme) {
        script = loadCityScript(named: "demand")
        view = makeCityView(script, theme: theme)
        frame = WindowFrame(view: view, title: "Demand")
        frame.showsMinimizeButton = true
        // The chart is a region in the document, which the window draws itself wherever it's drawn.
        frame.drawRegion = { [unowned self] name, bounds in
            if name == "chart" {
                drawChart(in: bounds)
            }
        }
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            handleCloseAndMinimize(event, of: frame, in: windows)
        }
    }

    func show(_ city: City) {
        demand = city.demand
    }

    // Three bars from a middle line: up for demand, down for too much of a zone. The colors come
    // from the document's styles, so the look stays in the document.
    private func drawChart(in bounds: Rectangle) {
        let theme = view.theme
        let chart = script.styles["chart"]?.resolved(in: theme)
        theme.fillRectangle(bounds, chart?.backgroundColor ?? theme.inputBackground)
        let middle = bounds.y + (bounds.height / 2)
        DrawLine(Int(bounds.x), Int(middle), Int(bounds.x + bounds.width), Int(middle), theme.border)
        let bars: [(style: String, value: Float)] = [
            ("residentialBar", demand.residential),
            ("commercialBar", demand.commercial),
            ("industrialBar", demand.industrial),
        ]
        let slot = bounds.width / Float(bars.count)
        let barWidth: Float = 28
        for (index, bar) in bars.enumerated() {
            let height = (bar.value - 0.5) * (bounds.height - 8)
            let x = bounds.x + (slot * Float(index)) + ((slot - barWidth) / 2)
            DrawRectangleRec(
                Rectangle(x: x, y: height > 0 ? middle - height : middle, width: barWidth, height: abs(height)),
                script.styles[bar.style]?.fillColor ?? theme.accent
            )
        }
        theme.outlineRectangle(bounds, chart?.borderColor ?? theme.border)
    }
}

/// How to play, in a read-only text area that scrolls. The window resizes by its grip, and the
/// area follows its edges.
final class HelpWindow {
    let frame: WindowFrame

    init(theme: InterfaceTheme) {
        let view = makeCityView(loadCityScript(named: "help"), theme: theme)
        view.setText(
            """
            Pick a tool on the left, then click or drag on the map to build. Zones need roads before \
            anyone moves in.

            R zones are homes, C zones are shops, and I zones are industry. The Demand window shows \
            which the city wants.

            Click the funds in the status bar for the budget. The city pauses while it's open, as it \
            does for every modal window.

            Milestones shows what the city can earn, and opens by itself when it does. Meet shows who \
            wants to see you. Both slide in from the side, and the city goes on. Their handles or Escape \
            put them away, and so does picking a tool.

            The City, Demand, and Help windows stay open beside the map. Drag them by their title bars, \
            and minimize them with the orange button. They wait as icons above the status bar.

            Drag this window's bottom-right corner to resize it.

            With nothing open to put away, Escape asks to leave for the main menu.
            """,
            named: "helpText"
        )
        frame = WindowFrame(view: view, title: "Help")
        frame.showsMinimizeButton = true
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            handleCloseAndMinimize(event, of: frame, in: windows)
        }
    }
}

/// What the player chose in the settings window.
struct CitySettings {
    /// How fast the headlines go by. Its raw value is its row's name in the pop-up list.
    enum NewsSpeed: String, CaseIterable {
        case slow, normal, fast

        var pixelsPerSecond: Float {
            switch self {
            case .slow: 30
            case .normal: 60
            case .fast: 120
            }
        }
    }

    /// The sizes to pick from, smallest first, each a row in the pop-up list.
    static let textSizes: [InterfaceScale] = [.normal, InterfaceScale(1.25), InterfaceScale(1.5), InterfaceScale(2)]

    var textSize = InterfaceScale.normal
    var showsLetters = true
    var showsLines = true
    var showsSquare = true
    var showsNews = true
    var newsSpeed = NewsSpeed.normal
    var headline = ""
    /// How long a month lasts at normal speed, in seconds.
    var monthLength: Float = 1.5
    var asksBeforeLeaving = true
}

/// The settings, on a page that scrolls. The view holds the choices, so the demo asks for them each
/// frame, and what's typed counts without waiting for Enter.
final class SettingsWindow {
    let frame: WindowFrame
    private let view: UIView
    private let confirm: ConfirmWindow

    init(theme: InterfaceTheme, confirm: ConfirmWindow, settings: CitySettings) {
        view = makeCityView(loadCityScript(named: "settings"), theme: theme)
        frame = WindowFrame(view: view, title: "Settings")
        frame.showsMinimizeButton = true
        self.confirm = confirm
        view.setRows(CitySettings.NewsSpeed.allCases.map { speed in
            PopupRow(name: speed.rawValue, title: speed.rawValue.capitalized)
        }, named: "speed")
        show(settings)
    }

    /// What's chosen now.
    var settings: CitySettings {
        CitySettings(
            textSize: CitySettings.textSizes.first { Self.name(of: $0) == view.picked(named: "textSize") } ?? .normal,
            showsLetters: view.isSelected(named: "letters"),
            showsLines: view.isSelected(named: "lines"),
            showsSquare: view.isSelected(named: "square"),
            showsNews: view.isSelected(named: "ticker"),
            newsSpeed: view.picked(named: "speed").flatMap(CitySettings.NewsSpeed.init) ?? .normal,
            headline: view.text(named: "headline") ?? "",
            monthLength: view.value(named: "month") ?? 1.5,
            asksBeforeLeaving: view.isSelected(named: "asks")
        )
    }

    /// Whether the player is typing a headline, so keys shouldn't reach the game.
    var isTyping: Bool {
        view.focusedControl == "headline"
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case .view(.pressed(control: "defaults")):
                confirm.ask("Default Settings", "Put every setting back as it was, your own headline included?", in: windows) { [unowned self] isYes in
                    if isYes {
                        show(CitySettings())
                    }
                }
            case .view(.pressed(control: "done")):
                windows.close(frame)
            case .view(.toggled), .view(.changed):
                showDetails()
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }

    // The least the interface can do with: the status bar's own minimum across, and this window, the
    // tallest, above it.
    private static let roomNeeded = Vector2(x: 640, y: 420)

    /// Offers the text sizes the screen has room for, and says why when there's none for a larger one.
    ///
    /// Called every frame, since resizing the screen changes what fits. The size the player picked stays
    /// picked, and comes back once there's room for it again.
    ///
    /// - Returns: The size to use, the one picked or the largest below it that fits.
    func updateTextSize() -> InterfaceScale {
        let picked = settings.textSize
        let room = Self.roomNeeded
        let used = CitySettings.textSizes.last { $0.factor <= picked.factor && $0.fits(room) } ?? .normal
        view.setRows(CitySettings.textSizes.map { size in
            let fits = size == .normal || size.fits(room)
            return PopupRow(
                name: Self.name(of: size),
                title: Self.name(of: size),
                detail: fits ? nil : "Needs a larger window",
                isDisabled: !fits
            )
        }, named: "textSize")
        view.setText(
            picked == used
                ? "Windows and buttons grow with it. The map doesn't."
                : "Shown at \(Self.name(of: used)) until the game's window is larger.",
            named: "textSizeAbout"
        )
        return used
    }

    /// Picks a text size, for a scene.
    func pick(textSize: InterfaceScale) {
        view.setPicked(Self.name(of: textSize), named: "textSize")
    }

    private static func name(of size: InterfaceScale) -> String {
        "\(Int((size.factor * 100).rounded()))%"
    }

    /// Scrolls down to a setting, for a scene.
    func scroll(to name: String) {
        view.scrollIntoView(name)
    }

    private func show(_ settings: CitySettings) {
        pick(textSize: settings.textSize)
        view.setSelected(settings.showsLetters, named: "letters")
        view.setSelected(settings.showsLines, named: "lines")
        view.setSelected(settings.showsSquare, named: "square")
        view.setSelected(settings.showsNews, named: "ticker")
        view.setPicked(settings.newsSpeed.rawValue, named: "speed")
        view.setText(settings.headline, named: "headline")
        view.setValue(settings.monthLength, named: "month")
        view.setSelected(settings.asksBeforeLeaving, named: "asks")
        showDetails()
    }

    // The month's length in words, and the news settings only while there's news.
    private func showDetails() {
        let seconds = settings.monthLength
        view.setText(seconds == 1 ? "1 second" : "\(seconds.formatted()) seconds", named: "monthValue")
        view.setHidden(!settings.showsNews, named: "newsDetails")
    }
}

/// The city's name, edited in its title, with tabs for its figures, its ordinances, and its
/// neighbours, as CityLimits' city panel has. The document's tabs switch themselves, so the panel
/// only fills in figures, and the levels its pop-up lists offer.
final class CityPanelWindow {
    /// How far an ordinance goes, and what that does and costs a year.
    private struct Level {
        let name: String
        let title: String
        let effect: String
        let cost: Int
        /// The people a city needs before it can be picked.
        var population = 0
    }

    /// An ordinance's checkbox, and its levels, of which the first starts picked. One with a single
    /// level has nothing to pick.
    private struct Ordinance {
        let name: String
        let levels: [Level]

        var popup: String { name + "Level" }
    }

    private static let ordinances = [
        Ordinance(name: "curfew", levels: [
            Level(name: "curfew", title: "Curfew", effect: "", cost: 120),
        ]),
        Ordinance(name: "rationing", levels: [
            Level(name: "lawns", title: "Lawns", effect: "Water use -5%", cost: 80),
            Level(name: "oddDays", title: "Odd days", effect: "Water use -15%", cost: 140),
            Level(name: "emergency", title: "Emergency", effect: "Water use -40%, and nobody is happy", cost: 260),
        ]),
        Ordinance(name: "clinics", levels: [
            Level(name: "weekdays", title: "Weekdays", effect: "Health +5%", cost: 450),
            Level(name: "everyDay", title: "Every day", effect: "Health +10%", cost: 800),
            Level(name: "allHours", title: "Round the clock", effect: "Health +20%", cost: 1_500, population: 500),
        ]),
        Ordinance(name: "carpools", levels: [
            Level(name: "main", title: "Main road", effect: "Traffic -4%", cost: 200),
            Level(name: "every", title: "Every road", effect: "Traffic -9%", cost: 520),
        ]),
    ]

    // The cities next door, and how many live in each, as in the game. Millbury hasn't agreed to trade yet.
    private static let neighbours = [
        (side: "North", city: "Clearwater, 70,828", trades: true), (side: "East", city: "Millbury, no deal yet", trades: false),
        (side: "South", city: "Fairhaven, 40,801", trades: true), (side: "West", city: "Brookfield, 38,986", trades: true),
    ]

    let frame: WindowFrame
    private let view: UIView
    private let city: City

    init(theme: InterfaceTheme, city: City) {
        view = makeCityView(loadCityScript(named: "citypanel"), theme: theme)
        frame = WindowFrame(view: view)
        frame.showsMinimizeButton = true
        self.city = city
        view.setText(city.name, named: "cityName")
        for ordinance in Self.ordinances {
            view.setPicked(ordinance.levels[0].name, named: ordinance.popup)
        }
        view.setRows(Self.neighbours.map { side, city, trades in
            SceneRow(name: side, values: [
                "side": .text(side), "city": .text(city), "cityStyle": .text(trades ? "value" : "dim"),
            ])
        }, of: "next")
        showOrdinances()
    }

    /// Whether the player is typing in the panel, so keys shouldn't reach the game.
    var isTyping: Bool {
        frame.isEditingTitle
    }

    func open(in windows: WindowManager, at start: Vector2? = nil) {
        windows.open(frame, at: start) { [unowned self, unowned windows] event in
            switch event {
            case let .view(.submitted(control: "cityName", text: name)):
                if name.isEmpty {
                    view.setText(city.name, named: "cityName")
                } else {
                    city.name = name
                }
            case .view(.toggled), .view(.selected):
                showOrdinances()
            default:
                handleCloseAndMinimize(event, of: frame, in: windows)
            }
        }
    }

    func show(_ city: City) {
        view.setText("\(grouped(city.population)) \(city.population == 1 ? "person" : "people")", named: "population")
        view.setText("Founded in \(city.founded)", named: "founded")
        view.setText(grouped(city.zonedCount), named: "zones")
        view.setText(grouped(city.count(.road)), named: "roads")
        showLevels()
    }

    /// Switches to the Ordinances tab with `passed` passed, as a scene shows it.
    func showOrdinances(passing passed: [String]) {
        view.setSelected(true, named: "ordinancesTab")
        for name in passed {
            view.setSelected(true, named: name)
        }
        showOrdinances()
    }

    /// Opens an ordinance's list of levels as a click on it does, for a scene.
    func openLevels(of name: String) {
        guard let button = view.bounds(named: name + "Level", at: .zero) else {
            fail("city/citypanel.uix has no level for \(name)")
        }
        _ = view.pressButton(at: Vector2(x: button.x + 1, y: button.y + 1), origin: .zero)
    }

    // Filled every frame, since a level opens up once the city is big enough. The same rows as before
    // cost nothing.
    private func showLevels() {
        for ordinance in Self.ordinances where ordinance.levels.count > 1 {
            view.setRows(ordinance.levels.map { level in
                let isLocked = city.population < level.population
                return PopupRow(
                    name: level.name,
                    title: level.title,
                    detail: isLocked ? "Needs \(grouped(level.population)) people" : level.effect,
                    figure: "-$\(grouped(level.cost))",
                    figureStyle: "cost",
                    isDisabled: isLocked
                )
            }, named: ordinance.popup)
        }
    }

    private func pickedLevel(of ordinance: Ordinance) -> Level {
        let picked = view.picked(named: ordinance.popup)
        return ordinance.levels.first { $0.name == picked } ?? ordinance.levels[0]
    }

    // What each ordinance costs at its level, and all those passed together.
    private func showOrdinances() {
        for ordinance in Self.ordinances {
            view.setText("-$\(grouped(pickedLevel(of: ordinance).cost))", named: ordinance.name + "Cost")
        }
        let passed = Self.ordinances.filter { view.isSelected(named: $0.name) }
        let cost = passed.reduce(0) { $0 + pickedLevel(of: $1).cost }
        view.setText(
            passed.isEmpty ? "No ordinances passed" : "\(passed.count) passed, costing $\(grouped(cost)) a year",
            named: "ordinanceCost"
        )
    }
}

// MARK: - The demo

/// How the city demo ended.
enum CityDemoEnding {
    /// The player chose to go back to the main menu.
    case menu

    /// The window closed, or a screenshot was taken.
    case quit
}

/// The city demo's HUD, windows, and loop.
final class CityDemo {
    private static let tileSize: Float = 16
    private static let iconSize = Vector2(x: 110, y: 22)
    private static let headlines = [
        "Council Votes To Paint Every Fire Hydrant A Different Color",
        "Local Pigeon Elected Honorary Traffic Warden",
        "Residents Report Suspiciously Punctual Buses",
        "Mayor Promises Parks, Delivers Several Benches",
        "Bridgeport Bakery Sells Out Of Bread Shaped Like Bridges",
    ]

    private var theme: InterfaceTheme
    // How large the HUD and the windows are. The map stays at its own size, in the screen's pixels.
    private var scale = InterfaceScale.normal
    private let city = City()
    private let windows = WindowManager()
    private let tools: UIView
    private let overview: UIView
    private let status: UIView
    private let confirm: ConfirmWindow
    private let budget: BudgetWindow
    private let demand: DemandWindow
    private let help: HelpWindow
    private let cityPanel: CityPanelWindow
    private let petition: PetitionWindow
    private let meet: MeetDrawer
    private let milestones: MilestonesDrawer
    private let settingsWindow: SettingsWindow

    private var tool = Tool.residential
    // The landmark the next click on the map puts up, in place of the tool.
    private var placing: Landmark?
    // What the city had earned when the milestones last opened for it.
    private var announced: Set<Landmark>
    private var speed = 1
    private var monthClock: Float = 0
    private var isPainting = false
    private var isLeaving = false
    private var tickerOffset: Float = 0

    init(theme: InterfaceTheme, settings: CitySettings) {
        self.theme = theme
        tools = makeCityView(loadCityScript(named: "tools"), theme: theme)
        // The zones' buttons are circles in the colors the map draws them, which come from the
        // game's tiles rather than the document. The other tools draw as plain buttons.
        tools.drawButton = { [unowned tools] name, bounds, state in
            guard let zone = Tool(rawValue: name), [.residential, .commercial, .industrial].contains(zone) else {
                return false
            }
            let theme = tools.theme
            let center = Vector2(x: bounds.x + (bounds.width / 2), y: bounds.y + (bounds.height / 2))
            let radius = (min(bounds.width, bounds.height) / 2) - 5
            theme.fillRectangle(bounds, state == .pressed ? theme.accent : theme.inputBackground)
            theme.outlineRectangle(bounds, state == .normal ? theme.border : theme.accent)
            if state == .pressed {
                DrawCircleV(center, radius + 2, theme.accentText)
            }
            DrawCircleV(center, radius, zone.tile.color)
            return true
        }
        overview = makeCityView(loadCityScript(named: "overview"), theme: theme)
        status = makeCityView(loadCityScript(named: "status"), theme: theme)
        confirm = ConfirmWindow(theme: theme)
        budget = BudgetWindow(theme: theme, city: city, confirm: confirm)
        demand = DemandWindow(theme: theme)
        help = HelpWindow(theme: theme)
        cityPanel = CityPanelWindow(theme: theme, city: city)
        petition = PetitionWindow(theme: theme)
        meet = MeetDrawer(theme: theme, petition: petition)
        milestones = MilestonesDrawer(theme: theme)
        announced = city.earned
        settingsWindow = SettingsWindow(theme: theme, confirm: confirm, settings: settings)
        choose(.residential)
        setSpeed(1)
    }

    /// What's chosen in the settings, for the main menu and the next city to keep.
    var settings: CitySettings {
        settingsWindow.settings
    }

    /// Runs the demo until the player leaves or the window closes. A `scene` sets up what a
    /// screenshot shows: city, citybudget, cityconfirm, cityordinances, citylevels,
    /// citypetition, citymilestones, cityearned, citymeet, cityadvisors, citysettings, or citylarge.
    func run(scene: String?, screenshot: String?) -> CityDemoEnding {
        SetWindowTitle("Hudini Demo - CityLimits Style")
        setUp(scene: scene)
        defer {
            meet.forgetPortraits()
            petition.unload()
        }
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
        keepWindowsAboveStatusBar()
        // A picture shows a drawer in place, and a player sees it slide.
        windows.drawerSlideTime = scene == nil ? 0.2 : 0
        let width = screen.x
        // Clear of the town, and nearly clear of both drawers.
        let isOutOfTheWay = [nil, "citymilestones", "cityearned", "citymeet", "cityadvisors"].contains(scene)
        cityPanel.open(in: windows, at: isOutOfTheWay ? Vector2(x: 328, y: 478) : Vector2(x: 130, y: 70))
        demand.open(in: windows, at: Vector2(x: width - 216, y: 226))
        help.open(in: windows, at: Vector2(x: width - 336, y: 340))
        switch scene {
        case "citybudget":
            budget.open(in: windows)
        case "cityconfirm":
            budget.open(in: windows)
            confirm.ask("Reset the Budget", "Put taxes back to 7%, and fund roads and parks in full?", in: windows) { _ in }
        case "cityordinances":
            windows.minimize(help.frame)
            cityPanel.showOrdinances(passing: ["curfew", "clinics"])
        case "citylevels":
            windows.minimize(help.frame)
            cityPanel.showOrdinances(passing: ["rationing", "clinics"])
            // Only the front window's list shows, and the lists are otherwise filled on the first frame.
            windows.bringToFront(cityPanel.frame)
            cityPanel.show(city)
            cityPanel.openLevels(of: "clinics")
        case "citypetition":
            windows.minimize(help.frame)
            windows.minimize(demand.frame)
            meet.open(in: windows)
            petition.open(row: 0, in: windows, at: Vector2(x: 300, y: 250))
            petition.ask("planner", in: windows)
        case "citysettings":
            windows.minimize(help.frame)
            settingsWindow.open(in: windows, at: Vector2(x: 380, y: 270))
            settingsWindow.scroll(to: "monthRow")
        case "citylarge":
            windows.minimize(help.frame)
            settingsWindow.open(in: windows, at: Vector2(x: 380, y: 270))
            settingsWindow.pick(textSize: InterfaceScale(1.5))
        case "citymilestones":
            putAwayWindows()
            openMilestones()
        case "cityearned":
            putAwayWindows()
            for x in 27...34 {
                city.apply(.park, x, 26)
            }
            announceEarned()
        case "citymeet", "cityadvisors":
            putAwayWindows()
            meet.open(in: windows)
            meet.showTab(scene == "citymeet" ? "waitingTab" : "advisorsTab")
        case nil:
            putAwayWindows()
        default:
            windows.minimize(help.frame)
        }
    }

    // The windows that wait as icons when a city starts.
    private func putAwayWindows() {
        windows.minimize(demand.frame)
        windows.minimize(help.frame)
    }

    // MARK: Text size

    // Takes the size the player picked, or the largest below it that the screen has room for.
    private func followTextSize() {
        let used = settingsWindow.updateTextSize()
        guard used != scale else {
            return
        }
        scale = used
        theme = cityTheme(theme, at: used)
        for view in [tools, overview, status] {
            show(theme, in: view, at: scale)
        }
        for frame in [confirm.frame, budget.frame, demand.frame, help.frame, cityPanel.frame, petition.frame,
                      petition.opinionFrame, meet.frame, milestones.frame, settingsWindow.frame] {
            show(theme, in: frame, at: scale)
        }
        petition.refit()
    }

    // MARK: Layout

    // Everything here is in the interface's units, apart from the map's tiles.
    private var screen: Vector2 {
        scale.screenSize
    }

    // The left and right of what a drawer and its handle leave of the screen. The tools, the overview, and the icons
    // keep to it, so they move aside as a drawer comes in, and the player can still pick a tool.
    private var clearSides: (left: Float, right: Float) {
        guard let covered = windows.drawerBounds else {
            return (0, screen.x)
        }
        let handle = 20 * windows.drawerProgress
        let isOnLeft = covered.x <= 0
        return isOnLeft ? (covered.x + covered.width + handle, screen.x) : (0, covered.x - handle)
    }

    private var toolsOrigin: Vector2 {
        Vector2(x: clearSides.left + 8, y: 8)
    }

    private var overviewOrigin: Vector2 {
        Vector2(x: clearSides.right - 216, y: 8)
    }

    private var statusOrigin: Vector2 {
        guard let origin = status.panelOrigin(onScreen: screen) else {
            fail("city/status.uix must describe a panel.")
        }
        return origin
    }

    // Windows open and drag above the status bar, so it never hides a title bar. The tool palette
    // and overview sit in corners rather than along an edge, so windows may pass over them.
    private func keepWindowsAboveStatusBar() {
        windows.workArea = Rectangle(x: 0, y: 0, width: screen.x, height: statusOrigin.y)
    }

    private func panelBounds(_ view: UIView, at origin: Vector2) -> Rectangle {
        Rectangle(x: origin.x, y: origin.y, width: view.windowSize.x, height: view.windowSize.y)
    }

    private func isOverHUD(_ point: Vector2) -> Bool {
        CheckCollisionPointRec(point, panelBounds(tools, at: toolsOrigin))
            || CheckCollisionPointRec(point, panelBounds(overview, at: overviewOrigin))
            || point.y >= statusOrigin.y
            || minimizedIcon(at: point) != nil
    }

    // A row along the status bar, and more above it when there isn't room for them all.
    private func iconBounds(_ index: Int) -> Rectangle {
        let step = Vector2(x: Self.iconSize.x + 6, y: Self.iconSize.y + 6)
        let (left, right) = clearSides
        let perRow = max(1, Int((right - left - 8) / step.x))
        return Rectangle(
            x: left + 8 + (Float(index % perRow) * step.x),
            y: statusOrigin.y - (Float((index / perRow) + 1) * step.y),
            width: Self.iconSize.x,
            height: Self.iconSize.y
        )
    }

    private func minimizedIcon(at point: Vector2) -> WindowFrame? {
        windows.minimizedWindows.enumerated().first { CheckCollisionPointRec(point, iconBounds($0.offset)) }?.element
    }

    private func iconTitle(_ frame: WindowFrame) -> String {
        frame === cityPanel.frame ? city.name : frame.title
    }

    // The point is in the screen's pixels, as the map is.
    private func tile(at point: Vector2) -> (x: Int, y: Int)? {
        let (x, y) = (Int(point.x / Self.tileSize), Int(point.y / Self.tileSize))
        guard point.x >= 0, point.y >= 0, x < City.width, y < City.height, point.y < statusOrigin.y * scale.factor else {
            return nil
        }
        return (x, y)
    }

    // MARK: Input and simulation

    private func update() {
        followTextSize()
        scale.apply {
            updateInterfaceAndCity()
        }
    }

    private func updateInterfaceAndCity() {
        // The status bar is a panel along the bottom, stretched to the screen's width.
        status.setWindowSize(Vector2(x: screen.x, y: status.windowSize.y))
        keepWindowsAboveStatusBar()
        let pointer = scale.pointer
        let mapPointer = GetMousePosition()
        let isPressed = IsMouseButtonPressed(.left)
        let wasTyping = cityPanel.isTyping || settingsWindow.isTyping
        let isOverWindow = windows.contains(pointer)
        // Looked up before the windows change, since a restored window's icon is gone by the time the
        // map asks whether the press was on one.
        let pressedIcon = isPressed ? minimizedIcon(at: pointer) : nil

        // Windows sit above the HUD, so they take the pointer first. Their handlers do the work.
        windows.update()

        // The HUD and the map wait while a modal window is open, or while the pointer is over a window.
        let hudTakesInput = !windows.hasModal && !isOverWindow
        if hudTakesInput {
            updateHUD()
            if let pressedIcon {
                windows.restore(pressedIcon)
            }
        }
        if isPressed, hudTakesInput, pressedIcon == nil, !isOverHUD(pointer), let square = tile(at: mapPointer) {
            if let placing {
                // One click, one landmark. The tool from before comes back once it's up.
                if city.build(placing, square.x, square.y) {
                    choose(tool)
                }
            } else {
                isPainting = true
            }
        }
        if !IsMouseButtonDown(.left) {
            isPainting = false
        }
        if isPainting, let square = tile(at: mapPointer) {
            city.apply(tool, square.x, square.y)
        }

        // The Escape that closes an open list or answers a window isn't also asking to leave.
        if IsKeyPressed(.escape), !windows.hasModal, !windows.tookInput, !wasTyping {
            putAwayOrLeave()
        }

        // Every modal window pauses the city, as in CityLimits.
        let settings = settingsWindow.settings
        let monthLength: Float? = windows.hasModal ? nil : [nil, settings.monthLength, settings.monthLength / 3][speed]
        if let monthLength {
            monthClock += GetFrameTime()
            while monthClock >= monthLength {
                monthClock -= monthLength
                city.advanceMonth()
            }
            tickerOffset += GetFrameTime() * settings.newsSpeed.pixelsPerSecond
        }
        showCity()
    }

    // Escape puts away what's open first. A drawer hears of it itself only while it has the keyboard, which a window
    // in front keeps from it, so the demo closes it then.
    private func putAwayOrLeave() {
        if windows.closeDrawer() {
            return
        }
        if placing != nil {
            choose(tool)
        } else {
            leave()
        }
    }

    private func openMilestones(news: Landmark? = nil) {
        milestones.show(city)
        milestones.open(in: windows, news: news) { [unowned self] landmark in
            place(landmark)
        }
    }

    // Opens the milestones when something is earned, once the player isn't in the middle of something else.
    private func announceEarned() {
        guard city.earned != announced, !isPainting, !windows.hasModal, windows.drawer == nil else {
            return
        }
        let news = Landmark.allCases.first { city.earned.contains($0) && !announced.contains($0) }
        announced = city.earned
        openMilestones(news: news)
    }

    // Asks first, unless the player chose not to be.
    private func leave() {
        guard settingsWindow.settings.asksBeforeLeaving else {
            isLeaving = true
            return
        }
        confirm.ask("Leave the City", "Go back to the main menu? The city isn't saved.", in: windows) { [unowned self] isYes in
            isLeaving = isYes
        }
    }

    private func updateHUD() {
        for case let .pressed(control: name) in tools.update(at: toolsOrigin) {
            if let chosen = Tool(rawValue: name) {
                choose(chosen)
                windows.closeDrawer()
            }
        }
        for case let .pressed(control: name) in overview.update(at: overviewOrigin) {
            switch name {
            case "openCity": cityPanel.open(in: windows)
            case "openDemand": demand.open(in: windows)
            case "openHelp": help.open(in: windows)
            // Pressed again, it puts its drawer away.
            case "openMilestones" where windows.drawer === milestones.frame: windows.closeDrawer()
            case "openMeet" where windows.drawer === meet.frame: windows.closeDrawer()
            case "openMilestones": openMilestones()
            case "openMeet": meet.open(in: windows)
            case "openSettings": settingsWindow.open(in: windows)
            default: break
            }
        }
        for case let .pressed(control: name) in status.update(at: statusOrigin) {
            switch name {
            case "pause": setSpeed(0)
            case "normal": setSpeed(1)
            case "fast": setSpeed(2)
            case "funds": budget.open(in: windows)
            default: break
            }
        }
    }

    private func choose(_ chosen: Tool) {
        tool = chosen
        placing = nil
        for each in Tool.allCases {
            tools.setSelected(each == chosen, named: each.rawValue)
        }
        tools.setText(chosen.label, named: "toolName")
        tools.setText("$\(chosen.cost) a tile", named: "toolCost")
    }

    // The drawer makes room for the map, and the next click there builds the landmark.
    private func place(_ landmark: Landmark) {
        placing = landmark
        for each in Tool.allCases {
            tools.setSelected(false, named: each.rawValue)
        }
        tools.setText(landmark.title, named: "toolName")
        tools.setText("$\(grouped(landmark.cost))", named: "toolCost")
        windows.closeDrawer()
    }

    private func setSpeed(_ chosen: Int) {
        speed = chosen
        for (index, name) in ["pause", "normal", "fast"].enumerated() {
            status.setSelected(index == chosen, named: name)
        }
    }

    private func showCity() {
        status.setText(city.date, named: "date")
        status.setText(city.name, named: "cityName")
        status.setText("$\(grouped(city.funds))", named: "funds")
        status.setText(signed(city.balance), named: "net")
        status.setStyle(city.balance < 0 ? "loss" : "gain", named: "net")
        status.setText("Pop \(grouped(city.population))", named: "population")
        status.setText(windows.hasModal ? "Paused" : ["Paused", "Normal", "Fast"][speed], named: "state")
        demand.show(city)
        cityPanel.show(city)
        meet.show(city)
        milestones.show(city)
        announceEarned()
    }

    // MARK: Drawing

    private func draw() {
        BeginDrawing()
        ClearBackground(Color(r: 12, g: 14, b: 18, a: 255))
        drawMap()
        scale.apply {
            drawInterface()
        }
        EndDrawing()
    }

    private func drawInterface() {
        // HUD panels go under every window.
        for (view, origin) in [(tools, toolsOrigin), (overview, overviewOrigin)] {
            let bounds = panelBounds(view, at: origin)
            theme.fillRectangle(bounds, theme.panel)
            theme.outlineRectangle(bounds, theme.border)
        }
        tools.draw(at: toolsOrigin)
        overview.draw(at: overviewOrigin) { _, bounds in
            drawMinimap(in: bounds)
        }
        status.draw(at: statusOrigin) { _, bounds in
            drawTicker(in: bounds)
        }
        drawMinimizedIcons()

        windows.draw()
        // Resting on a tool names it, since the palette shows no titles.
        tools.drawTooltip(at: toolsOrigin)
        windows.drawTooltip()
    }

    private func drawMap() {
        let settings = settingsWindow.settings
        for y in 0..<City.height {
            for x in 0..<City.width {
                let tile = city.tile(x, y)
                let left = Int(Float(x) * Self.tileSize)
                let top = Int(Float(y) * Self.tileSize)
                DrawRectangle(left, top, Int(Self.tileSize), Int(Self.tileSize), tile.color)
                if settings.showsLines, tile.isZone || tile == .road || tile == .park {
                    DrawRectangleLines(left, top, Int(Self.tileSize), Int(Self.tileSize), Color(r: 0, g: 0, b: 0, a: 60))
                }
                if settings.showsLetters, let letter = tile.letter {
                    theme.drawText(letter, x: Int(left) + 5, y: Int(top) + 3, size: 10, color: Color(r: 20, g: 24, b: 30, a: 255))
                }
            }
        }
        let pointer = scale.pointer
        if settings.showsSquare, !windows.hasModal, !windows.contains(pointer), !isOverHUD(pointer),
           let square = tile(at: GetMousePosition()) {
            DrawRectangleLinesEx(
                Rectangle(x: Float(square.x) * Self.tileSize, y: Float(square.y) * Self.tileSize, width: Self.tileSize, height: Self.tileSize),
                2,
                theme.accent
            )
        }
    }

    private func drawMinimap(in bounds: Rectangle) {
        let width = bounds.width / Float(City.width)
        let height = bounds.height / Float(City.height)
        for y in 0..<City.height {
            for x in 0..<City.width {
                DrawRectangleRec(
                    Rectangle(x: bounds.x + (Float(x) * width), y: bounds.y + (Float(y) * height), width: width.rounded(.up), height: height.rounded(.up)),
                    city.tile(x, y).color
                )
            }
        }
        theme.outlineRectangle(bounds, theme.border)
    }

    private func drawTicker(in bounds: Rectangle) {
        let settings = settingsWindow.settings
        guard settings.showsNews else {
            return
        }
        let own = settings.headline.trimmingCharacters(in: .whitespaces)
        let headlines = own.isEmpty ? Self.headlines : [own] + Self.headlines
        let text = headlines.joined(separator: "   *   ") + "   *   "
        let size = theme.textSizes.body
        let width = Float(max(1, theme.textWidth(of: text, size: size)))
        let start = bounds.x - tickerOffset.truncatingRemainder(dividingBy: width)
        // raylib clips to the screen's pixels, whatever the scale.
        let room = scale.pixels(under: bounds)
        BeginScissorMode(Int(room.x), Int(room.y), Int(room.width), Int(room.height))
        var x = start
        while x < bounds.x + bounds.width {
            theme.drawText(text, x: Int(x), y: Int(bounds.y) + 1, size: size, color: theme.secondaryText)
            x += width
        }
        EndScissorMode()
    }

    // Minimized windows wait as icons above the status bar, as The Sims Online kept its minimized
    // message windows at the screen's edge. A click restores one.
    private func drawMinimizedIcons() {
        let pointer = scale.pointer
        for (index, frame) in windows.minimizedWindows.enumerated() {
            let bounds = iconBounds(index)
            let isHovered = CheckCollisionPointRec(pointer, bounds)
            theme.fillRectangle(bounds, isHovered ? theme.selectedItem : theme.titleBar)
            theme.outlineRectangle(bounds, theme.border)
            theme.drawText(
                iconTitle(frame),
                x: Int(bounds.x) + 8,
                y: Int(bounds.y + ((bounds.height - Float(theme.textSizes.body)) / 2)),
                size: theme.textSizes.body,
                color: isHovered ? theme.accent : theme.text
            )
        }
    }
}
