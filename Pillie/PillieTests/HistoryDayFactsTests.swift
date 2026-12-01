#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// The day card's title for each thing a day can hold (ENG-268, ENG-256).
struct HistoryDayFactsTests {
    private let english = Locale(identifier: "en")
    private let german = Locale(identifier: "de")

    private func title(
        _ outcome: HistoryDayFacts.Outcome,
        method: ContraceptiveMethod = .pill,
        number: Int = 10,
        isToday: Bool = false,
        locale: Locale? = nil
    ) -> String? {
        HistoryDayFacts(method: method, number: number, isToday: isToday, outcome: outcome)
            .title(reminderTime: "8:00 AM", locale: locale ?? english)
    }

    private var eightOhTwo: Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 8, minute: 2))!
    }

    @Test func pillTakenShowsTheCheckInTimeWhenStored() {
        #expect(title(.taken(at: eightOhTwo), number: 17) == "Pill 17 taken at 8:02\u{202F}AM")
        #expect(title(.taken(at: eightOhTwo), number: 17, locale: german) == "Pille 17 um 08:02 eingenommen")
    }

    @Test func pillTakenWithoutAStoredTimeKeepsThePlainLine() {
        #expect(title(.taken(at: nil), number: 9) == "Pill 9 taken")
    }

    @Test func pillDays() {
        #expect(title(.takenBefore, number: 8) == "Pill 8 counts as done")
        #expect(title(.missed(daysLate: nil)) == "Pill 10 is still in the pack")
        #expect(title(.due, number: 18) == "Pill 18 is due at 8:00 AM")
        #expect(title(.sugarPill, number: 24) == "Sugar pill 24")
        #expect(title(.breakDay(scheduled: true), number: 23) == "Break")
        #expect(title(.breakDay(scheduled: false)) == "Break")
        #expect(title(.rest) == nil)
    }

    @Test func patchAndRingDays() {
        #expect(title(.taken(at: eightOhTwo), method: .patch) == "Done")
        #expect(title(.missed(daysLate: 2), method: .ring) == "Missed")
        #expect(title(.breakDay(scheduled: true), method: .patch) == "Patch-free week")
        #expect(title(.breakDay(scheduled: false), method: .ring) == "Break")
        #expect(title(.due, method: .ring) == "Due 8:00 AM")
        #expect(title(.rest, method: .patch, isToday: true) == "On today")
        #expect(title(.rest, method: .patch) == nil)
    }

    @Test func lateLineOnlyForALateLoggedMiss() {
        let late = HistoryDayFacts(method: .ring, number: 4, isToday: false, outcome: .missed(daysLate: 2))
        #expect(late.lateLine(locale: english) == "Checked in 2 days late")
        let plain = HistoryDayFacts(method: .ring, number: 4, isToday: false, outcome: .missed(daysLate: nil))
        #expect(plain.lateLine(locale: english) == nil)
    }
}
#endif
