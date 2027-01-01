// The departure board's trains and its rules for them, which know nothing about Hudini.

/// Which way a train goes out of Bridgeport, and the line it's on.
enum RailLine: String, CaseIterable {
    case north, east, south, west

    var title: String {
        rawValue.capitalized
    }
}

/// A town a train stops at, and how many minutes it is from Bridgeport.
struct TrainStop: Equatable {
    let town: String
    let minutes: Int
}

/// A train on its way out of Bridgeport. Times are in minutes since midnight.
struct Train: Equatable {
    /// How many minutes one hold adds, and the most they add up to.
    static let hold = 5
    static let longestHold = 30

    let number: Int
    let name: String
    let line: RailLine
    let platform: Int
    /// When the timetable says it leaves.
    let due: Int
    /// Where it stops, its last one included.
    let stops: [TrainStop]
    /// How late it is, its holds included.
    var late = 0
    /// How long it has been held.
    var held = 0

    /// When it really leaves.
    var leaves: Int {
        due + late
    }

    var destination: String {
        stops.last?.town ?? "Bridgeport"
    }

    /// What it's called on the board, such as "31 Lakelander".
    var title: String {
        "\(number) \(name)"
    }
}

/// What the board says about a train.
enum TrainStatus: Equatable {
    case onTime
    case late(Int)
    case boarding
    case lastCall
}

/// The day's trains, and the time at the station.
struct Timetable {
    static let minutesInADay = 24 * 60

    /// The time, in minutes since midnight.
    private(set) var now: Int
    /// The trains still to leave today, in the order they leave.
    private(set) var trains: [Train]

    /// Starts the day at a time, without the trains that have already left.
    init(now: Int) {
        self.now = now
        trains = Self.day.filter { $0.leaves >= now }
        sort()
    }

    /// What one minute brought.
    struct Minute: Equatable {
        /// The trains that left.
        var left: [Train] = []
        /// The trains that began to board.
        var boarding: [Train] = []
    }

    /// Moves the clock on a minute. Midnight brings the next day's trains.
    mutating func advance() -> Minute {
        now += 1
        if now == Self.minutesInADay {
            self = Timetable(now: 0)
        }
        let minute = Minute(
            left: trains.filter { $0.leaves < now },
            boarding: trains.filter { $0.leaves - now == Self.boardingTime }
        )
        trains.removeAll { $0.leaves < now }
        return minute
    }

    /// Keeps a train at its platform for longer, and returns it, or `nil` when it can't wait.
    mutating func hold(_ number: Int) -> Train? {
        guard let index = trains.firstIndex(where: { $0.number == number }), canHold(trains[index]) else {
            return nil
        }
        trains[index].held += Train.hold
        trains[index].late += Train.hold
        let train = trains[index]
        sort()
        return train
    }

    /// Whether a train can wait: not once its doors are closing, and not forever.
    func canHold(_ train: Train) -> Bool {
        train.held < Train.longestHold && status(of: train) != .lastCall
    }

    /// The trains still to leave, with those in `order` where it has them and any others after.
    ///
    /// - Parameter order: The numbers of trains, some of which may have left.
    func trains(inOrder order: [Int]) -> [Train] {
        let places = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return trains.filter { places[$0.number] != nil }.sorted { places[$0.number, default: 0] < places[$1.number, default: 0] }
            + trains.filter { places[$0.number] == nil }
    }

    func status(of train: Train) -> TrainStatus {
        switch train.leaves - now {
        case ...1: .lastCall
        case ...Self.boardingTime: .boarding
        default: train.late > 0 ? .late(train.late) : .onTime
        }
    }

    /// The first train of a day, for when today's are gone.
    static var firstTrain: Train? {
        day.min { $0.leaves < $1.leaves }
    }

    // How long before it leaves a train begins to board.
    private static let boardingTime = 5

    // Two that leave together keep one order, so they don't trade places.
    private mutating func sort() {
        trains.sort { ($0.leaves, $0.number) < ($1.leaves, $1.number) }
    }

    // A train that runs all day, every two hours.
    private struct Service {
        let name: String
        let line: RailLine
        let platform: Int
        /// Minutes since midnight, for its first run.
        let first: Int
        let stops: [TrainStop]
    }

    private static let runs = 9
    private static let timeBetweenRuns = 120

    // The towns are CityLimits', with its four neighbours first on each line.
    private static let services = [
        Service(name: "Lakelander", line: .north, platform: 2, first: 314, stops: [
            TrainStop(town: "Clearwater", minutes: 9), TrainStop(town: "Lakemont", minutes: 24), TrainStop(town: "Northgate", minutes: 51),
        ]),
        Service(name: "Millbury Local", line: .east, platform: 1, first: 320, stops: [
            TrainStop(town: "Millbury", minutes: 8),
        ]),
        Service(name: "Hilltopper", line: .west, platform: 3, first: 325, stops: [
            TrainStop(town: "Brookfield", minutes: 12), TrainStop(town: "Hillcrest", minutes: 27), TrainStop(town: "Stonebridge", minutes: 44),
        ]),
        Service(name: "Fairhaven Local", line: .south, platform: 4, first: 340, stops: [
            TrainStop(town: "Fairhaven", minutes: 11),
        ]),
        Service(name: "Kingsport Mail", line: .east, platform: 1, first: 352, stops: [
            TrainStop(town: "Millbury", minutes: 8), TrainStop(town: "Ashford", minutes: 25), TrainStop(town: "Kingsport", minutes: 47),
        ]),
        Service(name: "Clearwater Local", line: .north, platform: 2, first: 365, stops: [
            TrainStop(town: "Clearwater", minutes: 9),
        ]),
        Service(name: "Southern Arrow", line: .south, platform: 4, first: 378, stops: [
            TrainStop(town: "Fairhaven", minutes: 11), TrainStop(town: "Riverton", minutes: 28), TrainStop(town: "Southvale", minutes: 49),
        ]),
        Service(name: "Brookfield Local", line: .west, platform: 3, first: 384, stops: [
            TrainStop(town: "Brookfield", minutes: 12),
        ]),
    ]

    // How late each train of a run is. Each run starts at another place in it, so it isn't always the same ones.
    private static let delays = [0, 0, 10, 0, 0, 5, 0, 0]

    // A day's trains. The first digit of a number is the run, and the second the service.
    private static let day: [Train] = (0..<runs).flatMap { run in
        services.enumerated().map { index, service in
            Train(
                number: ((run + 1) * 10) + index + 1,
                name: service.name,
                line: service.line,
                platform: service.platform,
                due: service.first + (run * timeBetweenRuns),
                stops: service.stops,
                late: delays[(index + (run * 3) + 2) % delays.count]
            )
        }
    }
}

/// Writes minutes since midnight as a time, such as 09:14.
func clockTime(_ minutes: Int) -> String {
    func twoDigits(_ number: Int) -> String {
        number < 10 ? "0\(number)" : "\(number)"
    }
    return "\(twoDigits(minutes / 60 % 24)):\(twoDigits(minutes % 60))"
}
