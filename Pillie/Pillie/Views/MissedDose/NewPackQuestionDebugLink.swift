#if DEBUG
import Foundation

/// `pillie://debug/missed-dose/new-pack?late=1&active=21&break=7&kind=sugar&answer=not`: a Plus
/// pill user with the switch on whose pack ran out and whose next pack was due `late` days ago,
/// with every pill of the finished pack checked in. `answer=not` answers the question with
/// "Not on …" first, so the card shows the line back to the page (board 4H).
///
/// Pin the clock with `/fixed-now` before this link, at an hour past the reminder: the question
/// waits for the due day's window to close, as a missed pill does.
enum NewPackQuestionDebugLink {
    static func apply(_ url: URL, store: PillStore, calendar: Calendar = .current) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.last { $0.name == name }?.value }
        let late = max(1, value("late").flatMap(Int.init) ?? 1)
        let regimen = PackRegimen(
            activeDays: value("active").flatMap(Int.init) ?? 21,
            breakDays: value("break").flatMap(Int.init) ?? 7,
            breakKind: value("kind") == "none" ? .noPills : .sugarPills
        )
        MissedDoseSwitch.isOn = true
        let today = store.anchorDay(for: nil)
        guard let dueDay = calendar.date(byAdding: .day, value: -late, to: today),
              let start = calendar.date(byAdding: .day, value: -regimen.totalDays, to: dueDay)
        else { return }
        DebugQA.applyPillPack(regimen, startingOn: start, store: store)
        store.appActivatedDate = start
        store.setStreakResetDateForTesting(nil)
        for pill in 0..<regimen.activeDays {
            guard let day = calendar.date(byAdding: .day, value: pill, to: start) else { continue }
            store.forgetDayForTesting(day)
            store.markActionAsTaken(on: day)
        }
        if value("answer") == "not" { store.answerNewPackQuestion(notStartedOn: dueDay) }
    }
}
#endif
