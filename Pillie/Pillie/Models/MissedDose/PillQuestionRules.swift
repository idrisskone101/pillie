//
//  PillQuestionRules.swift
//  Pillie
//

import Foundation

/// ENG-316. Whether Home asks about doses with no check-in, and which pills the one question
/// covers.
///
/// Pure: no stored state, no side effects, no strings. It returns pill numbers and a day
/// wording so every locale's copy stays in the catalog (ENG-318), and nothing here reaches a
/// notification, a widget or the shield.
enum PillQuestionRules {
    /// A question covers at most seven doses in a row. After more than seven in a row with no
    /// check-in, the pack stops asking (board 1F): the pills stay hollow and the next
    /// check-in starts the count again.
    static let maxPills = 7

    /// A late pack start is asked about for at most seven days after its due day, as 1F stops
    /// a pill run at seven. Past that, "Yes, on that day" would fill weeks of pills she was
    /// never asked about, so the card keeps its "Was due" tag and asks nothing (ENG-323).
    static let maxNewPackDaysBack = 7

    /// The question to show at `now`, or `.none`.
    ///
    /// `log` holds one entry per day, in any order; `lateStart` is a new pack whose due day
    /// passed with no pack started on it. A late pack start comes first, so Home shows it
    /// instead of a pill question, and it waits for the answer for up to seven days (board 4E,
    /// capped in ENG-323).
    /// Among pill questions the newest run comes first: answer it and the next call returns
    /// the one before it.
    static func question(
        log: [PillQuestionDay],
        lateStart: PillQuestionLateStart? = nil,
        now: Date,
        clock: ReminderClock
    ) -> PillQuestion {
        let days = log.sorted { $0.day < $1.day }
        // The due day is asked about once its own window closes, as a missed pill is.
        if let lateStart, !lateStart.isAnswered,
           let closes = clock.deadline(for: lateStart.dueDay), now >= closes,
           daysBack(from: lateStart.dueDay, now: now, clock: clock) <= maxNewPackDaysBack,
           lasts(past: lateStart.dueDay, in: days, now: now, clock: clock) {
            return .newPack(dueDay: lateStart.dueDay)
        }
        guard let gap = run(in: days, now: now, clock: clock),
              lasts(past: gap.day, in: days, now: now, clock: clock) else {
            return .none
        }
        return .pills(
            PillQuestionRun(
                pills: gap.pills,
                day: gap.day,
                wording: wording(from: gap.day, to: clock.liveDay(at: now), calendar: clock.calendar)
            )
        )
    }

    /// The one-pill question a tap on a hollow pill brings back (ENG-322, board 3C). The tap
    /// is its reason, so nothing here decides whether today would ask it: the caller has
    /// already found the day open with its window closed.
    static func question(pill: Int, on day: Date, now: Date, clock: ReminderClock) -> PillQuestionRun {
        PillQuestionRun(
            pills: pill...pill,
            day: day,
            wording: wording(from: day, to: clock.liveDay(at: now), calendar: clock.calendar)
        )
    }

    /// The doses the newest question covers: gap doses in a row, in one pack, with
    /// consecutive pill numbers. Nil when more than `maxPills` are in a row.
    private static func run(
        in days: [PillQuestionDay],
        now: Date,
        clock: ReminderClock
    ) -> (pills: ClosedRange<Int>, day: Date)? {
        var newest: (index: Int, pill: Int)?
        for index in days.indices.reversed() {
            guard let pill = gapPill(days[index], now: now, clock: clock) else { continue }
            newest = (index, pill)
            break
        }
        guard let newest else { return nil }
        var oldest = newest
        while oldest.index > days.startIndex {
            let previous = days[oldest.index - 1]
            guard let pill = gapPill(previous, now: now, clock: clock),
                  previous.packID == days[oldest.index].packID,
                  pill + 1 == oldest.pill else {
                break
            }
            oldest = (oldest.index - 1, pill)
            if newest.pill - oldest.pill + 1 > maxPills { return nil }
        }
        return (oldest.pill...newest.pill, days[newest.index].day)
    }

    /// The pill this day's gap is about, or nil when the rules never ask: the day holds no
    /// open dose, or its window has not closed yet. A dose with no check-in turns missed when
    /// its window closes, which is the next day's reminder, and the question appears then.
    private static func gapPill(_ day: PillQuestionDay, now: Date, clock: ReminderClock) -> Int? {
        guard day.standing == .open, let pill = day.pill,
              let closes = clock.deadline(for: day.day), now >= closes else {
            return nil
        }
        return pill
    }

    /// A question lives until the end of the day of the first check-in after `day`. With no
    /// check-in after it, it lives until she answers.
    private static func daysBack(from day: Date, now: Date, clock: ReminderClock) -> Int {
        let calendar = clock.calendar
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: day),
            to: calendar.startOfDay(for: clock.liveDay(at: now))
        ).day ?? 0
    }

    private static func lasts(
        past day: Date,
        in days: [PillQuestionDay],
        now: Date,
        clock: ReminderClock
    ) -> Bool {
        guard let next = days.first(where: { $0.day > day && $0.standing == .checkedIn }),
              let endOfDay = clock.deadline(for: next.day) else {
            return true
        }
        return now < endOfDay
    }

    private static func wording(
        from day: Date,
        to today: Date,
        calendar: Calendar
    ) -> PillQuestionDayWording {
        let back = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: day),
            to: calendar.startOfDay(for: today)
        ).day ?? 1
        switch back {
        case 2...6: return .weekday
        case 7...: return .date
        default: return .yesterday
        }
    }
}

/// What Home asks, if anything.
enum PillQuestion: Equatable, Sendable {
    case none
    case pills(PillQuestionRun)
    /// The active pack started after `dueDay`. The question itself is the new pack ticket's.
    case newPack(dueDay: Date)
}

/// The doses one question covers. One to `PillQuestionRules.maxPills` pills in a row: the
/// count picks the wording, so one pill reads "pill 17", two "pills 16 and 17", and three or
/// more "pills 14 to 17".
struct PillQuestionRun: Hashable, Sendable {
    let pills: ClosedRange<Int>
    /// The day the newest pill in the run was due.
    let day: Date
    let wording: PillQuestionDayWording
}

/// How `day` is named: yesterday, then weekday names up to six days back, then the date.
enum PillQuestionDayWording: Equatable, Sendable {
    case yesterday
    case weekday
    case date
}

/// One day of the pill log, as the rules read it.
struct PillQuestionDay: Equatable, Sendable {
    /// Why the rules do or do not ask about this day.
    enum Standing: Equatable, Sendable {
        /// A hormone dose with no check-in and no answer. The rules ask about it once its
        /// window closes.
        case open
        /// A hormone dose that was checked in. Its day ends the questions before it.
        case checkedIn
        /// A dose she answered already, or corrected in History. Never asked, and it ends a
        /// run: a correction is not a check-in, so it ends no older question.
        case settled
        /// Never asked and never part of a run: a sugar pill, a break day, a day before
        /// install, a day written by setup or a cycle-day edit, a day with nothing due.
        case silent
    }

    /// Start of the day, in the calendar the question is read in.
    let day: Date
    /// A run stays inside one pack: a pack change is a question of its own.
    let packID: UUID
    /// The pill number in the pack. Nil on a day that holds no pill.
    let pill: Int?
    let standing: Standing
}

/// A new pack whose due day has passed with no pack started on it (ENG-320). `isAnswered`
/// holds the answer she gave on the due day, either way. Nil while a pack is running, and on
/// a pack from before ENG-313, which stored no due day.
struct PillQuestionLateStart: Equatable, Sendable {
    let dueDay: Date
    let isAnswered: Bool
}
