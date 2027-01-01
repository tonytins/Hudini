// The departure board demo: you're the stationmaster at Bridgeport, CityLimits' city.
//
// - The board is scenes all the way down. board.uix is a <Shell> that places next.uix once, for the train at the top,
//   and train.uix for each train after it. Both have rows of their own, for where a train stops.
// - A row is a train, by its number. Hold one and its row moves down the board; when it leaves, its row goes. It waits
//   until its new time is no longer lit, so pressing Hold again doesn't hold another train that took its place.
// - Each time something changes, showBoard() gives the board every row it should have. Nothing here adds, moves, or
//   removes one.
// - The trains, and what can be done with them, are in Timetable.swift, which knows nothing about Hudini.
//
// Scenes for screenshots: station (the morning), stationboarding (a train at last call, one held, and one chosen), and
// stationnight (after the last train).

import Foundation
import Hudini
import Raylib

/// The departure board and its loop.
final class DepartureBoard {
    static let scenes = ["station", "stationboarding", "stationnight"]

    /// How fast the station's clock goes.
    private enum Speed: String, CaseIterable {
        case pause, run, faster

        /// How many seconds one of its minutes takes, or `nil` while it's stopped.
        var secondsAMinute: Double? {
            switch self {
            case .pause: nil
            case .run: 4
            case .faster: 1
            }
        }
    }

    // How many trains the board lists after the one at the top, which fill the demo's window, and how long a new time
    // stays lit.
    private static let listed = 7
    private static let litTime = 3.0

    private let windows = WindowManager()
    private let board: WindowFrame
    private let view: UIView

    private var timetable: Timetable
    private var speed = Speed.run
    private var untilMinute: Double
    /// The number of the train the player chose, which stays at the top until it leaves.
    private var chosen: Int?
    /// When each time that just changed stops being lit, by its train's number.
    private var litUntil: [Int: Double] = [:]
    /// The trains in the order they're shown, the one that's next first.
    private var shown: [Train] = []
    private var isLeaving = false

    init() {
        let look = Self.loadLook()
        let theme = InterfaceTheme.standard.withAppearance(look, mode: .dark, loadFont: loadAppearanceFont)
        view = UIView(script: Self.loadBoard(look: look), theme: theme, loadFont: loadAppearanceFont)
        board = WindowFrame(view: view)
        timetable = Timetable(now: 8 * 60 + 50)
        untilMinute = speed.secondsAMinute ?? 0
        say("Welcome to Bridgeport. Choose a train to see its stops, and hold it if somebody's running.")
        // A row's button is under its words, so the view draws nothing for it but where the player is.
        view.drawButton = { [unowned self] name, bounds, state in
            guard name.hasSuffix("/open") else {
                return false
            }
            if view.focusedControl == name {
                view.theme.outlineRectangle(bounds, view.theme.accent, thickness: 2)
            } else if state == .hovered || state == .pressed {
                view.theme.outlineRectangle(bounds, view.theme.border, thickness: 2)
            }
            return true
        }
        board.drawRegion = { [unowned self] name, bounds in
            drawMark(name, in: bounds)
        }
    }

    /// Runs the board until the player leaves or the window closes.
    ///
    /// - Parameters:
    ///   - scene: What a screenshot shows, one of ``scenes``.
    ///   - screenshot: Where to save the screen, which then ends the demo.
    /// - Returns: Whether to go back to the demo menu, rather than quit.
    func run(scene: String?, screenshot: String?) -> Bool {
        SetWindowTitle("Hudini Demo - Departure Board")
        windows.showShell(board) { [unowned self] event in
            handle(event)
        }
        setUp(scene: scene)
        showBoard()
        var frameCount = 0
        while !WindowShouldClose() {
            windows.update()
            followTheClock()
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
        switch scene {
        case "stationboarding":
            timetable = Timetable(now: 9 * 60 + 13)
            chosen = 37
            hold(33)
        case "stationnight":
            timetable = Timetable(now: 23 * 60 + 12)
            say("98 Brookfield Local has left for Brookfield.")
        default:
            break
        }
    }

    // MARK: What the player does

    private func handle(_ event: WindowFrame.Event) {
        guard case let .view(.pressed(control: name)) = event else {
            return
        }
        // Such as next/hold, or trains/33/open for a row.
        let parts = name.split(separator: "/").map(String.init)
        switch (parts.first, parts.last) {
        case ("leave", _):
            isLeaving = true
        case ("next", "back"):
            choose(nil)
        case ("next", "hold"):
            if let train = trainAtTheTop {
                hold(train.number)
            }
        case ("trains", "open"):
            choose(Int(parts[1]))
        case ("trains", "hold"):
            if let number = Int(parts[1]) {
                hold(number)
            }
        default:
            if let chosenSpeed = Speed(rawValue: name) {
                speed = chosenSpeed
                untilMinute = speed.secondsAMinute ?? 0
                showBoard()
            }
        }
    }

    private func choose(_ number: Int?) {
        chosen = number
        showBoard()
        // What was pressed is gone, so someone using the keyboard goes on from the train at the top.
        if !IsMouseButtonDown(.left), !IsMouseButtonReleased(.left) {
            view.focus(named: "next")
        }
    }

    private func hold(_ number: Int) {
        guard let train = timetable.hold(number) else {
            return
        }
        litUntil[number] = GetTime() + Self.litTime
        say("\(train.title) to \(train.destination) is held, and now leaves at \(clockTime(train.leaves)).")
        showBoard()
    }

    // MARK: The clock

    private func followTheClock() {
        let time = GetTime()
        let lit = litUntil.filter { $0.value > time }
        if lit.count != litUntil.count {
            litUntil = lit
            showBoard()
        }
        guard let seconds = speed.secondsAMinute else {
            return
        }
        untilMinute -= Double(GetFrameTime())
        guard untilMinute <= 0 else {
            return
        }
        untilMinute = seconds
        announce(timetable.advance())
        showBoard()
    }

    private func announce(_ minute: Timetable.Minute) {
        if let train = minute.left.last {
            say("\(train.title) has left for \(train.destination).")
        }
        // Said last, so it's what stays: there's still time to catch these.
        if minute.boarding.count == 1, let train = minute.boarding.first {
            let towns = train.stops.map(\.town)
            let calls = towns.count > 1 ? ", calling at \(Self.list(towns))" : ""
            say("Attention please. \(train.title) to \(train.destination) is boarding on platform \(train.platform)\(calls).")
        } else if !minute.boarding.isEmpty {
            let trains = minute.boarding.map { "\($0.title) on platform \($0.platform)" }
            say("Attention please. Now boarding: \(Self.list(trains)).")
        }
    }

    private func say(_ message: String) {
        view.setText(message, named: "message")
    }

    // Such as "Millbury, Ashford, and Kingsport".
    private static func list(_ items: [String]) -> String {
        guard items.count > 2, let last = items.last else {
            return items.joined(separator: " and ")
        }
        return "\(items.dropLast().joined(separator: ", ")), and \(last)"
    }

    // MARK: The board

    private var trainAtTheTop: Train? {
        shown.first { $0.number == chosen } ?? shown.first
    }

    // Shows the timetable as it is now. A row stays the same one as long as its train is listed, wherever it goes.
    private func showBoard() {
        // They keep their places while a time is lit.
        shown = litUntil.isEmpty ? timetable.trains : timetable.trains(inOrder: shown.map(\.number))
        view.setText(clockTime(timetable.now), named: "clock")
        for choice in Speed.allCases {
            view.setSelected(choice == speed, named: choice.rawValue)
        }

        let top = trainAtTheTop
        view.setHidden(top == nil, named: "next")
        view.setHidden(top != nil, named: "noTrains")
        view.setHidden(top != nil, named: "firstTrain")
        if let top {
            for (property, value) in topValues(for: top) {
                check(view.setProperty(property, of: "next", to: value), "next.uix refused '\(property)'")
            }
        } else if let first = Timetable.firstTrain {
            view.setText(
                "The first tomorrow is the \(clockTime(first.leaves)) to \(first.destination), from platform \(first.platform).",
                named: "firstTrain"
            )
        }

        let rows = shown.filter { $0.number != top?.number }.prefix(Self.listed).enumerated().map { index, train in
            row(for: train, at: index)
        }
        check(view.setRows(rows, of: "trains"), "train.uix refused its rows")
    }

    private func topValues(for train: Train) -> [String: PropertyValue] {
        let isNext = train.number == shown.first?.number
        let wait = train.leaves - timetable.now
        let isBoarding = isBoarding(train)
        let route = [TrainStop(town: "Bridgeport", minutes: 0)] + train.stops
        return [
            "lineStyle": .text(train.line.rawValue),
            "line": .text("\(train.line.title) Line"),
            "kind": .text(isNext ? "Next train" : "The train you chose"),
            "time": .text(clockTime(train.leaves)),
            "to": .text(train.destination),
            "train": .text(train.title),
            "platform": .text("\(train.platform)"),
            "isBoarding": .flag(isBoarding),
            "status": .text(words(for: timetable.status(of: train))),
            "statusStyle": .text(isBoarding ? "bigStatusLit" : "bigStatus"),
            "wait": .text(wait > 0 ? "Leaves in \(wait) min" : "Leaving now"),
            "hold": .text(holdWords(for: train)),
            "canHold": .flag(timetable.canHold(train)),
            "isChosen": .flag(!isNext),
            "stops": .rows(route.map { stop in
                SceneRow(name: stop.town, values: [
                    "town": .text(stop.town), "time": .text(clockTime(train.leaves + stop.minutes)),
                ])
            }),
        ]
    }

    private func row(for train: Train, at index: Int) -> SceneRow {
        let isLit = litUntil[train.number] != nil
        let isBoarding = isBoarding(train)
        let status = timetable.status(of: train)
        let statusStyle = isBoarding ? "strongLit" : status == .onTime ? "plain" : "strong"
        let isDirect = train.stops.count == 1
        let calls = train.stops.map { stop in
            (town: stop.town, words: "\(stop.town) \(clockTime(train.leaves + stop.minutes))")
        }
        return SceneRow(name: "\(train.number)", values: [
            "ground": .text(index.isMultiple(of: 2) ? "sky" : "blue"),
            "time": .text(clockTime(train.leaves)),
            "timeStyle": .text(isLit ? "timeLit" : "time"),
            "timeGround": .text(isLit ? "lit" : "clear"),
            "was": .text(train.late > 0 ? "was \(clockTime(train.due))" : ""),
            "wasStyle": .text(isLit ? "smallLit" : "small"),
            "line": .text(train.line.title),
            "lineStyle": .text(train.line.rawValue),
            "to": .text(train.destination),
            "direct": .text(isDirect ? "Direct, arrives \(clockTime(train.leaves + train.stops[0].minutes))" : ""),
            "calls": .rows(isDirect ? [] : calls.map { SceneRow(name: $0.town, values: ["words": .text($0.words)]) }),
            "train": .text(train.title),
            "platform": .text("\(train.platform)"),
            "isBoarding": .flag(isBoarding),
            "status": .text(words(for: status)),
            "statusStyle": .text(statusStyle),
            "hold": .text(holdWords(for: train)),
            "canHold": .flag(timetable.canHold(train)),
        ])
    }

    private func isBoarding(_ train: Train) -> Bool {
        let status = timetable.status(of: train)
        return status == .boarding || status == .lastCall
    }

    private func words(for status: TrainStatus) -> String {
        switch status {
        case .onTime: "On time"
        case let .late(minutes): "\(minutes) min late"
        case .boarding: "Boarding"
        case .lastCall: "Last call"
        }
    }

    // What the button says, which is why it can't be pressed when it can't.
    private func holdWords(for train: Train) -> String {
        if timetable.canHold(train) {
            return "Hold \(Train.hold) min"
        }
        return train.held >= Train.longestHold ? "Held \(train.held) min" : "Too late"
    }

    // The documents are the demo's own, so one that doesn't take a value is a mistake to fix.
    private func check(_ isTaken: Bool, _ problem: String) {
        if !isTaken {
            log("station/\(problem)")
        }
    }

    // MARK: Drawing

    private func draw() {
        BeginDrawing()
        ClearBackground(view.theme.panel)
        windows.draw()
        windows.drawTooltip()
        EndDrawing()
    }

    // A stop on the route: a dot in the line's color, and the line on to the next stop.
    private func drawMark(_ name: String, in bounds: Rectangle) {
        guard let train = trainAtTheTop else {
            return
        }
        let color = Self.color(of: train.line)
        let radius = bounds.height / 2
        let center = Vector2(x: bounds.x + radius, y: bounds.y + radius)
        if name != "next/stops/\(train.destination)/mark" {
            // Up to the middle of the next stop's dot, which is drawn over its end.
            DrawRectangleRec(Rectangle(x: center.x, y: center.y - 4, width: bounds.width, height: 8), color)
        }
        DrawCircleV(center, radius, color)
        DrawCircleV(center, radius - 4, .white)
    }

    // The same colors as the lines' styles in appearance.xml.
    private static func color(of line: RailLine) -> Color {
        switch line {
        case .north: Color(r: 132, g: 32, b: 166, a: 255)
        case .east: Color(r: 176, g: 79, b: 0, a: 255)
        case .south: Color(r: 10, g: 115, b: 56, a: 255)
        case .west: Color(r: 194, g: 22, b: 30, a: 255)
        }
    }

    // MARK: Files

    private static func url(_ name: String, _ kind: String) -> URL {
        guard let url = Bundle.module.url(forResource: name, withExtension: kind, subdirectory: "station") else {
            fail("The demo's station/\(name).\(kind) is missing.")
        }
        return url
    }

    private static func loadLook() -> Appearance {
        do {
            return try Appearance(contentsOf: url("appearance", "xml"))
        } catch {
            fail("Unable to load station/appearance.xml: \(error.localizedDescription)")
        }
    }

    private static func loadBoard(look: Appearance) -> UIScript {
        do {
            let script = try UIScript(contentsOf: url("board", "uix"), appearance: look)
            logProblems(in: script, file: "station/board.uix")
            return script
        } catch {
            fail("Unable to load station/board.uix: \(error.localizedDescription)")
        }
    }
}
