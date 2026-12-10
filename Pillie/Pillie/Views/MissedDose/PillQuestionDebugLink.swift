#if DEBUG
import Foundation

/// `pillie://debug/missed-dose/pill?log=TTTTTTTMM&active=21&break=7&kind=none`: a Plus pill user
/// with the switch on, whose pack started `log.count` days ago. `kind=none` makes the break a
/// week with no pills (the lavender card). Each letter is one day from pill 1:
/// `T` checked in on time, `M` nothing logged. Today is the day after the log, not yet taken.
enum PillQuestionDebugLink {
    static func apply(_ url: URL, store: PillStore, calendar: Calendar = .current) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.last { $0.name == name }?.value }
        let log = Array(value("log") ?? "TTTTTTTTM")
        let regimen = PackRegimen(
            activeDays: value("active").flatMap(Int.init) ?? 21,
            breakDays: value("break").flatMap(Int.init) ?? 7,
            breakKind: value("kind") == "none" ? .noPills : .sugarPills
        )
        MissedDoseSwitch.isOn = true
        DebugQA.applyPillPack(regimen, cycleDay: log.count + 1, store: store)
        let today = store.today
        guard let start = calendar.date(byAdding: .day, value: -log.count, to: today) else { return }
        store.appActivatedDate = start
        store.setStreakResetDateForTesting(nil)
        for (index, letter) in log.enumerated() {
            guard let day = calendar.date(byAdding: .day, value: index, to: start) else { continue }
            store.forgetDayForTesting(day)
            if letter == "T" { store.markActionAsTaken(on: day) }
        }
    }
}
#endif
