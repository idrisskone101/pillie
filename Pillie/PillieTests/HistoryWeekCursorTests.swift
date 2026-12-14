#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// Week arithmetic for the folded History strip (feedback F4), on the boards'
/// November 2026: Sunday first, the 1st a Sunday, five rows.
struct HistoryWeekCursorTests {
    private let calendar: Calendar = {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        value.locale = Locale(identifier: "en_US_POSIX")
        value.firstWeekday = 1
        return value
    }()

    @Test func aWeekStartsOnTheCalendarsFirstWeekday() {
        #expect(HistoryWeekCursor.weekStart(holding: day(2026, 11, 17), calendar: calendar) == day(2026, 11, 15))
        #expect(HistoryWeekCursor.weekStart(holding: day(2026, 11, 15), calendar: calendar) == day(2026, 11, 15))
        var mondayFirst = calendar
        mondayFirst.firstWeekday = 2
        #expect(HistoryWeekCursor.weekStart(holding: day(2026, 11, 15), calendar: mondayFirst) == day(2026, 11, 9))
    }

    @Test func oneStepIsSevenDaysAcrossAMonthEdge() {
        #expect(HistoryWeekCursor.week(byAdding: 1, to: day(2026, 11, 22), calendar: calendar) == day(2026, 11, 29))
        #expect(HistoryWeekCursor.week(byAdding: 1, to: day(2026, 11, 29), calendar: calendar) == day(2026, 12, 6))
        #expect(HistoryWeekCursor.week(byAdding: -1, to: day(2026, 11, 1), calendar: calendar) == day(2026, 10, 25))
    }

    @Test func aWeekAcrossTheEdgeTouchesBothMonths() {
        #expect(HistoryWeekCursor.months(touching: day(2026, 11, 15), calendar: calendar) == [day(2026, 11, 1)])
        #expect(HistoryWeekCursor.months(touching: day(2026, 11, 29), calendar: calendar) == [day(2026, 11, 1), day(2026, 12, 1)])
    }

    @Test func aWeekIsOneRowOfEachMonthItTouches() {
        #expect(HistoryWeekCursor.row(ofWeek: day(2026, 11, 15), inMonth: day(2026, 11, 1), calendar: calendar) == 2)
        #expect(HistoryWeekCursor.row(ofWeek: day(2026, 11, 29), inMonth: day(2026, 11, 1), calendar: calendar) == 4)
        #expect(HistoryWeekCursor.row(ofWeek: day(2026, 11, 29), inMonth: day(2026, 12, 1), calendar: calendar) == 0)
        #expect(HistoryWeekCursor.row(ofWeek: day(2026, 12, 6), inMonth: day(2026, 12, 1), calendar: calendar) == 1)
    }

    @Test func aRowNamesItsWeek() {
        #expect(HistoryWeekCursor.weekStart(ofRow: 2, inMonth: day(2026, 11, 1), calendar: calendar) == day(2026, 11, 15))
        #expect(HistoryWeekCursor.weekStart(ofRow: 0, inMonth: day(2026, 12, 1), calendar: calendar) == day(2026, 11, 29))
    }

    @Test func theTitleKeepsItsMonthAcrossTheEdgeUnlessTodayIsThere() {
        let edge = day(2026, 11, 29)
        let november = day(2026, 11, 1)
        let december = day(2026, 12, 1)
        let farAway = day(2026, 11, 17)
        #expect(HistoryWeekCursor.month(showing: edge, keeping: november, today: farAway, calendar: calendar) == november)
        #expect(HistoryWeekCursor.month(showing: edge, keeping: december, today: farAway, calendar: calendar) == december)
        #expect(HistoryWeekCursor.month(showing: edge, keeping: november, today: day(2026, 12, 2), calendar: calendar) == december)
        #expect(HistoryWeekCursor.month(showing: edge, keeping: december, today: day(2026, 11, 30), calendar: calendar) == november)
        #expect(HistoryWeekCursor.month(showing: day(2026, 12, 6), keeping: november, today: farAway, calendar: calendar) == december)
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date(timeIntervalSince1970: 0)
    }
}
#endif
