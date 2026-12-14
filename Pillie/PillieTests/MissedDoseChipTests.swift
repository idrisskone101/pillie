#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// Paper "The ink chip · every version": which chip each card's slot maps to, and its words.
struct MissedDoseChipTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()
    private static let english = Locale(identifier: "en")

    private static func date(_ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private static let now = date(12, 9)

    private static func text(_ chip: MissedDoseChip) -> String {
        chip.text(now: now, calendar: calendar, locale: english)
    }

    private static func run(_ pills: ClosedRange<Int>) -> PillQuestionRun {
        PillQuestionRun(pills: pills, day: date(12, 8), wording: .yesterday)
    }

    private static func missed(_ pills: ClosedRange<Int>) -> PillMissedLineContent {
        PillMissedLineContent(run: run(pills), now: now, calendar: calendar, locale: english)
    }

    // MARK: The pill card

    @Test func `Still late names the hours and opens your pill`() {
        let chip = MissedDoseChip.pill(.late(.stillLate(hours: 3)))
        #expect(chip == .late(hours: 3, dose: .pill))
        #expect(chip.map(Self.text) == "3 h late · Get help")
        #expect(chip?.icon == .clock)
        #expect(chip?.pageLabel == .yourPill)
        #expect(chip?.accessibilityLabel(now: Self.now, calendar: Self.calendar, locale: Self.english) == "Over 3 hours late")
    }

    @Test func `Checked in late says taken`() {
        let chip = MissedDoseChip.pill(.late(.checkedIn(hours: 4)))
        #expect(chip == .takenLate(hours: 4, dose: .pill))
        #expect(chip.map(Self.text) == "Taken 4 h late · Get help")
        #expect(chip?.icon == .clock)
        #expect(chip?.accessibilityLabel(now: Self.now, calendar: Self.calendar, locale: Self.english) == "Checked in 4 hours late")
    }

    @Test func `One missed pill drops the day to stay short`() {
        let chip = MissedDoseChip.pill(.missed(Self.missed(17...17)))
        #expect(chip.map(Self.text) == "Pill 17 missed · Get help")
        #expect(chip?.icon == .hollowRing)
        #expect(chip?.pageLabel == .pill(number: 17, day: Self.date(12, 8)))
        #expect(chip?.accessibilityLabel(now: Self.now, calendar: Self.calendar, locale: Self.english) == "Pill 17 missed yesterday")
    }

    @Test func `Two pills and a run reuse the line's words`() {
        #expect(Self.text(.pills(Self.run(16...17))) == "Pills 16 and 17 missed · Get help")
        #expect(Self.text(.pills(Self.run(14...17))) == "Pills 14 to 17 missed · Get help")
        #expect(MissedDoseChip.pills(Self.run(14...17)).pageLabel == .pills(first: 14, last: 17))
    }

    @Test func `A pack not started names the weekday, then the date`() {
        // 6 Dec 2026 is a Sunday.
        let sunday = MissedDoseChip.pill(.newPackNotStarted(due: Self.date(12, 6)))
        #expect(sunday.map(Self.text) == "Pack due Sunday · Get help")
        #expect(sunday?.pageLabel == .newPack(due: Self.date(12, 6)))
        #expect(Self.text(.packDue(Self.date(12, 1))) == "Pack due Dec 1 · Get help")
    }

    @Test func `Nothing in the slot is no chip`() {
        #expect(MissedDoseChip.pill(nil) == nil)
    }

    // MARK: The patch and ring card

    @Test func `An answered task names it`() {
        let due = Self.date(12, 7)
        let cases: [(CycleTask, String)] = [
            (.patchChange(number: 3), "Patch 3 missed · Get help"),
            (.patchOff, "Patch off missed · Get help"),
            (.newPatch, "New patch missed · Get help"),
            (.ringOut, "Ring out missed · Get help"),
            (.newRing, "New ring missed · Get help"),
            (.ringIn, "New ring missed · Get help"),
        ]
        for (task, words) in cases {
            let chip = MissedDoseChip.cycle(.answered(task: task, dueDay: due), late: nil, method: .patch)
            #expect(chip.map(Self.text) == words)
            #expect(chip?.icon == .hollowRing)
            #expect(chip?.pageLabel == task.pageLabel(due: due))
        }
    }

    @Test func `A task logged late counts days`() {
        let due = Self.date(12, 8)
        let one = MissedDoseChip.cycle(.late(task: .ringOut, days: 1, dueDay: due), late: nil, method: .ring)
        #expect(one.map(Self.text) == "1 day late · Get help")
        #expect(one?.icon == .clock)
        #expect(one?.accessibilityLabel(now: Self.now, calendar: Self.calendar, locale: Self.english) == "Ring out 1 day late")
        #expect(Self.text(.taskLate(.ringOut, days: 2, due: due)) == "2 days late · Get help")
    }

    @Test func `A past task outranks today's lateness`() {
        let due = Self.date(12, 7)
        let chip = MissedDoseChip.cycle(.answered(task: .patchOff, dueDay: due), late: .stillLate(hours: 3), method: .patch)
        #expect(chip == .taskMissed(.patchOff, due: due))
    }

    @Test func `Today's lateness on a patch opens your patch`() {
        let still = MissedDoseChip.cycle(.nothing, late: .stillLate(hours: 5), method: .patch)
        #expect(still.map(Self.text) == "5 h late · Get help")
        #expect(still?.pageLabel == .yourPatch)
        let logged = MissedDoseChip.cycle(.nothing, late: .checkedIn(hours: 3), method: .ring)
        #expect(logged.map(Self.text) == "3 h late · Get help")
        #expect(logged?.pageLabel == .yourRing)
    }

    @Test func `A question on show leaves the chip to today`() {
        let question = CycleTaskQuestion(task: .patchOff, dueDay: Self.date(12, 7), dayWording: .weekday, followUp: .lateLog)
        #expect(MissedDoseChip.cycle(.question(question), late: nil, method: .patch) == nil)
    }
}
#endif
