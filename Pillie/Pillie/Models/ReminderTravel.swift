//
//  ReminderTravel.swift
//  Pillie
//

import Foundation

/// The reminder is a moment in her day, so it keeps that moment when the phone changes
/// time zone: 8:00 AM in Tokyo rings at 3:00 PM in Los Angeles, and doses stay a day apart.
/// The same moment can fall on another date there, and every stored day moves with it.
struct ReminderTravel: Equatable {
    /// The zone she left.
    let fromIdentifier: String
    /// How many dates the reminder's moment moved. 8:00 AM Thursday in Tokyo is
    /// 3:00 PM Wednesday in Los Angeles: -1.
    let dayShift: Int
    private let minutes: Int

    /// The move from the zone `identifier` to `calendar`'s zone, for a reminder at `time`
    /// there. Nil when the zone is unknown or the same.
    static func moving(
        _ time: ReminderTimeChange.Time,
        from identifier: String?,
        at now: Date,
        calendar: Calendar = .current
    ) -> ReminderTravel? {
        guard let identifier, let minutes = minutes(from: identifier, at: now, calendar: calendar) else { return nil }
        return ReminderTravel(fromIdentifier: identifier, minutes: minutes, minuteOfDayThere: time.minuteOfDay)
    }

    /// The same move, read from this side: the reminder is at `time` here. It places a
    /// day that a reminder planned before the flight carries.
    static func arriving(
        at time: ReminderTimeChange.Time,
        from identifier: String?,
        at now: Date,
        calendar: Calendar = .current
    ) -> ReminderTravel? {
        guard let identifier, let minutes = minutes(from: identifier, at: now, calendar: calendar) else { return nil }
        let there = ((time.minuteOfDay - minutes) % 1440 + 1440) % 1440
        return ReminderTravel(fromIdentifier: identifier, minutes: minutes, minuteOfDayThere: there)
    }

    private init(fromIdentifier: String, minutes: Int, minuteOfDayThere: Int) {
        self.fromIdentifier = fromIdentifier
        self.minutes = minutes
        dayShift = Int((Double(minuteOfDayThere + minutes) / 1440).rounded(.down))
    }

    /// Minutes the clock here is ahead of the clock in the zone `identifier`.
    private static func minutes(from identifier: String, at now: Date, calendar: Calendar) -> Int? {
        guard identifier != calendar.timeZone.identifier, let zone = TimeZone(identifier: identifier) else { return nil }
        return (calendar.timeZone.secondsFromGMT(for: now) - zone.secondsFromGMT(for: now)) / 60
    }

    /// `time` in the zone she left, as the clock here reads the same moment.
    func time(_ time: ReminderTimeChange.Time) -> ReminderTimeChange.Time {
        let moved = ((time.minuteOfDay + minutes) % 1440 + 1440) % 1440
        return ReminderTimeChange.Time(hour: moved / 60, minute: moved % 60)
    }

    /// A day stored in the zone she left, as the date its reminder falls on here.
    func day(of stored: Date, calendar: Calendar = .current) -> Date {
        let sameDate = StoredDay.day(of: stored, writtenIn: fromIdentifier, calendar: calendar)
        return calendar.date(byAdding: .day, value: dayShift, to: sameDate) ?? sameDate
    }
}

extension ReminderTimeChange {
    /// The same change after a time zone change: each time keeps its moment, and the
    /// first new day moves with the reminder.
    func moved(by travel: ReminderTravel, calendar: Calendar = .current) -> ReminderTimeChange {
        ReminderTimeChange(
            firstNewDay: travel.day(of: firstNewDay, calendar: calendar),
            previous: travel.time(previous),
            transition: travel.time(transition),
            scheduled: scheduled.map(travel.time),
            edited: edited
        )
    }
}

/// What Home says after the reminder moved with her: where the trip started, the
/// time it rang there, and the time it rings here.
struct ReminderTravelNotice: Codable, Equatable {
    /// The zone the trip started in.
    let fromIdentifier: String
    let previous: ReminderTimeChange.Time
    let current: ReminderTimeChange.Time
    let at: Date

    /// Home stops saying it after two days.
    private static let lifetime: TimeInterval = 48 * 60 * 60

    func isFresh(at now: Date) -> Bool {
        now.timeIntervalSince(at) < Self.lifetime
    }

    /// The notice after `travel` moved the reminder from `left` to `here`. A second
    /// flight while a notice is fresh is the same trip, so it still starts where the
    /// first one did. Nil when she is back there, or the reminder reads the same.
    static func after(
        _ travel: ReminderTravel,
        from left: ReminderTimeChange.Time,
        to here: ReminderTimeChange.Time,
        pending: ReminderTravelNotice?,
        at now: Date,
        calendar: Calendar = .current
    ) -> ReminderTravelNotice? {
        let trip = pending.flatMap { $0.isFresh(at: now) ? $0 : nil }
        let origin = trip?.fromIdentifier ?? travel.fromIdentifier
        let previous = trip?.previous ?? left
        guard origin != calendar.timeZone.identifier, previous != here else { return nil }
        return ReminderTravelNotice(fromIdentifier: origin, previous: previous, current: here, at: now)
    }

    /// Her old time, when it is earlier in the day than the new one: moving back to it
    /// brings the next reminder sooner, never later.
    var earlierOption: ReminderTimeChange.Time? {
        previous < current ? previous : nil
    }

    /// Whole hours from one reminder to the next if she moves to `earlierOption`.
    var hoursApartAfterMovingEarlier: Int? {
        guard let earlier = earlierOption else { return nil }
        let minutes = 1440 - (current.minuteOfDay - earlier.minuteOfDay)
        return minutes % 60 == 0 ? minutes / 60 : nil
    }
}
