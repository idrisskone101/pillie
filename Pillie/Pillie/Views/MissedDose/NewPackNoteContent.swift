import Foundation

/// The words the pill card shows when a new pack was due and no pack was started on that day
/// (board 4): the question and its two answers on the white note, the tag under the title, the
/// line left after "Not on Sunday", and the page both of them open. A value, so the wording is
/// tested without a view.
///
/// The day is named by its weekday for six days, then by its date. The tag alone reads
/// "yesterday" the morning after, which is when the question almost always arrives.
struct NewPackNoteContent: Equatable {
    let question: String
    let yes: String
    let no: String
    /// The white tag under the title, in place of the due time.
    let dueTag: String
    let pageLabel: MissedDosePageLabel

    init(dueDay: Date, now: Date, calendar: Calendar, locale: Locale) {
        let naming = Self.naming(dueDay: dueDay, now: now, calendar: calendar, locale: locale)
        func format(_ key: String) -> String {
            String(format: PillieLocalization.string(key, locale: locale), locale: locale, arguments: [naming.day])
        }
        question = format(naming.isDated ? "missed_dose.question.new_pack.date" : "missed_dose.question.new_pack.weekday")
        yes = format(naming.isDated ? "missed_dose.answer.started_new_pack.date" : "missed_dose.answer.started_new_pack.weekday")
        no = format(naming.isDated ? "missed_dose.answer.not_started_new_pack.date" : "missed_dose.answer.not_started_new_pack.weekday")
        dueTag = if naming.isYesterday {
            PillieLocalization.string("missed_dose.tag.new_pack_due.yesterday", locale: locale)
        } else {
            format(naming.isDated ? "missed_dose.tag.new_pack_due.date" : "missed_dose.tag.new_pack_due.weekday")
        }
        pageLabel = .newPack(due: dueDay)
    }

    /// The line that rides the card after "Not on Sunday" and reopens the page.
    static func lineText(dueDay: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let naming = naming(dueDay: dueDay, now: now, calendar: calendar, locale: locale)
        let key = naming.isDated ? "missed_dose.line.new_pack_due.date" : "missed_dose.line.new_pack_due.weekday"
        return String(format: PillieLocalization.string(key, locale: locale), locale: locale, arguments: [naming.day])
    }

    /// The due day's name and which keys spell it. The thresholds are the page label's, so one
    /// day is named the same way wherever it is written.
    private static func naming(
        dueDay: Date,
        now: Date,
        calendar: Calendar,
        locale: Locale
    ) -> (day: String, isYesterday: Bool, isDated: Bool) {
        let back = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: dueDay),
            to: calendar.startOfDay(for: now)
        ).day ?? 1
        return (
            day: MissedDosePageLabel.dayText(dueDay, now: now, calendar: calendar, locale: locale),
            isYesterday: back <= 1,
            isDated: back >= 7
        )
    }
}
