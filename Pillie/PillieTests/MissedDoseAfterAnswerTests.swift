#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// ENG-322 board 3A: the line the pill card holds for the rest of the day.
struct PillMissedLineContentTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()
    private static let english = Locale(identifier: "en")

    private static func date(_ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private static func line(
        _ pills: ClosedRange<Int>, day: Date, wording: PillQuestionDayWording
    ) -> PillMissedLineContent {
        PillMissedLineContent(
            run: PillQuestionRun(pills: pills, day: day, wording: wording),
            now: date(10, 10),
            calendar: calendar,
            locale: english
        )
    }

    @Test func `One pill missed yesterday names the pill`() {
        let line = Self.line(17...17, day: Self.date(10, 9), wording: .yesterday)
        #expect(line.text == "Pill 17 missed yesterday")
        #expect(line.pageLabel == .pill(number: 17, day: Self.date(10, 9)))
    }

    @Test func `One pill earlier in the week names the weekday`() {
        // 7 Oct 2026 is a Wednesday.
        let line = Self.line(7...7, day: Self.date(10, 7), wording: .weekday)
        #expect(line.text == "Pill 7 missed on Wednesday")
        #expect(line.pageLabel == .pill(number: 7, day: Self.date(10, 7)))
    }

    @Test func `One pill a week or more back names the date`() {
        let line = Self.line(21...21, day: Self.date(9, 30), wording: .date)
        #expect(line.text == "Pill 21 missed on Sep 30")
    }

    @Test func `Two pills name both`() {
        let line = Self.line(8...9, day: Self.date(10, 9), wording: .yesterday)
        #expect(line.text == "Pills 8 and 9 missed")
        #expect(line.pageLabel == .pills(first: 8, last: 9))
    }

    @Test func `A longer run names its ends`() {
        let line = Self.line(14...17, day: Self.date(10, 9), wording: .yesterday)
        #expect(line.text == "Pills 14 to 17 missed")
        #expect(line.pageLabel == .pills(first: 14, last: 17))
    }

    @Test func `The line stays all day and is gone the next`() {
        let answeredAt = Self.date(10, 10, hour: 9)
        #expect(PillMissedLineContent.shows(
            answeredAt: answeredAt, now: Self.date(10, 10, hour: 23), isTodayTaken: false, calendar: Self.calendar
        ))
        #expect(!PillMissedLineContent.shows(
            answeredAt: answeredAt, now: Self.date(10, 11, hour: 0), isTodayTaken: false, calendar: Self.calendar
        ))
    }

    @Test func `The line leaves once today's pill is checked in`() {
        let answeredAt = Self.date(10, 10, hour: 9)
        #expect(!PillMissedLineContent.shows(
            answeredAt: answeredAt, now: Self.date(10, 10, hour: 10), isTodayTaken: true, calendar: Self.calendar
        ))
    }
}

/// ENG-322: the one line slot under the pill card's header, and who gets it.
struct PillCardLineTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let due = Date(timeIntervalSince1970: 1_760_000_000)
    private static let missed = PillMissedLineContent(
        run: PillQuestionRun(pills: 17...17, day: due, wording: .yesterday),
        now: due,
        calendar: calendar,
        locale: Locale(identifier: "en")
    )

    @Test func `A late dose today beats both the others`() {
        let line = PillCardLine.resolve(
            late: .stillLate(hours: 3), missed: Self.missed, newPackDueDayNotStarted: Self.due
        )
        #expect(line == .late(.stillLate(hours: 3)))
        #expect(line?.coversMissedPills == false)
    }

    @Test func `The pills she said she missed beat a new pack`() {
        let line = PillCardLine.resolve(
            late: nil, missed: Self.missed, newPackDueDayNotStarted: Self.due
        )
        #expect(line == .missed(Self.missed))
        #expect(line?.coversMissedPills == true)
    }

    @Test func `A new pack that was never started takes what is left`() {
        let line = PillCardLine.resolve(late: nil, missed: nil, newPackDueDayNotStarted: Self.due)
        #expect(line == .newPackNotStarted(due: Self.due))
    }

    @Test func `Nothing to say leaves the slot empty`() {
        #expect(PillCardLine.resolve(late: nil, missed: nil, newPackDueDayNotStarted: nil) == nil)
    }
}

/// ENG-322 board 3F and 3E: the rows that reach the page with no dose named.
struct MissedDoseEntryPointTests {
    private static let english = Locale(identifier: "en")

    private static func entry(_ method: ContraceptiveMethod, country: String?) -> MissedDoseEntryPoint {
        let label = MissedDoseEntryPoint.pageLabel(for: method)
        return MissedDoseEntryPoint(
            method: method,
            sources: MissedDoseLinkTable.shipped.sources(country: country, task: label.task, language: "en"),
            country: country,
            locale: english
        )
    }

    @Test func `Each method names itself and no dose`() {
        #expect(Self.entry(.pill, country: "CA").pageLabel == .yourPill)
        #expect(Self.entry(.patch, country: "CA").pageLabel == .yourPatch)
        #expect(Self.entry(.ring, country: "CA").pageLabel == .yourRing)
    }

    @Test func `A country with a page is named in the sub-line`() {
        #expect(Self.entry(.pill, country: "CA").subtitle == "Where to check, for Canada")
        #expect(Self.entry(.patch, country: "GB").subtitle == "Where to check, for United Kingdom")
    }

    @Test func `A method with no page in that country says only where to check`() {
        // The shipped table covers CA, US, GB, AU and NZ; nothing else has a page, and
        // the CDC charts are pills only, so a US patch user reaches the no-link page.
        #expect(Self.entry(.patch, country: "US").subtitle == "Where to check")
        #expect(Self.entry(.pill, country: "FR").subtitle == "Where to check")
        #expect(Self.entry(.ring, country: nil).subtitle == "Where to check")
    }
}

/// ENG-322 board 3D: the "Where to check" row on a History day card.
@MainActor
@Suite(.serialized)
struct HistoryWhereToCheckTests {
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

    private func source(_ method: ContraceptiveMethod) throws -> HistoryMonthSource {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate("2026-10-10", hour: 12),
            method: method,
            startDate: day("2026-10-01"),
            ringInsertionDate: method == .ring ? day("2026-10-01") : nil
        )
        Self.retained.append(made)
        made.store.reminderHour = 8
        return HistoryMonthSource(store: made.store, locale: Locale(identifier: "en"))
    }

    @Test func `A missed pill day names that pill`() throws {
        try inZone {
            let source = try source(.pill)
            let missed = day("2026-10-05")
            #expect(source.store.statusForDate(missed) == .missed)
            #expect(source.dayContent(for: missed)?.whereToCheck?.label == .pill(number: 5, day: missed))
        }
    }

    @Test func `Correcting the day to taken drops the row`() throws {
        try inZone {
            let source = try source(.pill)
            let missed = day("2026-10-05")
            #expect(source.dayContent(for: missed)?.whereToCheck != nil)

            #expect(source.store.correctPastDay(on: missed, to: .taken))

            #expect(source.dayContent(for: missed)?.whereToCheck == nil)
        }
    }

    @Test func `A day she kept is never offered a page`() throws {
        try inZone {
            let source = try source(.pill)
            let taken = day("2026-10-05")
            #expect(source.store.correctPastDay(on: taken, to: .taken))
            #expect(source.dayContent(for: taken)?.whereToCheck == nil)
            // Today is never a correctable day, so it has no row either.
            #expect(source.dayContent(for: day("2026-10-10"))?.whereToCheck == nil)
        }
    }

    @Test func `A missed patch day names the task that day carried`() throws {
        try inZone {
            let source = try source(.patch)
            // Cycle day 8 is the second patch change.
            let missed = day("2026-10-08")
            #expect(source.store.statusForDate(missed) == .missed)
            #expect(source.dayContent(for: missed)?.whereToCheck?.label == .patch(number: 2, due: missed))
        }
    }

    @Test func `The switch off leaves every History day without a row`() throws {
        try inZone {
            let source = try source(.pill)
            let missed = day("2026-10-05")
            #expect(source.dayContent(for: missed)?.whereToCheck != nil)

            MissedDoseSwitch.isOn = false
            #expect(source.dayContent(for: missed)?.whereToCheck == nil)
        }
    }
}

/// ENG-322 boards 3B and 3C: what a tap on a hollow pill does, read from the store.
@MainActor
@Suite(.serialized)
struct HollowPillTapTests {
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
    private func store(checkedIn: Int, today: String = "2026-10-10") throws -> PillStore {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate(today, hour: 12),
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

    @Test func `A pill she said she missed opens the page`() throws {
        try inZone {
            // Pill 8 was never logged and she answered "Missed it" on it; pill 9 is the
            // run the card is still asking about, so only pill 8 takes a tap.
            let store = try store(checkedIn: 7)
            store.markActionAsTaken(on: day("2026-10-09"))
            #expect(store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-08")))

            #expect(store.hollowPillTaps == [7: .openPage(number: 8, day: day("2026-10-08"))])
        }
    }

    @Test func `Yesterday's pill answered Missed it opens the page`() throws {
        try inZone {
            // The flow's own state: pills 1 to 8 checked in, pill 9 asked and answered.
            let store = try store(checkedIn: 8)
            guard case .pills(let run) = store.pillQuestion else {
                Issue.record("No pill question: \(store.pillQuestion)")
                return
            }
            #expect(run.pills == 9...9)

            store.answerPillQuestion(missed: run)

            #expect(store.hollowPillTaps == [8: .openPage(number: 9, day: day("2026-10-09"))])
        }
    }

    @Test func `A day corrected in History takes the line's claim away`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            guard case .pills(let run) = store.pillQuestion else {
                Issue.record("No pill question: \(store.pillQuestion)")
                return
            }
            store.answerPillQuestion(missed: run)
            #expect(store.saidMissed(run))

            // She fixes one of the two days in History: "Pills 8 and 9 missed" is no longer true.
            #expect(store.correctPastDay(on: day("2026-10-09"), to: .taken))

            #expect(!store.saidMissed(run))
        }
    }

    @Test func `The debug link's X seeds a day already answered Missed it`() throws {
        try inZone {
            let made = try InMemoryStoreFactory.makeStore(
                now: InMemoryStoreFactory.localDate("2026-10-10", hour: 12),
                method: .pill,
                startDate: day("2026-10-01")
            )
            Self.retained.append(made)
            let store = made.store
            store.reminderHour = 8
            guard let url = URL(string: "pillie://debug/missed-dose/pill?log=TTTTTTTTXT") else {
                Issue.record("Bad URL")
                return
            }

            PillQuestionDebugLink.apply(url, store: store)

            // Ten letters, so today is pill 11 and the X is pill 9, two days back.
            let missed = Calendar.current.date(byAdding: .day, value: -2, to: store.today) ?? .distantPast
            #expect(store.missedDoseAnswer(on: missed) == .saidMissed)
            #expect(store.hollowPillTaps[8] == .openPage(number: 9, day: missed))
        }
    }

    @Test func `A pill corrected to taken in History stops taking taps`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            store.markActionAsTaken(on: day("2026-10-09"))
            #expect(store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-08")))
            #expect(store.hollowPillTaps.count == 1)

            #expect(store.correctPastDay(on: day("2026-10-08"), to: .taken))

            #expect(store.statusForDate(day("2026-10-08")) == .taken)
            #expect(store.hollowPillTaps.isEmpty)
        }
    }

    @Test func `The pills the card is already asking about take no tap`() throws {
        try inZone {
            let store = try store(checkedIn: 7)
            // Pills 8 and 9 are the open run under the white note (ENG-318).
            guard case .pills(let run) = store.pillQuestion else {
                Issue.record("No pill question: \(store.pillQuestion)")
                return
            }
            #expect(run.pills == 8...9)
            #expect(store.hollowPillTaps.isEmpty)
        }
    }

    @Test func `A pill the question let go asks again on a tap`() throws {
        try inZone {
            // Pills 1 to 9 in a row with no check-in: too many for the white note
            // (ENG-318 board 1F), so each takes a tap instead.
            let store = try store(checkedIn: 0)
            #expect(store.pillQuestion == .none)

            let taps = store.hollowPillTaps
            #expect(taps.count == 9)
            guard case .askAgain(let run) = taps[7] else {
                Issue.record("Pill 8 does not ask again: \(String(describing: taps[7]))")
                return
            }
            #expect(run.pills == 8...8)
            #expect(run.day == day("2026-10-08"))
            #expect(run.wording == .weekday)
        }
    }

    @Test func `Took it on a tapped-again pill fills it and counts it`() throws {
        try inZone {
            let store = try store(checkedIn: 0)
            guard case .askAgain(let run) = store.hollowPillTaps[7] else {
                Issue.record("Pill 8 does not ask again")
                return
            }

            // The note's "Took it" goes through the store's one answer path.
            store.answerPillQuestion(tookThem: run)

            #expect(store.statusForDate(day("2026-10-08")) == .taken)
            #expect(store.missedDoseAnswer(on: day("2026-10-08")) == .saidTaken)
            #expect(store.gardenDays(after: DayStamp(day("2026-10-07")))
                .first { $0.day == DayStamp(day("2026-10-08")) }?.kind == .onTrack)
            // The pill is no longer hollow, so it is out of the map.
            #expect(store.hollowPillTaps[7] == nil)
        }
    }

    @Test func `A pill still inside its window takes no tap`() throws {
        try inZone {
            // Today is pill 10 and the reminder is at 08:00, so pill 9's window
            // closes tomorrow morning: yesterday is never tappable at noon.
            let store = try store(checkedIn: 8)
            #expect(store.statusForDate(day("2026-10-09")) == .missed)
            #expect(store.hollowPillTaps[8] == nil)
        }
    }

    @Test func `A finished pack takes no taps past its last day`() throws {
        try inZone {
            // 21+7 from 1 Oct ends 28 Oct; by 20 Nov every day is behind it.
            let store = try store(checkedIn: 0, today: "2026-11-20")
            #expect(store.hollowPillTaps.keys.allSatisfy { $0 < 28 })
        }
    }

    @Test func `The switch off leaves every pill inert`() throws {
        try inZone {
            let store = try store(checkedIn: 0)
            #expect(!store.hollowPillTaps.isEmpty)

            MissedDoseSwitch.isOn = false
            #expect(store.hollowPillTaps.isEmpty)
        }
    }
}
#endif

