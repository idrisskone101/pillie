//
//  MissedDoseFoundationTests.swift
//  PillieTests
//

#if DEBUG
import Foundation
import SwiftData
import Testing

@testable import Pillie

/// ENG-313: the facts the missed dose question reads, called the way Home will call them.
@MainActor
@Suite(.serialized)
struct MissedDoseFoundationTests {
    /// SwiftData resets models once a container deallocates; stores built mid-test stand in for later launches.
    private static var retained: [Any] = []

    private func inZone(_ identifier: String, _ body: () throws -> Void) rethrows {
        let original = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: identifier)!
        defer {
            NSTimeZone.default = original
            InMemoryStoreFactory.resetClockAndDefaults()
        }
        try body()
    }

    private func day(_ iso: String) -> Date {
        Calendar.current.startOfDay(for: InMemoryStoreFactory.localDate(iso, hour: 12))
    }

    private func setNow(_ iso: String, hour: Int = 12, minute: Int = 0) {
        PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate(iso, hour: hour, minute: minute))
    }

    /// A pack started on `start`; it is `hour`:`minute` on `now`, reminder at `reminderHour`:00.
    private func fixture(
        method: ContraceptiveMethod = .pill,
        regimen: PillPack.PillRegimenPreset = .twentyOneSeven,
        start: String = "2026-10-01",
        now: String,
        hour: Int = 12,
        minute: Int = 0,
        reminderHour: Int = 8
    ) throws -> InMemoryStoreFixture {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate(now, hour: hour, minute: minute),
            method: method,
            regimen: regimen,
            startDate: day(start)
        )
        made.store.reminderHour = reminderHour
        Self.retained.append(made)
        return made
    }

    private func relaunch(_ fixture: InMemoryStoreFixture) -> PillStore {
        let store = PillStore(modelContext: fixture.context)
        Self.retained.append(store)
        return store
    }

    // MARK: - Installs from before ENG-313

    @Test func aDayFromBeforeTheUpdateReadsUnaskedAndUnknown() throws {
        try inZone("America/Toronto") {
            let made = try fixture(now: "2026-10-07")
            // A record exactly as an older build wrote it: none of the new fields set.
            let old = PillDay(date: day("2026-10-03"), status: .taken, actionType: .pillActive, pack: made.pack)
            old.takenAt = InMemoryStoreFactory.localDate("2026-10-03", hour: 9)
            made.context.insert(old)
            try made.context.save()

            let store = relaunch(made)

            #expect(store.missedDoseAnswer(on: day("2026-10-03")) == .none)
            #expect(store.checkInLateness(on: day("2026-10-03")) == nil)
            // A missed day with no record at all is unasked too, never read as an answer.
            #expect(store.statusForDate(day("2026-10-04")) == .missed)
            #expect(store.missedDoseAnswer(on: day("2026-10-04")) == .none)
            #expect(store.checkInLateness(on: day("2026-10-04")) == nil)
            #expect(made.pack.scheduledStartDay == nil)
            #expect(made.pack.dueDay == made.pack.startDate)
        }
    }

    // MARK: - Answers

    @Test func anAnswerOnADayWithNoRecordKeepsTheDaysStatus() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: "2026-10-07").store

            #expect(store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-05")))

            #expect(store.missedDoseAnswer(on: day("2026-10-05")) == .saidMissed)
            #expect(store.statusForDate(day("2026-10-05")) == .missed)
            #expect(store.checkInLateness(on: day("2026-10-05")) == nil)
        }
    }

    @Test func answersSurviveRelaunchAReminderTimeChangeAndANewPack() throws {
        try inZone("America/Toronto") {
            let made = try fixture(now: "2026-10-29")
            made.store.markActionAsTaken(on: day("2026-10-06"))
            made.store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-05"))
            made.store.recordMissedDoseAnswer(.saidTaken, on: day("2026-10-06"))

            made.store.changeReminderTime(hour: 21, minute: 30)
            made.store.startNewPack()
            try made.context.save()
            let store = relaunch(made)

            #expect(store.activePack?.packNumber == 2)
            #expect(store.missedDoseAnswer(on: day("2026-10-05")) == .saidMissed)
            #expect(store.missedDoseAnswer(on: day("2026-10-06")) == .saidTaken)
            #expect(store.statusForDate(day("2026-10-06")) == .taken)
        }
    }

    @Test func aHistoryCorrectionToTakenClearsMissedItAndToMissedLeavesTheAnswer() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: "2026-10-07").store
            store.markActionAsTaken(on: day("2026-10-04"))
            store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-03"))
            store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-04"))
            store.recordMissedDoseAnswer(.saidTaken, on: day("2026-10-05"))

            #expect(store.correctPastDay(on: day("2026-10-03"), to: .taken))
            #expect(store.correctPastDay(on: day("2026-10-04"), to: .unlogged))
            #expect(store.correctPastDay(on: day("2026-10-05"), to: .taken))

            #expect(store.missedDoseAnswer(on: day("2026-10-03")) == .none)
            #expect(store.missedDoseAnswer(on: day("2026-10-04")) == .saidMissed)
            #expect(store.missedDoseAnswer(on: day("2026-10-05")) == .saidTaken)
            // A correction is not a check-in: how late it came is unknown.
            #expect(store.checkInLateness(on: day("2026-10-04")) == nil)
        }
    }

    @Test func resettingThePackClearsOnlyThatPacksAnswers() throws {
        try inZone("America/Toronto") {
            let made = try fixture(now: "2026-10-29")
            let store = made.store
            store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-05"))
            store.startNewPack()
            setNow("2026-10-31")
            store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-30"))
            #expect(store.missedDoseAnswer(on: day("2026-10-30")) == .saidMissed)
            let secondPack = try #require(store.activePack)

            #expect(store.startNewProtocol(
                method: .pill,
                regimen: .twentyOneSeven,
                customRegimen: nil,
                cycleDay: 1,
                preserveHistory: false
            ))

            #expect(secondPack.days.allSatisfy { $0.missedDoseAnswer == .none })
            #expect(made.pack.days.first { $0.date == day("2026-10-05") }?.missedDoseAnswer == .saidMissed)
        }
    }

    @Test func aSugarPillABreakDayADayBeforeInstallAndADayAheadHoldNoAnswer() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: "2026-10-27").store
            store.appActivatedDate = day("2026-10-03")

            #expect(store.dueAction(on: day("2026-10-23"))?.type == .pillSugar)
            #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-23")))
            #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-02")))
            #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-28")))
            #expect(store.missedDoseAnswer(on: day("2026-10-23")) == .none)
            #expect(store.missedDoseAnswer(on: day("2026-10-02")) == .none)
        }
        try inZone("America/Toronto") {
            let store = try fixture(regimen: .twentyOneOnly, now: "2026-10-27").store
            #expect(store.dueAction(on: day("2026-10-23"))?.type == .pillBreak)
            #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-23")))
        }
    }

    @Test func aPatchTaskDayHoldsAnAnswerAndAWearingDayDoesNot() throws {
        try inZone("America/Toronto") {
            let store = try fixture(method: .patch, now: "2026-10-10").store

            #expect(store.dueAction(on: day("2026-10-08"))?.type == .patchChange)
            #expect(store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-08")))
            #expect(store.missedDoseAnswer(on: day("2026-10-08")) == .saidMissed)
            #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-09")))
        }
    }

    // MARK: - The new cycle's due day

    /// ENG-321: "Not" on a new patch or new ring question writes its answer on the day after
    /// the cycle's last, which the schedule reads as `.noData` because nothing was genuinely
    /// due there. Only that one day opens; the wrapped predictions past it stay shut.
    @Test func theNewCycleDueDayHoldsAnAnswerAndTheWrappedDaysPastItDoNot() throws {
        for method in [ContraceptiveMethod.patch, .ring] {
            try inZone("America/Toronto") {
                // 1 Oct is cycle day 1, so the new patch or ring was due 29 Oct. 19 Nov is the
                // same cycle wrapped round again: a prediction, never a day of hers.
                let store = try fixture(method: method, start: "2026-10-01", now: "2026-11-25").store
                #expect(store.statusForDate(day("2026-10-29")) == .noData)

                #expect(store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-29")))

                #expect(store.missedDoseAnswer(on: day("2026-10-29")) == .saidMissed)
                // The answer's record is `.upcoming`, which pins nothing: History is unchanged.
                #expect(store.statusForDate(day("2026-10-29")) == .noData)
                #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-10-30")))
                #expect(!store.recordMissedDoseAnswer(.saidMissed, on: day("2026-11-19")))
                #expect(store.missedDoseAnswer(on: day("2026-11-19")) == .none)
            }
        }
    }

    // MARK: - Lateness

    @Test func aCheckInAtTwoHoursFiftyNineStoresTwoInToronto() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: "2026-10-07", hour: 10, minute: 59).store
            store.markTodayAsTaken()

            #expect(store.checkInLateness(on: day("2026-10-07")) == CheckInLateness(hours: 2, timeZoneChanged: false))

            // A later reminder time change never rewrites it.
            store.changeReminderTime(hour: 6, minute: 0)
            #expect(store.checkInLateness(on: day("2026-10-07"))?.hours == 2)
        }
    }

    @Test func aCheckInAtTwoHoursFiftyNineStoresTwoInGMT() throws {
        try inZone("GMT") {
            let store = try fixture(now: "2026-12-07", hour: 10, minute: 59).store
            store.markTodayAsTaken()

            #expect(store.checkInLateness(on: day("2026-12-07")) == CheckInLateness(hours: 2, timeZoneChanged: false))
        }
    }

    /// Home never logs before the live day's reminder, but a check-in ahead of it is on time, never negative.
    @Test func aCheckInBeforeTheReminderIsZeroHoursLate() {
        let reminder = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(CheckInLateness.hours(from: reminder, to: reminder.addingTimeInterval(-600)) == 0)
        #expect(CheckInLateness.hours(from: reminder, to: reminder.addingTimeInterval(3 * 3600 - 1)) == 2)
        #expect(CheckInLateness.hours(from: reminder, to: reminder.addingTimeInterval(3 * 3600)) == 3)
    }

    /// Clocks fall back at 2:00 AM on 1 Nov 2026 in Toronto. 8:00 PM EDT to 3:30 AM EST is
    /// 8 h 30 min of real time, though the wall clock says 7 h 30 min.
    @Test func aCheckInAcrossTheDaylightSavingEndCountsRealHours() throws {
        try inZone("America/Toronto") {
            let store = try fixture(start: "2026-10-15", now: "2026-11-01", hour: 3, minute: 30, reminderHour: 20).store
            store.refreshDayContextIfNeeded()
            #expect(store.today == day("2026-10-31"))

            store.markTodayAsTaken()

            #expect(store.checkInLateness(on: day("2026-10-31")) == CheckInLateness(hours: 8, timeZoneChanged: false))
        }
    }

    @Test func aPatchCaughtUpLateStoresItsHours() throws {
        try inZone("America/Toronto") {
            let store = try fixture(method: .patch, now: "2026-10-09", hour: 9, minute: 30).store
            #expect(store.openCatchUp?.date == day("2026-10-08"))

            store.logCatchUp()

            #expect(store.checkInLateness(on: day("2026-10-08"))?.hours == 25)
            store.undoCatchUp()
            #expect(store.checkInLateness(on: day("2026-10-08")) == nil)
        }
    }

    /// 8:00 AM reminder in Toronto (12:00 UTC). She lands in London, where the reminder keeps
    /// its moment at 1:00 PM, and checks in at 00:30 on 7 Oct there (23:30 UTC), still 6 Oct's
    /// dose: 11 hours from the reminder that rang.
    @Test func aCheckInAfterMidnightInANewTimeZoneStoresTheRightHours() throws {
        try inZone("America/Toronto") {
            let made = try fixture(now: "2026-10-06", hour: 17)
            let store = made.store

            NSTimeZone.default = TimeZone(identifier: "Europe/London")!
            store.refreshDayContextIfNeeded()
            #expect(store.reminderHour == 13)
            setNow("2026-10-07", hour: 0, minute: 30)
            store.refreshDayContextIfNeeded()
            #expect(store.today == day("2026-10-06"))

            store.markTodayAsTaken()

            #expect(store.checkInLateness(on: day("2026-10-06")) == CheckInLateness(hours: 11, timeZoneChanged: false))
            setNow("2026-10-07", hour: 14)
            store.refreshDayContextIfNeeded()
            store.markTodayAsTaken()
            #expect(store.checkInLateness(on: day("2026-10-07")) == CheckInLateness(hours: 1, timeZoneChanged: false))
        }
    }

    // MARK: - Pack due day

    @Test func aNewPackStartedLateKeepsTheDayItWasDue() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: "2026-11-03").store
            store.startNewPack()

            let pack = try #require(store.activePack)
            #expect(pack.startDate == day("2026-11-03"))
            #expect(pack.dueDay == day("2026-10-29"))
        }
    }

    @Test func aNewPackStartedOnTimeIsDueTheDayItStarted() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: "2026-10-29").store
            store.startNewPack()

            let pack = try #require(store.activePack)
            #expect(pack.startDate == day("2026-10-29"))
            #expect(pack.dueDay == pack.startDate)
        }
    }

    // MARK: - Switch

    @Test func theSwitchIsOnUntilADebugLinkTurnsItOff() {
        UserDefaults.standard.removeObject(forKey: MissedDoseSwitch.storageKey)
        defer { UserDefaults.standard.removeObject(forKey: MissedDoseSwitch.storageKey) }
        #expect(MissedDoseSwitch.isOn)

        MissedDoseSwitch.open(URL(string: "pillie://debug/missed-dose?switch=off")!)
        #expect(!MissedDoseSwitch.isOn)
        MissedDoseSwitch.open(URL(string: "pillie://debug/missed-dose")!)
        #expect(!MissedDoseSwitch.isOn)
        MissedDoseSwitch.open(URL(string: "pillie://debug/missed-dose?switch=on")!)
        #expect(MissedDoseSwitch.isOn)
    }
}
#endif
