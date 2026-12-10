#if DEBUG
import Foundation
import Testing

@testable import Pillie

struct GardenDayWalkTests {
    private static let calendar = Calendar(identifier: .gregorian)

    private static func date(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day)) ?? .distantPast
    }

    private static func walk(_ steps: [(Int, StreakVerdict)]) -> [StreakWalkDay] {
        steps.map { StreakWalkDay(date: date($0.0), verdict: $0.1, isBeforeReset: false) }
    }

    private static func day(_ day: Int, _ kind: GardenDay.Kind, streak: Int) -> GardenDay {
        GardenDay(day: DayStamp(date(day), calendar: calendar), kind: kind, streak: streak)
    }

    @Test func gardenDaysCountTheRunTheWayTheStreakDoes() {
        let walk = Self.walk([(5, .neutral), (4, .counts), (3, .counts), (2, .missed), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 0,
            after: DayStamp(Self.date(1), calendar: Self.calendar),
            today: DayStamp(Self.date(5), calendar: Self.calendar),
            calendar: Self.calendar
        )
        #expect(days == [
            Self.day(2, .missed, streak: 0),
            Self.day(3, .onTrack, streak: 1),
            Self.day(4, .onTrack, streak: 2),
            Self.day(5, .rest, streak: 2),
        ])
    }

    @Test func aNewGardenOnlySeesTodayButKeepsTheRunBehindIt() {
        let walk = Self.walk([(3, .counts), (2, .counts), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 4,
            after: nil,
            today: DayStamp(Self.date(3), calendar: Self.calendar),
            calendar: Self.calendar
        )
        #expect(days == [Self.day(3, .onTrack, streak: 7)])
    }

    @Test func aBridgedDayStaysMissedAndTheRunCarriesOnPastIt() {
        let walk = Self.walk([(5, .counts), (4, .covered), (3, .counts), (2, .counts), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 0,
            after: DayStamp(Self.date(1), calendar: Self.calendar),
            today: DayStamp(Self.date(5), calendar: Self.calendar),
            calendar: Self.calendar
        )
        #expect(days == [
            Self.day(2, .onTrack, streak: 2),
            Self.day(3, .onTrack, streak: 3),
            Self.day(4, .missed, streak: 3),
            Self.day(5, .onTrack, streak: 4),
        ])
    }

    @Test func aDayFromBeforeTrackingRestsAndEndsTheRun() {
        let walk = Self.walk([(3, .counts), (2, .unrecorded), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 0,
            after: DayStamp(Self.date(1), calendar: Self.calendar),
            today: DayStamp(Self.date(3), calendar: Self.calendar),
            calendar: Self.calendar
        )
        #expect(days == [Self.day(2, .rest, streak: 0), Self.day(3, .onTrack, streak: 1)])
    }
    @Test("Patch and ring: every worn day counts")
    func everyWornDayIsOnTrack() {
        let walk = Self.walk([(4, .counts), (3, .counts), (2, .counts), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 0,
            after: DayStamp(Self.date(1), calendar: Self.calendar),
            today: DayStamp(Self.date(4), calendar: Self.calendar),
            calendar: Self.calendar
        )
        #expect(days == [
            Self.day(2, .onTrack, streak: 2),
            Self.day(3, .onTrack, streak: 3),
            Self.day(4, .onTrack, streak: 4),
        ])
    }

    @Test("Patch and ring: a missed change is one missed day, and the days after it rest")
    func aMissedChangeIsOneMissedDay() {
        let walk = Self.walk([(5, .neutral), (4, .neutral), (3, .neutral), (2, .missed), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 0,
            after: DayStamp(Self.date(1), calendar: Self.calendar),
            today: DayStamp(Self.date(5), calendar: Self.calendar),
            calendar: Self.calendar
        )
        #expect(days == [
            Self.day(2, .missed, streak: 0),
            Self.day(3, .rest, streak: 0),
            Self.day(4, .rest, streak: 0),
            Self.day(5, .rest, streak: 0),
        ])
    }

    @Test func `A missed day she answered "Missed it" about is the garden's check-in but still ends the run`() {
        let walk = Self.walk([(5, .counts), (4, .missed), (3, .counts), (2, .counts), (1, .counts)])
        let days = GardenDay.days(
            from: walk,
            carried: 0,
            after: DayStamp(Self.date(1), calendar: Self.calendar),
            today: DayStamp(Self.date(5), calendar: Self.calendar),
            saidMissed: { Self.calendar.isDate($0, inSameDayAs: Self.date(4)) },
            calendar: Self.calendar
        )
        #expect(days == [
            Self.day(2, .onTrack, streak: 2),
            Self.day(3, .onTrack, streak: 3),
            Self.day(4, .onTrack, streak: 0),
            Self.day(5, .onTrack, streak: 1),
        ])
    }
}
#endif
