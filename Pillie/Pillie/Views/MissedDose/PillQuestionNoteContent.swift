import Foundation

/// The words on the pill card's white note for one run of pills, and the page it opens on
/// "Missed it" (board 1). A value, so the wording is tested without a view.
struct PillQuestionNoteContent: Equatable {
    let question: String
    let yes: String
    let no: String
    /// One dashed icon per pill, three at most.
    let doses: Int
    let pageLabel: MissedDosePageLabel

    init(run: PillQuestionRun, now: Date, calendar: Calendar, locale: Locale) {
        func string(_ key: String) -> String { PillieLocalization.string(key, locale: locale) }
        func format(_ key: String, _ arguments: CVarArg...) -> String {
            String(format: string(key), locale: locale, arguments: arguments)
        }
        let first = run.pills.lowerBound
        let last = run.pills.upperBound
        switch run.pills.count {
        case 1:
            let day = MissedDosePageLabel.dayText(run.day, now: now, calendar: calendar, locale: locale)
            question = switch run.wording {
            case .yesterday: format("missed_dose.question.pill.yesterday", last)
            case .weekday: format("missed_dose.question.pill.weekday", last, day)
            case .date: format("missed_dose.question.pill.date", last, day)
            }
            yes = string("missed_dose.answer.took_it")
            no = string("missed_dose.answer.missed_it")
            pageLabel = .pill(number: last, day: run.day)
        case 2:
            question = format("missed_dose.question.pills_two", first, last)
            yes = string("missed_dose.answer.took_both")
            no = string("missed_dose.answer.missed_a_pill")
            pageLabel = .pills(first: first, last: last)
        default:
            question = format("missed_dose.question.pills_range", first, last)
            yes = string("missed_dose.answer.took_them_all")
            no = string("missed_dose.answer.missed_a_pill")
            pageLabel = .pills(first: first, last: last)
        }
        doses = min(run.pills.count, 3)
    }
}
