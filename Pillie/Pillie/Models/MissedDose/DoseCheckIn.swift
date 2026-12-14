import Foundation

/// A check-in and the reminder it answered, saved together so a later reminder time change
/// never rewrites how late it was.
struct DoseCheckIn: Equatable, Sendable {
    let at: Date
    /// The reminder that day really used. Nil when the day had none to read.
    let reminder: Date?
    /// The time zone changed between the day's reminder and this check-in.
    let timeZoneChanged: Bool

    /// Nil when the reminder is unknown. Unknown is never on time and never late.
    var lateness: CheckInLateness? {
        reminder.map { CheckInLateness(hours: CheckInLateness.hours(from: $0, to: at), timeZoneChanged: timeZoneChanged) }
    }

    /// The check-in at `at` for `day`, measured from the reminder the day really used. After a
    /// time zone move during the day's window that is the old zone's reminder when it had
    /// already rung, and the day is marked.
    static func make(day: Date, at: Date, clock: ReminderClock, move: TimeZoneMove?) -> DoseCheckIn {
        let here = clock.reminder(on: day)
        guard let move, move.fromIdentifier != clock.calendar.timeZone.identifier,
              let there = move.reminder(on: day, clock: clock) else {
            return DoseCheckIn(at: at, reminder: here, timeZoneChanged: false)
        }
        if move.at >= there.reminder, move.at < there.deadline, move.at <= at {
            return DoseCheckIn(at: at, reminder: there.reminder, timeZoneChanged: true)
        }
        if let here, let hereDeadline = clock.deadline(for: day),
           move.at >= here, move.at < hereDeadline, move.at <= at {
            return DoseCheckIn(at: at, reminder: here, timeZoneChanged: true)
        }
        return DoseCheckIn(at: at, reminder: here, timeZoneChanged: false)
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

/// The last time zone the phone left, and when Pillie saw it go.
struct TimeZoneMove: Codable, Equatable, Sendable {
    let fromIdentifier: String
    let at: Date

    /// `day`'s reminder and deadline as they were in the zone she left.
    fileprivate func reminder(on day: Date, clock: ReminderClock) -> (reminder: Date, deadline: Date)? {
        guard let zone = TimeZone(identifier: fromIdentifier) else { return nil }
        var calendar = clock.calendar
        calendar.timeZone = zone
        let date = clock.calendar.dateComponents([.year, .month, .day], from: day)
        let time = clock.time(on: day)
        guard let oldDay = calendar.date(from: date),
              let reminder = DoseWindow.reminder(for: oldDay, hour: time.hour, minute: time.minute, calendar: calendar),
              let deadline = DoseWindow.deadline(for: oldDay, hour: time.hour, minute: time.minute, calendar: calendar) else {
            return nil
        }
        return (reminder, deadline)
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
