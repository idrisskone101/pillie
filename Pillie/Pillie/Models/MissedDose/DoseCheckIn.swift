import Foundation

/// A check-in and the reminder it answered, saved together so a later reminder time change
/// never rewrites how late it was.
struct DoseCheckIn: Equatable, Sendable {
    let at: Date
    /// The reminder that day really used. Nil when the day had none to read.
    let reminder: Date?
    /// The time zone changed between the day's reminder and this check-in. Only days
    /// checked in before the reminder travelled with her carry it.
    let timeZoneChanged: Bool

    /// Nil when the reminder is unknown. Unknown is never on time and never late.
    var lateness: CheckInLateness? {
        reminder.map { CheckInLateness(hours: CheckInLateness.hours(from: $0, to: at), timeZoneChanged: timeZoneChanged) }
    }
}

/// How late a check-in came after its reminder.
struct CheckInLateness: Equatable, Sendable {
    /// Whole hours, rounded down. A check-in before the reminder is 0.
    let hours: Int
    /// The late line skips a day the time zone changed.
    let timeZoneChanged: Bool

    static func hours(from reminder: Date, to checkIn: Date) -> Int {
        max(0, Int((checkIn.timeIntervalSince(reminder) / 3600).rounded(.down)))
    }
}

extension PillDay {
    /// Nil before ENG-313, after a History correction, and on days never checked in.
    var checkIn: DoseCheckIn? {
        get { checkedInAt.map { DoseCheckIn(at: $0, reminder: reminderAt, timeZoneChanged: timeZoneChanged) } }
        set {
            checkedInAt = newValue?.at
            reminderAt = newValue?.reminder
            timeZoneChanged = newValue?.timeZoneChanged ?? false
        }
    }
}
