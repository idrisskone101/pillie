//
//  ReminderTimeChange.swift
//  Pillie
//

import Foundation

/// A reminder time saved in Settings applies from the next dose day. Days already
/// lived keep the time they were lived under, so a late dose never turns missed
/// and a missed one never reopens because the reminder moved. A day never opens
/// in the past: if the new time has already passed today, it starts tomorrow.
struct ReminderTimeChange: Codable, Equatable {
    struct Time: Codable, Equatable, Comparable {
        let hour: Int
        let minute: Int

        static func < (lhs: Time, rhs: Time) -> Bool {
            (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute)
        }
    }

    /// The first day on the new time; earlier days keep `previous`.
    let firstNewDay: Date
    let previous: Time
    /// The time `firstNewDay` opens at. When the live dose was late at the change,
    /// it is the later of the two times, so that dose's window cannot close early.
    /// When the new time had already passed that day, it is the time the day was
    /// going to open at.
    let transition: Time
    /// The time `firstNewDay` was going to open at before any edit made during this
    /// live day. Absent on changes saved before this was recorded.
    var scheduled: Time?

    /// The same change with `firstNewDay` kept on its date after a time zone change.
    func moved(writtenIn identifier: String?) -> ReminderTimeChange {
        ReminderTimeChange(
            firstNewDay: StoredDay.day(of: firstNewDay, writtenIn: identifier),
            previous: previous,
            transition: transition,
            scheduled: scheduled
        )
    }

    /// The change for moving from `previous` to `new` at `now`.
    static func moving(
        from previous: Time,
        to new: Time,
        at now: Date,
        pending: ReminderTimeChange?,
        liveDoseIsLate: (Date, ReminderClock) -> Bool,
        calendar: Calendar = .current
    ) -> ReminderTimeChange? {
        let before = ReminderClock(current: previous, change: pending, calendar: calendar)
        let liveDay = before.liveDay(at: now)
        guard let firstNewDay = calendar.date(byAdding: .day, value: 1, to: liveDay) else { return nil }
        let livedTime = before.time(on: liveDay)
        // Before today's reminder the live day is yesterday, so the first new day is
        // today. A new time that today has already passed would open it in the past,
        // late at once and with no reminder. That day keeps the time it was going to
        // open at before these edits, or failing that the time it opens at now.
        func isPast(_ time: Time) -> Bool {
            DoseWindow.reminder(for: firstNewDay, hour: time.hour, minute: time.minute, calendar: calendar)
                .map { $0 <= now } ?? false
        }
        let standing = before.time(on: firstNewDay)
        let scheduled = (pending?.firstNewDay == firstNewDay ? pending?.scheduled : nil) ?? standing
        let opening = !isPast(new) ? new : isPast(scheduled) ? standing : scheduled
        return ReminderTimeChange(
            firstNewDay: firstNewDay,
            previous: livedTime,
            transition: liveDoseIsLate(liveDay, before) ? max(livedTime, opening) : opening,
            scheduled: scheduled
        )
    }
}

/// The reminder moment of each dose day, honoring a reminder-time change.
struct ReminderClock {
    let current: ReminderTimeChange.Time
    let change: ReminderTimeChange?
    var calendar: Calendar = .current

    func time(on day: Date) -> ReminderTimeChange.Time {
        guard let change else { return current }
        let day = calendar.startOfDay(for: day)
        if day < change.firstNewDay { return change.previous }
        if day == change.firstNewDay { return change.transition }
        return current
    }

    func reminder(on day: Date) -> Date? {
        let time = time(on: day)
        return DoseWindow.reminder(for: day, hour: time.hour, minute: time.minute, calendar: calendar)
    }

    /// When `day`'s window closes: the next day's reminder.
    func deadline(for day: Date) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)).flatMap(reminder(on:))
    }

    func isOpen(day: Date, now: Date) -> Bool {
        guard let deadline = deadline(for: day) else {
            return calendar.startOfDay(for: day) >= calendar.startOfDay(for: now)
        }
        return now < deadline
    }

    /// The dose day open at `now`: from one reminder to the next.
    func liveDay(at now: Date) -> Date {
        let today = calendar.startOfDay(for: now)
        guard let reminder = reminder(on: today), now < reminder,
              let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else {
            return today
        }
        return yesterday
    }
}
