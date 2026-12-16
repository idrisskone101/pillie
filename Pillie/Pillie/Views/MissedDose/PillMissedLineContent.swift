import Foundation

/// The quiet line the pill card holds after "Missed it" for the rest of the day, or until
/// today's pill is checked in (board 3A),
/// and the page it reopens. A value, so the wording is tested without a view.
struct PillMissedLineContent: Equatable {
    let run: PillQuestionRun
    let text: String
    let pageLabel: MissedDosePageLabel

    init(run: PillQuestionRun, now: Date, calendar: Calendar, locale: Locale) {
        self.run = run
        func format(_ key: String, _ arguments: CVarArg...) -> String {
            String(format: PillieLocalization.string(key, locale: locale), locale: locale, arguments: arguments)
        }
        let first = run.pills.lowerBound
        let last = run.pills.upperBound
        switch run.pills.count {
        case 1:
            let day = MissedDosePageLabel.dayText(run.day, now: now, calendar: calendar, locale: locale)
            text = switch run.wording {
            case .yesterday: format("missed_dose.line.pill_missed.yesterday", last)
            case .weekday: format("missed_dose.line.pill_missed.weekday", last, day)
            case .date: format("missed_dose.line.pill_missed.date", last, day)
            }
            pageLabel = .pill(number: last, day: run.day)
        case 2:
            text = format("missed_dose.line.pills_two_missed", first, last)
            pageLabel = .pills(first: first, last: last)
        default:
            text = format("missed_dose.line.pills_range_missed", first, last)
            pageLabel = .pills(first: first, last: last)
        }
    }

    /// The line belongs to the day she answered on and never comes back the next day
    /// (board 3A). It also gives the slot back once today's pill is checked in, so the
    /// card can say so. `MissedDoseAnswer` stores no time, so the card holds `answeredAt`
    /// for this run of the app only, as the patch and ring card does (ENG-321).
    static func shows(answeredAt: Date, now: Date, isTodayTaken: Bool, calendar: Calendar) -> Bool {
        !isTodayTaken && calendar.isDate(answeredAt, inSameDayAs: now)
    }
}
