// The departure board's rules, which need no window.

@testable import hudini_demo
import Testing

@Test func trainsLeaveInOrderUntilTheLast() throws {
    var timetable = Timetable(now: 0)
    let all = timetable.trains
    #expect(all.count == 72)
    #expect(Set(all.map(\.number)).count == all.count)
    #expect(all.first == Timetable.firstTrain)

    var left: [Train] = []
    while timetable.now < Timetable.minutesInADay - 1 {
        left += timetable.advance().left
    }
    #expect(left == all)
    #expect(timetable.trains.isEmpty)
}

@Test func midnightBringsTheNextDay() {
    var timetable = Timetable(now: Timetable.minutesInADay - 1)
    #expect(timetable.trains.isEmpty)
    let midnight = timetable.advance()
    #expect(midnight == Timetable.Minute())
    #expect(timetable.now == 0)
    #expect(timetable.trains == Timetable(now: 0).trains)
}

@Test func aHeldTrainLetsOthersGoFirst() throws {
    var timetable = Timetable(now: 530)
    let first = try #require(timetable.trains.first)
    let second = timetable.trains[1]
    #expect(timetable.status(of: first) == .onTime)
    _ = timetable.hold(first.number)
    let secondHold = timetable.hold(first.number)
    let held = try #require(secondHold)
    #expect(held.leaves == first.leaves + 10)
    #expect(timetable.status(of: held) == .late(10))
    #expect(timetable.trains.first == second)
}

@Test func aTrainIsHeldForHalfAnHourAtMost() {
    var timetable = Timetable(now: 530)
    // Already late, which doesn't count toward what it's held.
    let late = timetable.trains.first { $0.late > 0 }
    let number = late?.number ?? 0
    var holds = 0
    while holds < 100, timetable.hold(number) != nil {
        holds += 1
    }
    #expect(holds == 6)
    let after = timetable.trains.first { $0.number == number }
    #expect(after?.late == (late?.late ?? 0) + Train.longestHold)
    let nobody = timetable.hold(-1)
    #expect(nobody == nil)
}

@Test func aTrainBoardsThenCallsThenLeaves() throws {
    let train = try #require(Timetable(now: 530).trains.first)
    var timetable = Timetable(now: train.leaves - 6)
    #expect(timetable.status(of: train) == .onTime)
    let boarding = timetable.advance().boarding
    #expect(boarding == [train])
    #expect(timetable.status(of: train) == .boarding)
    #expect(timetable.canHold(train))

    for _ in 0..<4 {
        let left = timetable.advance().left
        #expect(!left.contains(train))
    }
    #expect(timetable.status(of: train) == .lastCall)
    let tooLate = timetable.hold(train.number)
    #expect(tooLate == nil)
    // It goes at the end of the minute it's due.
    let whenDue = timetable.advance().left
    #expect(!whenDue.contains(train))
    let after = timetable.advance().left
    #expect(after == [train])
}

@Test func trainsCanKeepTheirPlaces() {
    var timetable = Timetable(now: 530)
    let before = timetable.trains.map(\.number)
    for _ in 0..<3 {
        _ = timetable.hold(before[0])
    }
    #expect(timetable.trains.first?.number == before[1])
    #expect(timetable.trains(inOrder: before).map(\.number) == before)
    // One that left is skipped, and the rest follow in the order they leave.
    #expect(timetable.trains(inOrder: [-1, before[3]]).map(\.number) == [before[3]] + timetable.trains.map(\.number).filter { $0 != before[3] })
}

@Test(arguments: [(0, "00:00"), (554, "09:14"), (1439, "23:59"), (1445, "00:05")])
func timesHaveFourDigits(minutes: Int, time: String) {
    #expect(clockTime(minutes) == time)
}
