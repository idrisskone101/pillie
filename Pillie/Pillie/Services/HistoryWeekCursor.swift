import Foundation

/// Week arithmetic for the folded History strip (feedback F4). A week is named
/// by its first day in the calendar's own week order, so it can cross a month edge.
enum HistoryWeekCursor {
    static func weekStart(holding date: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let offset = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
    }

    static func week(byAdding value: Int, to weekStart: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: value * 7, to: weekStart) ?? weekStart
    }

    static func lastDay(ofWeek weekStart: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
    }

    /// One month, or two when the week crosses a month edge, earlier first.
    static func months(touching weekStart: Date, calendar: Calendar) -> [Date] {
        let first = MonthCursor.monthStart(for: weekStart, calendar: calendar)
        let last = MonthCursor.monthStart(for: lastDay(ofWeek: weekStart, calendar: calendar), calendar: calendar)
        return first == last ? [first] : [first, last]
    }

    /// The week row of `month`'s grid that draws this week. Only meaningful for a month the week touches.
    static func row(ofWeek weekStart: Date, inMonth month: Date, calendar: Calendar) -> Int {
        let monthStart = MonthCursor.monthStart(for: month, calendar: calendar)
        let firstRow = Self.weekStart(holding: monthStart, calendar: calendar)
        let days = calendar.dateComponents([.day], from: firstRow, to: weekStart).day ?? 0
        return max(days, 0) / 7
    }

    static func weekStart(ofRow row: Int, inMonth month: Date, calendar: Calendar) -> Date {
        let monthStart = MonthCursor.monthStart(for: month, calendar: calendar)
        return week(byAdding: row, to: weekStart(holding: monthStart, calendar: calendar), calendar: calendar)
    }

    /// The month the title names while this week shows. A week inside one month
    /// names it. A week across two names today's month when it holds today,
    /// and otherwise keeps the month already in the title.
    static func month(showing weekStart: Date, keeping current: Date, today: Date, calendar: Calendar) -> Date {
        let months = Self.months(touching: weekStart, calendar: calendar)
        guard months.count > 1 else { return months[0] }
        let todayMonth = MonthCursor.monthStart(for: today, calendar: calendar)
        if Self.weekStart(holding: today, calendar: calendar) == weekStart, months.contains(todayMonth) {
            return todayMonth
        }
        return months.contains(current) ? current : months[0]
    }
}
