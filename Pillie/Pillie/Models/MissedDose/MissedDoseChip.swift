import Foundation

/// The ink chip under a Home card's title (Paper "The ink chip · every version"): what
/// happened, then "Get help", one button that opens the missed dose page. It takes the
/// line slot's place, so no card gets taller. Pure: the cards map what they already know
/// into it, and the words are tested here without a view.
enum MissedDoseChip: Equatable, Sendable {
    /// Today's dose, past the grace with no check-in. Whole hours since the reminder.
    case late(hours: Int, dose: Dose)
    /// Today's dose, checked in that late. Rides the done card until midnight.
    case takenLate(hours: Int, dose: Dose)
    /// "Pill 17 missed", or two and a range, after she answered "Missed it".
    case pills(PillQuestionRun)
    /// A new pack was due and she said it was not started that day.
    case packDue(Date)
    /// A patch or ring task she answered "Not" to.
    case taskMissed(CycleTask, due: Date)
    /// A patch or ring task she logged late, `days` after it was due.
    case taskLate(CycleTask, days: Int, due: Date)

    enum Dose: Equatable, Sendable {
        case pill, patch, ring
    }

    enum Icon: Equatable, Sendable {
        /// The clock, for a dose that is or was late.
        case clock
        /// A dashed hollow ring, the hollow pill's look, for a dose that was missed.
        case hollowRing
    }

    // MARK: Mapping

    /// The pill card's slot. `nil` keeps whatever the header said before.
    static func pill(_ line: PillCardLine?) -> MissedDoseChip? {
        switch line {
        case .late(.stillLate(let hours)): .late(hours: hours, dose: .pill)
        case .late(.checkedIn(let hours)): .takenLate(hours: hours, dose: .pill)
        case .missed(let missed): .pills(missed.run)
        case .newPackNotStarted(let due): .packDue(due)
        case nil: nil
        }
    }

    /// The patch and ring card's slot. A task from a past day outranks today's lateness,
    /// as the white row did (ENG-321).
    static func cycle(
        _ shown: CycleTaskNotice.Shown,
        late: MissedDoseLateLine?,
        method: RoutineDialMethod
    ) -> MissedDoseChip? {
        switch shown {
        case .answered(let task, let due): return .taskMissed(task, due: due)
        case .late(let task, let days, let due): return .taskLate(task, days: days, due: due)
        case .nothing, .question: break
        }
        let dose: Dose = method == .patch ? .patch : .ring
        switch late {
        case .stillLate(let hours): return .late(hours: hours, dose: dose)
        case .checkedIn(let hours): return .takenLate(hours: hours, dose: dose)
        case nil: return nil
        }
    }

    // MARK: What it shows

    var icon: Icon {
        switch self {
        case .late, .takenLate, .taskLate: .clock
        case .pills, .packDue, .taskMissed: .hollowRing
        }
    }

    /// A dose that is still late opens a page in the card's own amber (Paper "Openings ·
    /// storyboards", row 4); everything else turns the page's pink.
    var pageKeepsCardFill: Bool {
        if case .late = self { true } else { false }
    }

    var pageLabel: MissedDosePageLabel {
        switch self {
        case .late(_, let dose), .takenLate(_, let dose):
            switch dose {
            case .pill: .yourPill
            case .patch: .yourPatch
            case .ring: .yourRing
            }
        case .pills(let run):
            run.pills.count == 1
                ? .pill(number: run.pills.upperBound, day: run.day)
                : .pills(first: run.pills.lowerBound, last: run.pills.upperBound)
        case .packDue(let due): .newPack(due: due)
        case .taskMissed(let task, let due), .taskLate(let task, _, let due): task.pageLabel(due: due)
        }
    }

    /// "3 h late · Get help". The chevron after it is drawn, not written.
    func text(now: Date, calendar: Calendar, locale: Locale) -> String {
        let help = PillieLocalization.string("missed_dose.chip.get_help", locale: locale)
        return "\(what(now: now, calendar: calendar, locale: locale)) · \(help)"
    }

    /// The first half: what happened, as short as the chip needs it.
    func what(now: Date, calendar: Calendar, locale: Locale) -> String {
        func format(_ key: String, _ arguments: CVarArg...) -> String {
            String(format: PillieLocalization.string(key, locale: locale), locale: locale, arguments: arguments)
        }
        switch self {
        case .late(let hours, _):
            return PillieLocalization.formatted("missed_dose.chip.late_hours", locale: locale, arguments: hours)
        case .takenLate(let hours, .pill):
            return PillieLocalization.formatted("missed_dose.chip.taken_late_hours", locale: locale, arguments: hours)
        // "On today" becomes "3 h late" on the patch and ring card, beside Undo (board 6).
        case .takenLate(let hours, _):
            return PillieLocalization.formatted("missed_dose.chip.late_hours", locale: locale, arguments: hours)
        case .pills(let run):
            let first = run.pills.lowerBound
            let last = run.pills.upperBound
            return switch run.pills.count {
            case 1: format("missed_dose.chip.pill_missed", last)
            case 2: format("missed_dose.line.pills_two_missed", first, last)
            default: format("missed_dose.line.pills_range_missed", first, last)
            }
        case .packDue(let due):
            let dated = CycleTaskDayWording(dueDay: due, now: now, calendar: calendar) == .date
            let day = MissedDosePageLabel.dayText(due, now: now, calendar: calendar, locale: locale)
            return format(dated ? "missed_dose.chip.pack_due.date" : "missed_dose.chip.pack_due.weekday", day)
        case .taskMissed(let task, _):
            return switch task {
            case .patchChange(let number): format("missed_dose.chip.patch_missed", number)
            case .patchOff: PillieLocalization.string("missed_dose.chip.patch_off_missed", locale: locale)
            case .newPatch: PillieLocalization.string("missed_dose.chip.new_patch_missed", locale: locale)
            case .ringOut: PillieLocalization.string("missed_dose.chip.ring_out_missed", locale: locale)
            case .ringIn, .newRing: PillieLocalization.string("missed_dose.chip.new_ring_missed", locale: locale)
            }
        case .taskLate(_, let days, _):
            return PillieLocalization.formatted("missed_dose.chip.days_late", locale: locale, arguments: days)
        }
    }

    /// What VoiceOver reads: the full sentence the white row used to say. "Get help" is the hint.
    func accessibilityLabel(now: Date, calendar: Calendar, locale: Locale) -> String {
        switch self {
        case .late:
            MissedDoseLateLine.stillLate(hours: 0).text(locale: locale)
        case .takenLate(let hours, _):
            MissedDoseLateLine.checkedIn(hours: hours).text(locale: locale)
        case .pills(let run):
            PillMissedLineContent(run: run, now: now, calendar: calendar, locale: locale).text
        case .packDue(let due):
            NewPackNoteContent.lineText(dueDay: due, now: now, calendar: calendar, locale: locale)
        case .taskMissed(let task, let due):
            task.dueText(dueDay: due, now: now, calendar: calendar, locale: locale)
        case .taskLate(let task, let days, _):
            task.lateText(days: days, locale: locale)
                ?? what(now: now, calendar: calendar, locale: locale)
        }
    }
}
