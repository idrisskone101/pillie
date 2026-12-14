import Foundation

/// The quiet line a Home card shows about a dose that ran late (board 4 · ENG-319). It asks
/// nothing and opens no page by itself. It points at where to check and nothing else.
enum MissedDoseLateLine: Equatable, Sendable {
    /// Past the grace with no check-in. Rides the amber card until the check-in or the
    /// end of the window. Whole hours since the reminder, rounded down, so the chip counts up.
    case stillLate(hours: Int)
    /// Checked in that late. Rides the sage card until midnight. Whole hours, rounded down.
    case checkedIn(hours: Int)

    /// Nil on a dose that reads on time, on a day the time zone changed, and when the
    /// check-in's lateness is unknown. `grace` off keeps every card as it is today.
    static func resolve(
        standing: DoseStanding?,
        checkIn: DoseCheckIn?,
        reminder: Date?,
        grace: LateGrace,
        now: Date,
        calendar: Calendar = .current
    ) -> MissedDoseLateLine? {
        guard grace.hours > 0 else { return nil }
        if let checkIn {
            guard calendar.isDate(checkIn.at, inSameDayAs: now),
                  let lateness = checkIn.lateness,
                  !lateness.timeZoneChanged,
                  lateness.hours >= grace.hours else { return nil }
            return .checkedIn(hours: lateness.hours)
        }
        guard case .late = standing else { return nil }
        let hours = reminder.map { CheckInLateness.hours(from: $0, to: now) } ?? grace.hours
        return .stillLate(hours: max(grace.hours, hours))
    }

    func text(locale: Locale) -> String {
        switch self {
        // The sentence VoiceOver reads names the grace, not the count.
        case .stillLate:
            PillieLocalization.string("missed_dose.line.over_hours", locale: locale)
        case .checkedIn(let hours):
            PillieLocalization.formatted("missed_dose.line.checked_in_hours", locale: locale, arguments: hours)
        }
    }
}
