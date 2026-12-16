//
//  HomePackProgressTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

struct HomePackProgressTests {
    private let english = Locale(identifier: "en")
    private let reminderTime = "9:00 PM"
    private let twentyOneSeven = PackRegimen(activeDays: 21, breakDays: 7)
    private let twentyOneFour = PackRegimen(activeDays: 21, breakDays: 4, breakKind: .noPills)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// Monday, 28 September 2026.
    private var monday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 9, day: 28, hour: 10))!
    }

    private var mondayEvening: Date {
        calendar.date(from: DateComponents(year: 2026, month: 9, day: 28, hour: 22))!
    }

    private var deadline: Date {
        calendar.date(from: DateComponents(year: 2026, month: 9, day: 29, hour: 21))!
    }

    private func progress(
        _ regimen: PackRegimen,
        elapsed: Int,
        taken: Bool = false,
        missed: Set<Int> = [],
        lateUntil: Date? = nil,
        now: Date? = nil
    ) -> HomePackProgress {
        HomePackProgress(
            regimen: regimen,
            elapsedDays: elapsed,
            isTodayTaken: taken,
            missedDays: missed,
            lateUntil: lateUntil,
            moment: LiveMoment(today: monday, now: now ?? monday, calendar: calendar)
        )
    }

    private func header(_ progress: HomePackProgress) -> [String] {
        [progress.title(locale: english), progress.subtitle(reminderTime: reminderTime, locale: english)]
    }

    // MARK: Header

    @Test func `A finished pack says so, even if today was logged`() {
        let finished = progress(twentyOneSeven, elapsed: 28, taken: true)

        #expect(finished.status == .finished)
        #expect(header(finished) == ["Pack finished", "Every last pill. Pack cleared."])
    }

    @Test func `A logged pill reads taken today`() {
        #expect(header(progress(twentyOneSeven, elapsed: 11, taken: true)) == ["Pill 12 of 28", "Taken today"])
        #expect(header(progress(twentyOneSeven, elapsed: 23, taken: true)) == ["Sugar pill 3 of 7", "Taken today"])
    }

    @Test func `A pill-free break day names the next pack's weekday`() {
        #expect(header(progress(twentyOneFour, elapsed: 22)) == ["Break day 2 of 4", "Nothing to take today · new pack Thursday"])
    }

    @Test func `A sugar pill day counts the sugar pills and names the next pack's weekday`() {
        #expect(header(progress(twentyOneSeven, elapsed: 23)) == ["Sugar pill 3 of 7", "Pill 24 of 28 · new pack Saturday"])
    }

    @Test func `Pill 1 names the pack`() {
        #expect(header(progress(twentyOneSeven, elapsed: 0)) == ["Pill 1 of 28", "New pack · Standard"])
        #expect(header(progress(PackRegimen(activeDays: 88, breakDays: 3), elapsed: 0)) == ["Pill 1 of 91", "New pack · 88 + 3"])
    }

    @Test func `The last hormone pill says what comes next`() {
        #expect(header(progress(twentyOneSeven, elapsed: 20)) == ["Pill 21 of 28", "Last hormone pill · sugar pills next"])
        #expect(header(progress(twentyOneFour, elapsed: 20)) == ["Pill 21 of 21", "Last hormone pill · break starts tomorrow"])
    }

    @Test func `A pack without a break has no last hormone pill`() {
        let everyDay = PackRegimen(activeDays: 28, breakDays: 0)

        #expect(header(progress(everyDay, elapsed: 27)) == ["Pill 28 of 28", "Every day · due 9:00 PM"])
    }

    @Test func `Any other pill day shows the pack and the reminder time`() {
        let twentyFourFour = PackRegimen(activeDays: 24, breakDays: 4)

        #expect(header(progress(twentyFourFour, elapsed: 11)) == ["Pill 12 of 28", "24/4 · due 9:00 PM"])
    }

    @Test func `A late pill keeps its title and says the window closes tomorrow before midnight`() {
        let late = progress(twentyOneSeven, elapsed: 11, lateUntil: deadline, now: mondayEvening)

        #expect(late.status == .late(endsTomorrow: true))
        #expect(header(late) == ["Pill 12 of 28", "Still time, until 9:00 PM tomorrow"])
    }

    @Test func `A late pill says today once midnight has passed`() {
        let pastMidnight = calendar.date(from: DateComponents(year: 2026, month: 9, day: 29, hour: 1))!
        let late = progress(twentyOneSeven, elapsed: 11, lateUntil: deadline, now: pastMidnight)

        #expect(header(late) == ["Pill 12 of 28", "Still time, until 9:00 PM today"])
    }

    @Test func `Late overrides the first and last pill lines`() {
        #expect(header(progress(twentyOneSeven, elapsed: 0, lateUntil: deadline, now: mondayEvening))
            == ["Pill 1 of 28", "Still time, until 9:00 PM tomorrow"])
        #expect(header(progress(twentyOneSeven, elapsed: 20, lateUntil: deadline, now: mondayEvening))
            == ["Pill 21 of 28", "Still time, until 9:00 PM tomorrow"])
    }

    @Test func `A pill missed yesterday names it under the live day's title`() {
        #expect(header(progress(twentyOneSeven, elapsed: 11, missed: [10])) == ["Pill 12 of 28", "Pill 11 not checked in yesterday"])
    }

    @Test func `Missed yesterday outranks today's late line`() {
        let both = progress(twentyOneSeven, elapsed: 11, missed: [10], lateUntil: deadline, now: mondayEvening)

        #expect(both.status == .missedYesterday(pillNumber: 11))
        #expect(both.marks == [10: .missed, 11: .late])
    }

    @Test func `Taken today outranks missed yesterday`() {
        #expect(header(progress(twentyOneSeven, elapsed: 11, taken: true, missed: [10])) == ["Pill 12 of 28", "Taken today"])
    }

    @Test func `An older miss leaves the header on the live pill`() {
        #expect(header(progress(twentyOneSeven, elapsed: 11, missed: [4])) == ["Pill 12 of 28", "Standard · due 9:00 PM"])
    }

    @Test func `A logged pill names its check-in time when there is one`() {
        let taken = progress(twentyOneSeven, elapsed: 11, taken: true)

        #expect(taken.subtitle(reminderTime: reminderTime, takenTime: "8:02 AM", locale: english) == "Taken today at 8:02 AM")
    }

    // MARK: Header line

    private func line(_ progress: HomePackProgress) -> HomePackHeader.Line {
        progress.line(dueTag: .due, reminderTime: reminderTime, takenTime: "8:02 AM", takenYesterday: false, locale: english)
    }

    @Test func `A pill to take shows the time tag, late shows the Late line`() {
        #expect(line(progress(twentyOneSeven, elapsed: 11)) == .tag(.due, time: reminderTime))
        #expect(line(progress(twentyOneSeven, elapsed: 0)) == .tag(.due, time: reminderTime))
        #expect(line(progress(twentyOneSeven, elapsed: 20)) == .tag(.due, time: reminderTime))
        #expect(line(progress(twentyOneSeven, elapsed: 11, lateUntil: deadline, now: mondayEvening))
            == .late("Still time, until 9:00 PM tomorrow"))
    }

    @Test func `Taken is the one emphasised line`() {
        #expect(line(progress(twentyOneSeven, elapsed: 11, taken: true)) == .subtitle("Taken today at 8:02 AM", emphasized: true))
        #expect(line(progress(twentyOneSeven, elapsed: 11, missed: [10])) == .subtitle("Pill 11 not checked in yesterday", emphasized: false))
        #expect(line(progress(twentyOneSeven, elapsed: 23)) == .subtitle("Pill 24 of 28 · new pack Saturday", emphasized: false))
        #expect(line(progress(twentyOneFour, elapsed: 22)) == .subtitle("Nothing to take today · new pack Thursday", emphasized: false))
    }

    @Test func `The taken card's note names tomorrow's pill, or the week off starting`() {
        #expect(progress(twentyOneSeven, elapsed: 11, taken: true).nextNote(reminderTime: reminderTime, locale: english)
            == "Next one tomorrow at 9:00 PM")
        #expect(progress(twentyOneSeven, elapsed: 20, taken: true).nextNote(reminderTime: reminderTime, locale: english)
            == "Next one tomorrow at 9:00 PM")
        #expect(progress(twentyOneFour, elapsed: 20, taken: true).nextNote(reminderTime: reminderTime, locale: english)
            == "Break starts tomorrow")
        #expect(progress(twentyOneSeven, elapsed: 27, taken: true).nextNote(reminderTime: reminderTime, locale: english)
            == "Next one tomorrow at 9:00 PM")
    }

    @Test func `After midnight the taken card counts from the calendar day`() {
        // Reminder 9 PM, Monday's pill checked in at 11 PM. At 12:30 AM on Tuesday Monday is
        // still the live day, but the check-in was yesterday and the next pill is today.
        let afterMidnight = calendar.date(byAdding: .minute, value: 24 * 60 + 30, to: calendar.startOfDay(for: monday))!
        let takenAt = calendar.date(byAdding: .hour, value: 23, to: calendar.startOfDay(for: monday))!
        let late = progress(twentyOneSeven, elapsed: 11, taken: true, now: afterMidnight)

        #expect(late.wasYesterday(takenAt))
        #expect(!late.wasYesterday(afterMidnight))
        #expect(late.subtitle(reminderTime: reminderTime, takenTime: "11:00 PM", takenYesterday: true, locale: english)
            == "Taken yesterday at 11:00 PM")
        #expect(late.line(
            dueTag: .due, reminderTime: reminderTime, takenTime: "11:00 PM",
            takenYesterday: late.wasYesterday(takenAt), locale: english
        ) == .subtitle("Taken yesterday at 11:00 PM", emphasized: true))
        #expect(late.nextNote(reminderTime: reminderTime, locale: english) == "Next one today at 9:00 PM")
        #expect(progress(twentyOneFour, elapsed: 20, taken: true, now: afterMidnight)
            .nextNote(reminderTime: reminderTime, locale: english) == "Break starts today")
        #expect(!progress(twentyOneSeven, elapsed: 11, taken: true).wasYesterday(takenAt))
    }

    @Test func `Only coral going amber drifts`() {
        #expect(HomeCardTone.change(from: .due, to: .late) == .drift)
        #expect(HomeCardTone.change(from: .done, to: .late) == .standard)
        #expect(HomeCardTone.change(from: .done, to: .due) == .standard)
        #expect(HomeCardTone.change(from: .late, to: .done) == .standard)
    }

    // MARK: Card inputs

    @Test func `Missed days and a late today draw as missed and late tiles`() {
        let card = progress(twentyOneSeven, elapsed: 11, missed: [3, 9], lateUntil: deadline, now: mondayEvening)
        let layout = PackCardLayout(regimen: twentyOneSeven, todayIndex: card.todayIndex, marks: card.marks)

        #expect(card.marks == [3: .missed, 9: .missed, 11: .late])
        #expect([2, 3, 9, 10, 11, 12].map(layout.state(at:)) == [.popped, .missed, .missed, .popped, .late, .sealed])
    }

    @Test func `A sugar pill left unlogged yesterday draws popped`() {
        let card = progress(twentyOneSeven, elapsed: 23)
        let layout = PackCardLayout(regimen: twentyOneSeven, todayIndex: card.todayIndex, marks: card.marks)

        #expect(card.marks == [:])
        #expect(layout.state(at: 22) == .popped)
    }

    @Test func `A finished pack keeps its missed pills`() {
        let finished = progress(twentyOneSeven, elapsed: 28, missed: [5], lateUntil: deadline, now: mondayEvening)

        #expect(finished.status == .finished)
        #expect(finished.marks == [5: .missed])
    }

    @Test func `The live day is ringed, and marked only once it is taken`() {
        let open = progress(twentyOneSeven, elapsed: 11)
        let taken = progress(twentyOneSeven, elapsed: 11, taken: true)

        #expect(open.todayIndex == 11)
        #expect(open.marks == [:])
        #expect(taken.marks == [11: .taken])
    }

    @Test func `A finished pack pops every tile and marks none`() {
        let finished = progress(twentyOneSeven, elapsed: 30, taken: true)

        #expect(finished.todayIndex == 28)
        #expect(finished.marks == [:])
    }

    @Test func `Day 1's weekday counts back from the live day`() {
        #expect(progress(twentyOneSeven, elapsed: 11).dayOneWeekday == 5)
        #expect(progress(twentyOneSeven, elapsed: 30).dayOneWeekday == 7)
        #expect(progress(twentyOneSeven, elapsed: 0).dayOneWeekday == 2)
    }
}
