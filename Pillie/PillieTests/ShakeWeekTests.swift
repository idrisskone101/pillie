import Foundation
import Testing
@testable import Pillie

/// Board "A3 · Week fills in · the states": each card's week, read from the streak walk.
struct ShakeWeekTests {
    private typealias Mark = ShakeWeek.Mark

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        return calendar
    }()

    /// Tuesday 17 November 2026: the board's week runs Wednesday to Tuesday.
    private static let today = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17))!

    private struct Built {
        let week: ShakeWeek
        var marks: [Mark] { week.days.map(\.mark) }
        var band: [Bool] { week.days.map(\.inStreak) }
    }

    /// `history` is oldest first and ends on today; it starts where the routine began.
    /// `late` and `beforeReset` count days back from today (0 is today).
    private func week(
        _ history: [StreakVerdict],
        late: Set<Int> = [],
        beforeReset: Int? = nil,
        carried: Int = 0,
        restartsToday: Bool = false
    ) -> Built {
        let walk = history.reversed().enumerated().map { offset, verdict in
            StreakWalkDay(
                date: Self.calendar.date(byAdding: .day, value: -offset, to: Self.today)!,
                verdict: verdict,
                isBeforeReset: beforeReset.map { offset >= $0 } ?? false
            )
        }
        let lateDates = Set(late.map { Self.calendar.date(byAdding: .day, value: -$0, to: Self.today)! })
        return Built(week: ShakeWeek(
            walk: walk,
            today: Self.today,
            streak: restartsToday ? 1 : StreakWalk.streak(of: walk, carried: carried),
            carried: carried,
            restartsToday: restartsToday,
            isLate: { lateDates.contains($0) },
            calendar: Self.calendar
        ))
    }

    private let taken = StreakVerdict.counts
    private let rest = StreakVerdict.neutral
    private let missed = StreakVerdict.missed

    @Test func `1 A full week: six checks and today, all in the band`() {
        let built = week([missed] + Array(repeating: taken, count: 7))
        #expect(built.week.streak == 7)
        #expect(built.marks == [.taken, .taken, .taken, .taken, .taken, .taken, .today])
        #expect(built.band == Array(repeating: true, count: 7))
        #expect(built.week.heading == ShakeHeadline(key: "shake.streak.days_in_a_row", number: 7))
    }

    @Test func `2 A missed day this week: the band holds only the run after it`() {
        let built = week([taken, taken, taken, missed, taken, taken, taken])
        #expect(built.week.streak == 3)
        #expect(built.marks == [.taken, .taken, .taken, .missed, .taken, .taken, .today])
        #expect(built.band == [false, false, false, false, true, true, true])
        #expect(built.week.heading == ShakeHeadline(key: "shake.streak.days_in_a_row", number: 3))
    }

    @Test func `3 Missed yesterday: today starts over on Day 1`() {
        let built = week([taken, taken, taken, taken, taken, missed, taken])
        #expect(built.week.streak == 1)
        #expect(built.marks == [.taken, .taken, .taken, .taken, .taken, .missed, .today])
        #expect(built.band == [false, false, false, false, false, false, true])
        #expect(built.week.heading == ShakeHeadline(key: "shake.streak.day_one"))
    }

    @Test func `4 Break days this week sit in the band and add nothing`() {
        let earlier = [missed] + Array(repeating: taken, count: 15)
        let built = week(earlier + [taken, taken, rest, rest, rest, rest, taken])
        #expect(built.week.streak == 18)
        #expect(built.marks == [.taken, .taken, .rest, .rest, .rest, .rest, .today])
        #expect(built.band == Array(repeating: true, count: 7))
    }

    @Test func `5 A skipped day is a dash inside the band`() {
        let built = week([missed, taken, taken, taken] + [taken, taken, taken, taken, rest, taken, taken])
        #expect(built.week.streak == 9)
        #expect(built.marks == [.taken, .taken, .taken, .taken, .rest, .taken, .today])
        #expect(built.band == Array(repeating: true, count: 7))
        #expect(built.week.heading == ShakeHeadline(key: "shake.streak.days_in_a_row", number: 9))
    }

    @Test func `6 A late check-in still counts, with an amber check`() {
        let built = week([missed] + Array(repeating: taken, count: 7), late: [3])
        #expect(built.week.streak == 7)
        #expect(built.marks == [.taken, .taken, .taken, .takenLate, .taken, .taken, .today])
        #expect(built.band == Array(repeating: true, count: 7))
    }

    @Test func `7 New to Pillie: days before the first check-in are dots`() {
        let built = week([taken, taken, taken])
        #expect(built.week.streak == 3)
        #expect(built.marks == [.noRecord, .noRecord, .noRecord, .noRecord, .taken, .taken, .today])
        #expect(built.band == [false, false, false, false, true, true, true])
    }

    @Test func `A watering can's covered day draws as missed but keeps the band open`() {
        let built = week([taken, taken, taken, .covered, taken, taken, taken])
        #expect(built.week.streak == 6)
        #expect(built.marks == [.taken, .taken, .taken, .missed, .taken, .taken, .today])
        #expect(built.band == Array(repeating: true, count: 7))
    }

    @Test func `8 A break after a miss stays outside the band`() {
        let built = week([taken, missed, rest, rest, rest, taken, taken])
        #expect(built.week.streak == 2)
        #expect(built.marks == [.taken, .missed, .rest, .rest, .rest, .taken, .today])
        #expect(built.band == [false, false, false, false, false, true, true])
        #expect(built.week.heading == ShakeHeadline(key: "shake.streak.days_in_a_row", number: 2))
    }

    @Test func `A late log of a missed task starts over on today alone`() {
        let built = week([taken, taken, taken, missed, rest, rest, rest], restartsToday: true)
        #expect(built.week.streak == 1)
        #expect(built.marks == [.taken, .taken, .taken, .missed, .rest, .rest, .today])
        #expect(built.band == [false, false, false, false, false, false, true])
        #expect(built.week.heading == ShakeHeadline(key: "shake.streak.day_one"))
    }

    @Test func `A day before Pillie tracked the pack is a dot that ends the run`() {
        let built = week([taken, .unrecorded, taken, taken, taken, taken, taken])
        #expect(built.week.streak == 5)
        #expect(built.marks == [.taken, .noRecord, .taken, .taken, .taken, .taken, .today])
        #expect(built.band == [false, false, true, true, true, true, true])
    }

    @Test func `A reset with nothing carried shows the days before it as dots`() {
        let built = week(Array(repeating: taken, count: 7), beforeReset: 2)
        #expect(built.week.streak == 2)
        #expect(built.marks == [.noRecord, .noRecord, .noRecord, .noRecord, .noRecord, .taken, .today])
        #expect(built.band == [false, false, false, false, false, true, true])
    }

    @Test func `A run carried over a reset stays in the band`() {
        let built = week([missed] + Array(repeating: taken, count: 7), beforeReset: 2, carried: 6)
        #expect(built.week.streak == 8)
        #expect(built.marks == [.taken, .taken, .taken, .taken, .taken, .taken, .today])
        #expect(built.band == Array(repeating: true, count: 7))
    }

    @Test func `A sugar pill with no streak to keep reads Done with no band`() {
        let built = week([taken, taken, missed, rest, rest, rest, rest])
        #expect(built.week.streak == 0)
        #expect(built.marks == [.taken, .taken, .missed, .rest, .rest, .rest, .today])
        #expect(built.band == Array(repeating: false, count: 7))
        #expect(built.week.heading == ShakeHeadline(key: "global.action.done"))
    }

    @Test func `A sugar pill inside a run sits in the band`() {
        let built = week([taken, taken, taken, taken, taken, taken, rest])
        #expect(built.week.streak == 6)
        #expect(built.band == Array(repeating: true, count: 7))
    }

    @Test func `The week is the seven calendar days ending today, oldest first`() {
        let built = week([taken])
        #expect(built.week.days.count == 7)
        #expect(built.week.days.first?.date == Self.calendar.date(byAdding: .day, value: -6, to: Self.today))
        #expect(built.week.days.last?.date == Self.today)
    }

    @Test func `The walk adds the carried run only past a reset or the routine's start`() {
        let day = { (verdict: StreakVerdict, beforeReset: Bool) in
            StreakWalkDay(date: Self.today, verdict: verdict, isBeforeReset: beforeReset)
        }
        #expect(StreakWalk.streak(of: [day(.counts, false), day(.counts, false)], carried: 4) == 6)
        #expect(StreakWalk.streak(of: [day(.counts, false), day(.missed, false)], carried: 4) == 1)
        #expect(StreakWalk.streak(of: [day(.counts, false), day(.unrecorded, false)], carried: 4) == 1)
        #expect(StreakWalk.streak(of: [day(.counts, false), day(.neutral, false), day(.missed, true)], carried: 4) == 5)
    }
}
