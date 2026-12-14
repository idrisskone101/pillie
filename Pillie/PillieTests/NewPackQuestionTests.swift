#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// ENG-320: the words on the pill card when a new pack was due and never started.
struct NewPackNoteContentTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()
    private static let english = Locale(identifier: "en")

    private static func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)) ?? .distantPast
    }

    private static func content(due: Date, now: Date) -> NewPackNoteContent {
        NewPackNoteContent(dueDay: due, now: now, calendar: calendar, locale: english)
    }

    @Test func `A pack due yesterday names the weekday and reads "yesterday" on the tag`() {
        // 1 Nov 2026 is a Sunday.
        let content = Self.content(due: Self.date(11, 1), now: Self.date(11, 2))
        #expect(content.question == "Did you start your new pack on Sunday?")
        #expect(content.yes == "Yes, on Sunday")
        #expect(content.no == "Not on Sunday")
        #expect(content.dueTag == "Was due yesterday")
        #expect(content.pageLabel == .newPack(due: Self.date(11, 1)))
    }

    @Test func `A pack due earlier in the week names the weekday everywhere`() {
        let content = Self.content(due: Self.date(11, 1), now: Self.date(11, 6))
        #expect(content.question == "Did you start your new pack on Sunday?")
        #expect(content.dueTag == "Was due Sunday")
        #expect(
            NewPackNoteContent.lineText(
                dueDay: Self.date(11, 1), now: Self.date(11, 6), calendar: Self.calendar, locale: Self.english
            ) == "New pack was due Sunday"
        )
    }

    @Test func `A pack due a week or more back names the date`() {
        let content = Self.content(due: Self.date(11, 1), now: Self.date(11, 8))
        #expect(content.question == "Did you start your new pack on Nov 1?")
        #expect(content.yes == "Yes, on Nov 1")
        #expect(content.dueTag == "Was due Nov 1")
        #expect(
            NewPackNoteContent.lineText(
                dueDay: Self.date(11, 1), now: Self.date(11, 8), calendar: Self.calendar, locale: Self.english
            ) == "New pack was due Nov 1"
        )
    }

    @Test func `The page label names the due day the way the card does`() {
        let label = MissedDosePageLabel.newPack(due: Self.date(11, 1))
        #expect(
            label.text(now: Self.date(11, 2), calendar: Self.calendar, locale: Self.english)
                == "New pack · due Sunday"
        )
        #expect(label.hero == .pack)
    }
}

/// ENG-320: when the card asks about a new pack that was due, and what each answer writes.
@MainActor
@Suite(.serialized)
struct NewPackQuestionTests {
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

    /// A pack from 1 Oct with every hormone pill checked in, read at `now`. A 21+7 pack ends
    /// on 28 Oct, so its next pack is due 29 Oct and nothing else is left to ask about.
    private func store(
        _ now: Date,
        regimen: PillPack.PillRegimenPreset = .twentyOneSeven,
        activeDays: Int = 21,
        installedOn install: String? = nil
    ) throws -> PillStore {
        let made = try InMemoryStoreFactory.makeStore(
            now: now,
            method: .pill,
            regimen: regimen,
            startDate: day("2026-10-01")
        )
        Self.retained.append(made)
        let store = made.store
        store.reminderHour = 8
        if let install { store.appActivatedDate = day(install) }
        for pill in stride(from: 1, through: activeDays, by: 1) {
            store.markActionAsTaken(on: day(String(format: "2026-10-%02d", pill)))
        }
        return store
    }

    private func at(_ iso: String, _ hour: Int) -> Date {
        InMemoryStoreFactory.localDate(iso, hour: hour)
    }

    @Test func `The morning after the due day the card asks about the new pack`() throws {
        try inZone {
            let store = try store(at("2026-10-30", 9))
            #expect(store.pillQuestion == .newPack(dueDay: day("2026-10-29")))
            #expect(store.asksAboutNewPack)
            #expect(store.newPackDueDayNotStarted == nil)
        }
    }

    @Test func `Seven days after the due day it still asks, and on the eighth it stops`() throws {
        try inZone {
            #expect(try store(at("2026-11-05", 9)).pillQuestion == .newPack(dueDay: day("2026-10-29")))
            let later = try store(at("2026-11-06", 9))
            #expect(later.isRefillDue)
            #expect(later.pillQuestion == .none)
            #expect(!later.asksAboutNewPack)
        }
    }

    @Test func `On the due day itself nothing is asked yet`() throws {
        try inZone {
            let store = try store(at("2026-10-29", 9))
            #expect(store.isRefillDue)
            #expect(store.pillQuestion == .none)
        }
    }

    @Test func `Yes five days later takes pills 1 to 5 and leaves pill 6 for today`() throws {
        try inZone {
            let store = try store(at("2026-11-03", 9))
            #expect(store.pillQuestion == .newPack(dueDay: day("2026-10-29")))
            let streakBefore = store.currentStreak

            store.answerNewPackQuestion(startedOn: day("2026-10-29"))

            #expect(store.pack.startDate == day("2026-10-29"))
            #expect(store.pack.dueDay == day("2026-10-29"))
            #expect(!store.isRefillDue)
            for taken in ["2026-10-29", "2026-10-30", "2026-10-31", "2026-11-01", "2026-11-02"] {
                #expect(store.statusForDate(day(taken)) == .taken)
                #expect(store.missedDoseAnswer(on: day(taken)) == .saidTaken)
            }
            #expect(store.pack.regimen.day(atIndex: store.currentDayIndex).number == 6)
            #expect(store.statusForDate(day("2026-11-03")) != .taken)
            #expect(store.pillQuestion == .none)
            // The streak and the garden count the back-dated days (4F).
            #expect(store.currentStreak > streakBefore)
            let garden = store.gardenDays(after: DayStamp(day("2026-10-28")))
                .filter { $0.day < DayStamp(day("2026-11-03")) }
            #expect(garden.map(\.kind) == [.onTrack, .onTrack, .onTrack, .onTrack, .onTrack])
        }
    }

    @Test func `Yes the morning after leaves no check-in time on the due day`() throws {
        try inZone {
            let store = try store(at("2026-10-30", 9))

            store.answerNewPackQuestion(startedOn: day("2026-10-29"))

            #expect(store.statusForDate(day("2026-10-29")) == .taken)
            #expect(store.checkedInAt(on: day("2026-10-29")) == nil)
            #expect(store.pack.regimen.day(atIndex: store.currentDayIndex).number == 2)
        }
    }

    @Test func `Not keeps the due day, answers it and leaves the line`() throws {
        try inZone {
            let store = try store(at("2026-10-30", 9))

            store.answerNewPackQuestion(notStartedOn: day("2026-10-29"))

            #expect(store.missedDoseAnswer(on: day("2026-10-29")) == .saidMissed)
            #expect(store.pillQuestion == .none)
            #expect(store.newPackDueDayNotStarted == day("2026-10-29"))
            #expect(!store.asksAboutNewPack)
            // The pack has not started, so the day it was due reads blank, not missed.
            #expect(store.statusForDate(day("2026-10-29")) == .noData)
        }
    }

    @Test func `Not then pill 1 two days later starts the pack that day and keeps the due day`() throws {
        try inZone {
            let store = try store(at("2026-10-30", 9))
            store.answerNewPackQuestion(notStartedOn: day("2026-10-29"))

            PillieClock.setFixedNowForTesting(at("2026-11-01", 9))
            store.startNewPack()
            store.markTodayAsTaken()

            #expect(store.pack.startDate == day("2026-11-01"))
            #expect(store.pack.dueDay == day("2026-10-29"))
            #expect(store.statusForDate(day("2026-11-01")) == .taken)
            // Neither the due day nor the days after it are asked about again.
            #expect(store.pillQuestion == .none)
            #expect(store.newPackDueDayNotStarted == nil)
        }
    }

    @Test func `A pack with sugar pills and a short pack both name their own due day`() throws {
        try inZone {
            let sugar = try store(at("2026-10-30", 9), regimen: .twentyFourFour, activeDays: 24)
            #expect(sugar.pillQuestion == .newPack(dueDay: day("2026-10-29")))

            let short = try store(at("2026-10-30", 9), regimen: .twentyOneFour, activeDays: 21)
            #expect(short.pack.regimen.totalDays == 25)
            #expect(short.pillQuestion == .newPack(dueDay: day("2026-10-26")))
        }
    }

    @Test func `Installing mid-pack asks nothing until the next pack is due`() throws {
        try inZone {
            let store = try store(at("2026-10-15", 9), installedOn: "2026-10-10")
            #expect(!store.isRefillDue)
            #expect(store.pillQuestion == .none)

            PillieClock.setFixedNowForTesting(at("2026-10-30", 9))
            #expect(store.pillQuestion == .newPack(dueDay: day("2026-10-29")))
        }
    }

    @Test func `A cycle-day edit after Yes moves the start and asks nothing about its days`() throws {
        try inZone {
            let store = try store(at("2026-11-03", 9))
            store.answerNewPackQuestion(startedOn: day("2026-10-29"))

            // She started a day later than she said: today is cycle day 5, not 6.
            store.updateCycleDay(5)

            #expect(store.pack.regimen.day(atIndex: store.currentDayIndex).number == 5)
            #expect(store.pillQuestion == .none)
        }
    }

    @Test func `The switch off asks nothing and leaves no line`() throws {
        try inZone {
            let store = try store(at("2026-10-30", 9))
            MissedDoseSwitch.isOn = false
            #expect(store.pillQuestion == .none)
            #expect(store.newPackDueDayNotStarted == nil)
        }
    }
}
#endif
