#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// ENG-318: the words on the pill card's white note, and the page "Missed it" opens.
struct PillQuestionNoteContentTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()
    private static let english = Locale(identifier: "en")

    private static func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)) ?? .distantPast
    }

    private static func content(_ pills: ClosedRange<Int>, day: Date, wording: PillQuestionDayWording) -> PillQuestionNoteContent {
        PillQuestionNoteContent(
            run: PillQuestionRun(pills: pills, day: day, wording: wording),
            now: date(10, 10),
            calendar: calendar,
            locale: english
        )
    }

    @Test func `One pill yesterday asks about it by number`() {
        let content = Self.content(9...9, day: Self.date(10, 9), wording: .yesterday)
        #expect(content.question == "Did you take pill 9 yesterday?")
        #expect(content.yes == "Took it")
        #expect(content.no == "Missed it")
        #expect(content.doses == 1)
        #expect(content.pageLabel == .pill(number: 9, day: Self.date(10, 9)))
    }

    @Test func `One pill earlier in the week names the weekday`() {
        // 7 Oct 2026 is a Wednesday.
        let content = Self.content(7...7, day: Self.date(10, 7), wording: .weekday)
        #expect(content.question == "Did you take pill 7 on Wednesday?")
    }

    @Test func `One pill a week or more back names the date`() {
        let content = Self.content(21...21, day: Self.date(9, 30), wording: .date)
        #expect(content.question == "Did you take pill 21 on Sep 30?")
    }

    @Test func `Two pills ask about both`() {
        let content = Self.content(8...9, day: Self.date(10, 9), wording: .yesterday)
        #expect(content.question == "Did you take pills 8 and 9?")
        #expect(content.yes == "Took both")
        #expect(content.no == "Missed a pill")
        #expect(content.doses == 2)
        #expect(content.pageLabel == .pills(first: 8, last: 9))
    }

    @Test func `A range asks about every pill and draws three icons`() {
        let content = Self.content(14...17, day: Self.date(10, 9), wording: .yesterday)
        #expect(content.question == "Did you take pills 14 to 17?")
        #expect(content.yes == "Took them all")
        #expect(content.no == "Missed a pill")
        #expect(content.doses == 3)
        #expect(content.pageLabel == .pills(first: 14, last: 17))
        #expect(
            content.pageLabel.text(now: Self.date(10, 10), calendar: Self.calendar, locale: Self.english)
                == "Pills 14 to 17"
        )
    }
}

/// ENG-318: what the answers write, read back the way Home, History and the garden read them.
@MainActor
@Suite(.serialized)
struct PillQuestionAnswerTests {
    /// SwiftData resets models once a container deallocates; fixtures outlive the test.
    private static var retained: [Any] = []

    private func inZone(_ body: () throws -> Void) rethrows {
        let original = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: "America/Toronto")!
        MissedDoseSwitch.isOn = true
        defer {
            NSTimeZone.default = original
            UserDefaults.standard.removeObject(forKey: MissedDoseSwitch.storageKey)
            InMemoryStoreFactory.resetClockAndDefaults()
        }
        try body()
    }

    private func day(_ iso: String) -> Date {
        Calendar.current.startOfDay(for: InMemoryStoreFactory.localDate(iso, hour: 12))
    }

    /// A 21+7 pack from 1 Oct, today 10 Oct at noon, pills 1 to `checkedIn` checked in.
    private func store(checkedIn: Int) throws -> PillStore {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate("2026-10-10", hour: 12),
            method: .pill,
            startDate: day("2026-10-01")
        )
        Self.retained.append(made)
        let store = made.store
        store.reminderHour = 8
        for pill in stride(from: 1, through: checkedIn, by: 1) {
            store.markActionAsTaken(on: day(String(format: "2026-10-%02d", pill)))
        }
        return store
    }

    private func run(_ store: PillStore) throws -> PillQuestionRun {
        guard case .pills(let run) = store.pillQuestion else {
            Issue.record("No pill question: \(store.pillQuestion)")
            throw CancellationError()
        }
        return run
    }

    @Test func `Two pills with no check-in make one question`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            let run = try run(store)
            #expect(run.pills == 8...9)
            #expect(run.day == day("2026-10-09"))
        }
    }

    @Test func `Took them all fills every pill and brings the streak back`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            #expect(store.currentStreak == 0)

            store.answerPillQuestion(tookThem: try run(store))

            #expect(store.statusForDate(day("2026-10-08")) == .taken)
            #expect(store.statusForDate(day("2026-10-09")) == .taken)
            #expect(store.missedDoseAnswer(on: day("2026-10-08")) == .saidTaken)
            #expect(store.missedDoseAnswer(on: day("2026-10-09")) == .saidTaken)
            #expect(store.currentStreak == 9)
            #expect(store.pillQuestion == .none)
        }
    }

    @Test func `Missed a pill answers every pill and never moves the streak`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            let before = store.currentStreak

            store.answerPillQuestion(missed: try run(store))

            #expect(store.statusForDate(day("2026-10-08")) == .missed)
            #expect(store.statusForDate(day("2026-10-09")) == .missed)
            #expect(store.missedDoseAnswer(on: day("2026-10-08")) == .saidMissed)
            #expect(store.missedDoseAnswer(on: day("2026-10-09")) == .saidMissed)
            #expect(store.currentStreak == before)
            #expect(store.pillQuestion == .none)
        }
    }

    @Test func `Missed it counts as the day's check-in for the garden only`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            let after = DayStamp(day("2026-10-07"))
            let unanswered = store.gardenDays(after: after).filter { $0.day < DayStamp(day("2026-10-10")) }
            #expect(unanswered.map(\.kind) == [.missed, .missed])

            store.answerPillQuestion(missed: try run(store))

            let answered = store.gardenDays(after: after).filter { $0.day < DayStamp(day("2026-10-10")) }
            #expect(answered.map(\.kind) == [.onTrack, .onTrack])
            // The streak still ends there, so the run under each day stays at 0.
            #expect(answered.map(\.streak) == [0, 0])
        }
    }

    @Test func `More than seven pills in a row stop the question`() throws {
        try inZone {
            // Pills 1 to 9 never checked in (board 1F).
            let store = try store(checkedIn: 0)
            #expect(store.pillQuestion == .none)
        }
    }

    @Test func `A check-in today keeps the question until the end of today`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            store.markActionAsTaken(on: day("2026-10-10"))
            #expect(try run(store).pills == 8...9)

            PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate("2026-10-11", hour: 9))
            #expect(store.pillQuestion == .none)
        }
    }

    @Test func `A day changed to not taken in History is never asked`() throws {
        try inZone {
            let store = try store(checkedIn: 8)
            // Pill 8 was checked in, then changed to not taken in History.
            #expect(store.correctPastDay(on: day("2026-10-08"), to: .unlogged))
            #expect(store.statusForDate(day("2026-10-08")) == .missed)
            // Pill 9 is still asked; the corrected pill 8 is not part of its run.
            #expect(try run(store).pills == 9...9)
        }
    }

    @Test func `The switch off asks nothing`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            MissedDoseSwitch.isOn = false
            #expect(store.pillQuestion == .none)
        }
    }
}
#endif
