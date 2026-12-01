//
//  HomeCountdownProgressTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

struct HomeCountdownProgressTests {
    private let english = Locale(identifier: "en_US")
    private let reminderTime = "8:00 PM"

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ day: Int, month: Int = 9, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    /// The live day is Monday 28 September 2026; it is 10 PM, past the 8 PM reminder.
    private func progress(
        _ method: RoutineDialMethod,
        day: Int,
        taken: Bool = false,
        late: Bool = false,
        missed: Set<Int> = [],
        caughtUp: [Int: Bool] = [:],
        now: Date? = nil
    ) -> HomeCountdownProgress {
        HomeCountdownProgress(
            method: method,
            cycleDay: day,
            isTodayTaken: taken,
            standing: late ? .late(until: date(29, hour: 20)) : .upcoming,
            misses: Dictionary(uniqueKeysWithValues: missed.map { ($0, .pending) })
                .merging(caughtUp.mapValues { .caughtUp(onLiveDay: $0) }) { _, caught in caught },
            reminderHour: 20,
            reminderMinute: 0,
            today: date(28),
            now: now ?? date(28, hour: 22),
            calendar: calendar
        )
    }

    /// Title, tag, the big word or day count, the line under the count, and the button.
    private func card(_ progress: HomeCountdownProgress) -> [String?] {
        let tag: String = switch progress.tag(reminderTime: reminderTime, locale: english) {
        case .next(let text): "next: \(text)"
        case .due: "due"
        case .late(let text): "late: \(text)"
        case .overdue(let text): "overdue: \(text)"
        case .logged(let text): "logged: \(text)"
        }
        let headline = progress.headline(locale: english)
        return [
            progress.title(locale: english),
            tag,
            headline ?? progress.dayCount(locale: english),
            headline == nil ? progress.countdownLine(locale: english) : nil,
            progress.actionLabel(locale: english),
        ]
    }

    private func marks(_ progress: HomeCountdownProgress) -> [HomeCountdownProgress.Mark] {
        progress.milestones.map(\.mark)
    }

    private func labels(_ progress: HomeCountdownProgress) -> [String] {
        progress.milestones.map { progress.label($0.label, locale: english) }
    }

    private func focus(_ progress: HomeCountdownProgress) -> Int? {
        progress.milestones.first(where: \.isFocus)?.cycleDay
    }

    // MARK: Patch

    @Test func `Patch day 1 before anything is logged asks to apply patch 1 from the pouch`() {
        let putOn = progress(.patch, day: 1)

        #expect(putOn.state == .due(.putOnPatch))
        #expect(card(putOn) == ["Patch 1 of 3", "due", "Today", nil, "Apply patch 1"])
        #expect(putOn.dial == .due)
        #expect(putOn.photo == .patchPouch)
        #expect(putOn.tone == .due)
        #expect(marks(putOn) == [.current, .upcoming, .upcoming, .rest, .upcoming])
        #expect(labels(putOn) == ["Patch 1", "Patch 2", "Patch 3", "Off", "New pack"])
    }

    @Test func `A logged patch is sage with the green ring and counts seven days down`() {
        let on = progress(.patch, day: 1, taken: true)

        #expect(on.state == .logged(.putOnPatch))
        #expect(card(on) == ["Patch 1 of 3", "logged: On today", "7 days", "until you change it", nil])
        #expect(on.dial == .logged)
        #expect(on.photo == .patch)
        #expect(on.tone == .done)
        #expect(on.nextTaskDate == date(5, month: 10, hour: 20))
        #expect(marks(on) == [.current, .upcoming, .upcoming, .rest, .upcoming])
    }

    @Test func `Patch on with nothing to do fills one bead per day worn`() {
        let wearing = progress(.patch, day: 11)

        #expect(wearing.state == .wearing)
        #expect(card(wearing) == ["Patch 2 of 3", "next: Oct 2 · 8:00 PM", "4 days", "until you change it", nil])
        #expect(wearing.dial == .beads(count: 7, passed: 3))
        #expect(wearing.photo == .patch)
        #expect(wearing.tone == .done)
        #expect(marks(wearing) == [.done, .current, .upcoming, .rest, .upcoming])
        #expect(focus(wearing) == 8)
    }

    @Test func `One day left reads day, not days`() {
        #expect(card(progress(.patch, day: 14))[2] == "1 day")
    }

    @Test func `A change day shows the new patch in its pouch inside the dark ring`() {
        let change = progress(.patch, day: 15)

        #expect(card(change) == ["Patch 3 of 3", "due", "Today", nil, "Change to patch 3"])
        #expect(change.dial == .due)
        #expect(change.photo == .patchPouch)
        #expect(marks(change) == [.done, .done, .current, .rest, .upcoming])
    }

    @Test func `An untaken change past the reminder is amber until the next reminder`() {
        let late = progress(.patch, day: 15, late: true)

        #expect(late.state == .late(.changePatch(3), endsTomorrow: true))
        #expect(card(late) == ["Patch 3 of 3", "late: Until tomorrow 8:00 PM", "Late", nil, "Change to patch 3"])
        #expect(late.dial == .late)
        #expect(late.tone == .late)
        #expect(marks(late) == [.done, .done, .late, .rest, .upcoming])

        let afterMidnight = progress(.patch, day: 15, late: true, now: date(29, hour: 1))
        #expect(afterMidnight.tag(reminderTime: reminderTime, locale: english) == .late("Until 8:00 PM"))
    }

    @Test func `The day after an unlogged change reads overdue and still logs the change`() {
        let missed = progress(.patch, day: 16, missed: [15])

        #expect(missed.state == .missed(.changePatch(3)))
        #expect(card(missed) == ["Patch 3 of 3", "overdue: Was due yesterday", "Overdue", nil, "Change to patch 3"])
        #expect(missed.dial == .overdue)
        #expect(missed.photo == .patchPouch)
        #expect(missed.tone == .late)
        #expect(marks(missed) == [.done, .done, .overdue, .rest, .upcoming])
        #expect(focus(missed) == 15)
    }

    @Test func `A missed change stays overdue until the off day, with the due date after the first day`() {
        for day in 16...21 {
            #expect(progress(.patch, day: day, missed: [15]).state == .missed(.changePatch(3)), "day \(day)")
        }
        let later = progress(.patch, day: 18, missed: [15])
        #expect(card(later) == ["Patch 3 of 3", "overdue: Was due Sep 25", "Overdue", nil, "Change to patch 3"])

        let offDay = progress(.patch, day: 22, late: true, missed: [15])
        #expect(offDay.state == .late(.takeOffPatch, endsTomorrow: true))
        #expect(marks(offDay) == [.done, .done, .overdue, .late, .upcoming])
    }

    @Test func `A change logged late reads logged that day and wearing after`() {
        let caughtUp = progress(.patch, day: 17, caughtUp: [15: true])
        #expect(caughtUp.state == .logged(.changePatch(3)))
        #expect(card(caughtUp) == ["Patch 3 of 3", "logged: On today", "5 days", "until you take it off", nil])
        #expect(marks(caughtUp) == [.done, .done, .current, .rest, .upcoming])

        let nextDay = progress(.patch, day: 18, caughtUp: [15: false])
        #expect(nextDay.state == .wearing)
        #expect(nextDay.dial == .beads(count: 7, passed: 3))
        #expect(card(nextDay) == ["Patch 3 of 3", "next: Oct 2 · 8:00 PM", "4 days", "until you take it off", nil])
    }

    @Test func `A missed ring removal stays overdue through the ring-free week`() {
        for day in 23...28 {
            #expect(progress(.ring, day: day, missed: [22]).state == .missed(.ringOut), "day \(day)")
        }
        let missed = progress(.ring, day: 25, missed: [22])
        #expect(card(missed) == ["Ring in", "overdue: Was due Sep 25", "Overdue", nil, "Remove ring"])
        #expect(missed.photo == .ring)
        #expect(progress(.ring, day: 29, late: true, missed: [22]).state == .late(.newRingIn, endsTomorrow: true))
    }

    @Test func `The catch-up window runs from the day after a task to the day before the next`() {
        #expect((1...30).map { CatchUpWindow.taskDay(on: $0, method: .patch) } == [
            nil, 1, 1, 1, 1, 1, 1,
            nil, 8, 8, 8, 8, 8, 8,
            nil, 15, 15, 15, 15, 15, 15,
            nil, 22, 22, 22, 22, 22, 22,
            nil, nil,
        ])
        #expect((1...30).map { CatchUpWindow.taskDay(on: $0, method: .ring) } == [nil] + Array(repeating: 1, count: 20)
            + [nil] + Array(repeating: 22, count: 6) + [nil, nil])
    }

    @Test func `The take-off day shows the worn patch, then the pouch waits for the week off`() {
        let takeOff = progress(.patch, day: 22)
        #expect(card(takeOff) == ["Patch 3 of 3", "due", "Today", nil, "Remove patch 3"])
        #expect(takeOff.photo == .patch)
        #expect(marks(takeOff) == [.done, .done, .done, .current, .upcoming])

        let off = progress(.patch, day: 22, taken: true)
        #expect(card(off) == ["Patch-free week", "logged: Off today", "7 days", "until a new patch", nil])
        #expect(off.photo == .patchPouch)
        #expect(off.tone == .done)
    }

    @Test func `A missed removal reads overdue the next day`() {
        let missed = progress(.patch, day: 23, missed: [22])

        #expect(card(missed) == ["Patch 3 of 3", "overdue: Was due yesterday", "Overdue", nil, "Remove patch 3"])
        #expect(missed.photo == .patch)
        #expect(marks(missed) == [.done, .done, .done, .overdue, .upcoming])
    }

    @Test func `The patch-free week is lavender with seven beads and the pouch on the dish`() {
        let free = progress(.patch, day: 24)

        #expect(free.state == .offWeek)
        #expect(card(free) == ["Patch-free week", "next: Oct 3 · 8:00 PM", "5 days", "until a new patch", nil])
        #expect(free.dial == .beads(count: 7, passed: 2))
        #expect(free.photo == .patchPouch)
        #expect(free.tone == .rest)
        #expect(marks(free) == [.done, .done, .done, .rest, .upcoming])
        #expect(focus(free) == 22)
    }

    @Test func `New pack day is coral and its button applies patch 1`() {
        let over = progress(.patch, day: 29)

        #expect(over.state == .newCycleDue(.putOnPatch))
        #expect(card(over) == ["New pack", "due", "Today", nil, "Apply patch 1"])
        #expect(over.dial == .due)
        #expect(over.photo == .patchPouch)
        #expect(over.tone == .due)
        #expect(marks(over) == [.done, .done, .done, .done, .current])
        #expect(progress(.patch, day: 31, late: true).state == .newCycleDue(.putOnPatch))
    }

    // MARK: Ring

    @Test func `Ring day 1 asks for a new ring from its pouch`() {
        let putIn = progress(.ring, day: 1)

        #expect(card(putIn) == ["New ring", "due", "Today", nil, "Insert a new ring"])
        #expect(putIn.photo == .ringPouch)
        #expect(marks(putIn) == [.current, .rest, .upcoming])
        #expect(labels(putIn) == ["In", "Out", "Back in"])
    }

    @Test func `A logged ring counts three weeks down`() {
        let inserted = progress(.ring, day: 1, taken: true)

        #expect(inserted.state == .logged(.ringIn))
        #expect(card(inserted) == ["Ring in", "logged: In today", "21 days", "until it comes out", nil])
        #expect(inserted.dial == .logged)
        #expect(inserted.photo == .ring)
    }

    @Test func `Ring day 10 fills nine of twenty-one beads`() {
        let wearing = progress(.ring, day: 10)

        #expect(card(wearing) == ["Ring in", "next: Oct 10 · 8:00 PM", "12 days", "until it comes out", nil])
        #expect(wearing.dial == .beads(count: 21, passed: 9))
        #expect(wearing.tone == .done)
        #expect(marks(wearing) == [.current, .rest, .upcoming])
    }

    @Test func `The out day shows the ring and its button removes it`() {
        let out = progress(.ring, day: 22)
        #expect(card(out) == ["Ring in", "due", "Today", nil, "Remove ring"])
        #expect(out.photo == .ring)
        #expect(marks(out) == [.done, .current, .upcoming])

        let late = progress(.ring, day: 22, late: true)
        #expect(card(late) == ["Ring in", "late: Until tomorrow 8:00 PM", "Late", nil, "Remove ring"])
        #expect(marks(late) == [.done, .late, .upcoming])
    }

    @Test func `Once the ring is out the new one waits in its pouch through the week off`() {
        let out = progress(.ring, day: 22, taken: true)
        #expect(card(out) == ["Ring-free week", "logged: Out today", "7 days", "until it goes back in", nil])
        #expect(out.photo == .ringPouch)

        let free = progress(.ring, day: 24)
        #expect(card(free) == ["Ring-free week", "next: Oct 3 · 8:00 PM", "5 days", "until it goes back in", nil])
        #expect(free.dial == .beads(count: 7, passed: 2))
        #expect(free.photo == .ringPouch)
        #expect(free.tone == .rest)
        #expect(marks(free) == [.done, .rest, .upcoming])
    }

    @Test func `Day 29 keeps the reinsert loggable and late like any other task`() {
        let back = progress(.ring, day: 29, late: true)

        #expect(back.state == .late(.newRingIn, endsTomorrow: true))
        #expect(card(back) == ["New ring", "late: Until tomorrow 8:00 PM", "Late", nil, "Insert a new ring"])
        #expect(back.photo == .ringPouch)
        #expect(marks(back) == [.done, .done, .late])
    }

    @Test func `After day 29 the ring waits for a new cycle instead of reading overdue`() {
        let over = progress(.ring, day: 30, missed: [29])

        #expect(over.state == .newCycleDue(.newRingIn))
        #expect(card(over) == ["New ring", "due", "Today", nil, "Insert a new ring"])
        #expect(marks(over) == [.done, .done, .current])
    }

    @Test func `A missed insertion reads overdue the next day`() {
        let missed = progress(.ring, day: 2, missed: [1])

        #expect(card(missed) == ["New ring", "overdue: Was due yesterday", "Overdue", nil, "Insert a new ring"])
        #expect(missed.photo == .ringPouch)
        #expect(marks(missed) == [.overdue, .rest, .upcoming])
    }
}
