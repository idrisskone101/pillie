#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// "A watering can keeps the streak" (ENG-281): `StreakWalk.bridged(_:covered:)` reads a run
/// of one or two covered missed days back as `.covered`, so the streak it feeds never adds to
/// or ends on them.
struct StreakBridgeTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "GMT")!
        return calendar
    }()

    private static let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 31))!

    private static func dateAt(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: -offset, to: today)!
    }

    /// `verdicts` is newest first, offset 0 is today. `beforeReset`, when given, is the first
    /// offset that reads as before the streak reset.
    private static func walk(_ verdicts: [StreakVerdict], beforeReset: Int? = nil) -> [StreakWalkDay] {
        verdicts.enumerated().map { offset, verdict in
            StreakWalkDay(date: dateAt(offset), verdict: verdict, isBeforeReset: beforeReset.map { offset >= $0 } ?? false)
        }
    }

    private static func covered(_ offsets: [Int]) -> Set<DayStamp> {
        Set(offsets.map { DayStamp(dateAt($0), calendar: calendar) })
    }

    private let taken = StreakVerdict.counts
    private let rest = StreakVerdict.neutral
    private let missed = StreakVerdict.missed

    private func bridged(_ walk: [StreakWalkDay], covered: Set<DayStamp>) -> [StreakWalkDay] {
        Array(StreakWalk.bridged(walk, covered: covered, calendar: Self.calendar))
    }

    @Test func oneCoveredDayKeepsTheStreak() {
        let walk = Self.walk(Array(repeating: taken, count: 6) + [missed] + Array(repeating: taken, count: 5))
        let bridged = bridged(walk, covered: Self.covered([6]))
        #expect(bridged[6].verdict == .covered)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 11)
    }

    @Test func twoCoveredDaysInARowKeepIt() {
        let walk = Self.walk([taken, taken, taken, missed, missed, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([3, 4]))
        #expect(bridged[3].verdict == .covered)
        #expect(bridged[4].verdict == .covered)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 5)
    }

    @Test func oneCoveredAndOneNotDoesNotBridgeCoveredFirst() {
        let walk = Self.walk([taken, taken, missed, missed, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([2]))
        #expect(bridged[2].verdict == .missed)
        #expect(bridged[3].verdict == .missed)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 2)
    }

    @Test func oneCoveredAndOneNotDoesNotBridgeUncoveredFirst() {
        let walk = Self.walk([taken, taken, missed, missed, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([3]))
        #expect(bridged[2].verdict == .missed)
        #expect(bridged[3].verdict == .missed)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 2)
    }

    @Test func threeMissedDaysNeverBridgeEvenAllCovered() {
        let walk = Self.walk([taken, taken, missed, missed, missed, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([2, 3, 4]))
        #expect(bridged[2].verdict == .missed)
        #expect(bridged[3].verdict == .missed)
        #expect(bridged[4].verdict == .missed)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 2)
    }

    @Test func aBreakInsideATwoDayCoveredRunStillBridges() {
        let walk = Self.walk([taken, taken, missed, rest, missed, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([2, 4]))
        #expect(bridged[2].verdict == .covered)
        #expect(bridged[3].verdict == .neutral)
        #expect(bridged[4].verdict == .covered)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 4)
    }

    @Test func aCoveredDayAddsNoDayOfItsOwn() {
        let walk = Self.walk([taken, taken, taken, missed, taken, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([3]))
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 6)
    }

    @Test func coveringATakenDayChangesNothing() {
        let walk = Self.walk([taken, taken, taken])
        let bridged = bridged(walk, covered: Self.covered([1]))
        #expect(bridged == walk)
        #expect(StreakWalk.streak(of: bridged, carried: 0) == 3)
    }

    @Test func emptyCoverReturnsTheWalkUntouched() {
        let walk = Self.walk([taken, missed, rest, .unrecorded, taken])
        let bridged = bridged(walk, covered: [])
        #expect(bridged == walk)
    }

    @Test func aRunReachingBeforeResetAfterACoveredDayCarriesOn() {
        // The reset boundary's own verdict is never checked against `covered`, so it must
        // stay `.missed`: only the day before it, actually verified, reads back as `.covered`.
        let walk = Self.walk([missed, missed], beforeReset: 1)
        let bridged = bridged(walk, covered: Self.covered([0]))
        #expect(bridged[0].verdict == .covered)
        #expect(bridged[1].verdict == .missed)
        #expect(StreakWalk.streak(of: bridged, carried: 4) == 4)
    }
}
#endif
