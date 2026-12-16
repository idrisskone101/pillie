//
//  TodayPillCommitTests.swift
//  PillieTests
//

import XCTest

@testable import Pillie

// The Xcode 27 beta aborts hosted tests when an app-module class deallocates during
// a test, so stores, containers, recorders, and telemetry live for the process.
@MainActor private var retainedForProcessLifetime: [Any] = []

@MainActor
final class TodayPillCommitTests: XCTestCase {
    override func tearDown() {
        InMemoryStoreFactory.resetClockAndDefaults()
        super.tearDown()
    }

    private struct Harness {
        let store: PillStore
        let recorder: CompletionRecorder
        let defaults: UserDefaults
        let telemetry: ProductAnalyticsTelemetry
        let now: Date

        func commit(_ pick: TodayPillPick, pickedAt: Date? = nil) {
            TodayPillCommit.run(
                OnboardingDraft(pick: pick, pickedAt: pickedAt ?? now),
                store: store,
                now: now,
                defaults: defaults,
                telemetry: telemetry
            )
        }
    }

    private func makeHarness(now: Date, reminderHour: Int, name: String = #function) throws -> Harness {
        let fixture = try InMemoryStoreFactory.makeStore(now: now)
        fixture.store.reminderHour = reminderHour
        let recorder = CompletionRecorder()
        let suite = "TodayPillCommitTests.\(name)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let telemetry = ProductAnalyticsTelemetry(
            analytics: recorder,
            isPlus: { false },
            attribution: StubAnalyticsAttribution()
        )
        retainedForProcessLifetime.append(contentsOf: [fixture, recorder, defaults, telemetry] as [Any])
        return Harness(store: fixture.store, recorder: recorder, defaults: defaults, telemetry: telemetry, now: now)
    }

    private func pick(_ index: Int, _ answer: TodayPillPick.Answer?, _ regimen: PillPack.PillRegimenPreset = .twentyOneSeven) -> TodayPillPick {
        TodayPillPick(pack: PackChoice(preset: regimen), dayIndex: index, answer: answer)!
    }

    private func day(_ offset: Int, from date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: date))!
    }

    func testTakenBeforeAnEveningReminderLogsTheTappedPillInTheOpenWindow() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .taken))

        let store = harness.store
        XCTAssertEqual(store.today, day(-1, from: now))
        XCTAssertEqual(store.currentDayIndex + 1, 12)
        XCTAssertTrue(store.isTodayTaken)
        XCTAssertEqual(store.currentStreak, 1)
        XCTAssertEqual(harness.recorder.completions, [.onboarding])

        PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 30))
        store.refreshDayContextIfNeeded()
        XCTAssertEqual(store.currentDayIndex + 1, 13)
        XCTAssertFalse(store.isTodayTaken)
    }

    func testCommitRecordsTheInstallOnceAndKeepsTheFirstDate() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .notYet))
        XCTAssertEqual(FirstReminderInstall.date(in: harness.defaults), now)

        let later = InMemoryStoreFactory.localDate("2026-09-28", hour: 9, minute: 0)
        FirstReminderInstall.record(at: later, in: harness.defaults)
        XCTAssertEqual(FirstReminderInstall.date(in: harness.defaults), now)

        TodayPillCommit.clear(from: harness.defaults)
        XCTAssertEqual(FirstReminderInstall.date(in: harness.defaults), now, "Today reads it after onboarding clears its keys")
    }

    func testTakenAfterAMorningReminderLogsTodayAndAsksForTheNextPillTomorrow() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 8)

        harness.commit(pick(11, .taken))

        XCTAssertEqual(harness.store.today, day(0, from: now))
        XCTAssertEqual(harness.store.currentDayIndex + 1, 12)
        XCTAssertTrue(harness.store.isTodayTaken)
        XCTAssertEqual(harness.store.currentStreak, 1)
    }

    /// Set up at 8:03 PM on an 8 AM reminder, she says she took today's pill. Setup is no
    /// check-in, so Home reads "Taken today": no setup time and never "Taken 12 h late".
    func testTakenAtSetupHoursAfterTheReminderIsNeverLate() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 3)
        let harness = try makeHarness(now: now, reminderHour: 8)

        harness.commit(pick(11, .taken))

        let store = harness.store
        XCTAssertTrue(store.isTodayTaken)
        XCTAssertNil(store.takenAt(on: store.today), "Home reads \"Taken today\", not the setup time")
        XCTAssertNil(store.checkIn(on: store.today))
        XCTAssertNil(MissedDoseLateLine.resolve(
            standing: store.doseStanding(on: store.today),
            checkIn: store.checkIn(on: store.today),
            reminder: store.reminderClock.reminder(on: store.today),
            grace: .threeHours,
            now: now
        ))
    }

    /// Set up at 8:03 PM on an 8 AM reminder with "Not yet", then checked in on Home. That
    /// morning's reminder came before Pillie did, so the check-in has no reminder to be late from.
    func testACheckInOnTheDaySetUpAfterTheReminderIsNeverLate() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 3)
        let harness = try makeHarness(now: now, reminderHour: 8)
        harness.commit(pick(11, .notYet))

        PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 10))
        harness.store.markTodayAsTaken()

        let checkIn = try XCTUnwrap(harness.store.checkIn(on: harness.store.today))
        XCTAssertNil(checkIn.lateness)
    }

    func testNotYetBeforeAnEveningReminderMakesTonightsWindowTheTappedPill() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)
        let store = harness.store

        harness.commit(pick(11, .notYet))

        XCTAssertEqual(store.pack.cycleDayIndex(on: day(0, from: now)) + 1, 12)
        XCTAssertNotEqual(store.statusForDate(day(0, from: now)), .taken)
        XCTAssertEqual(store.statusForDate(day(-1, from: now)), .taken, "the open window is pill 11, already behind the user")
        XCTAssertTrue(harness.recorder.completions.isEmpty)

        PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 30))
        store.refreshDayContextIfNeeded()
        XCTAssertEqual(store.currentDayIndex + 1, 12)
        XCTAssertEqual(store.todayDueAction?.cycleDay, 12)
        XCTAssertFalse(store.isTodayTaken)
    }

    func testNotYetAfterAnEveningReminderIsDueNow() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 21, minute: 5)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .notYet))

        XCTAssertEqual(harness.store.currentDayIndex + 1, 12)
        XCTAssertEqual(harness.store.todayDueAction?.cycleDay, 12)
        XCTAssertFalse(harness.store.isTodayTaken)
        XCTAssertEqual(harness.store.currentStreak, 0)
    }

    func testFirstPillNotYetBeforeTheReminderStartsTheFirstLiveDayNow() throws {
        for regimen in [PillPack.PillRegimenPreset.twentyOneSeven, .everyDay] {
            let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
            let harness = try makeHarness(now: now, reminderHour: 20, name: "firstPill.\(regimen.rawValue)")
            let store = harness.store

            harness.commit(pick(0, .notYet, regimen))

            XCTAssertEqual(store.pack.startDate, day(0, from: now), "\(regimen)")
            XCTAssertEqual(store.today, day(0, from: now), "\(regimen)")
            XCTAssertNotNil(store.scheduleSnapshot(for: store.today), "\(regimen)")
            XCTAssertEqual(store.todayDueAction?.cycleDay, 1, "\(regimen)")
            XCTAssertEqual(store.currentDayIndex + 1, 1, "\(regimen)")
            XCTAssertFalse(store.isTodayTaken, "\(regimen)")
            XCTAssertFalse(store.isTodayHandled, "\(regimen)")
            XCTAssertEqual(store.currentStreak, 0, "\(regimen)")
        }
    }

    func testPillFreeDayAnchorsOnTodayWithoutLogging() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(23, nil, .twentyOneOnly))

        XCTAssertEqual(harness.store.pack.pillRegimen, .twentyOneOnly)
        XCTAssertEqual(harness.store.pack.cycleDayIndex(on: day(0, from: now)) + 1, 24)
        XCTAssertTrue(harness.recorder.completions.isEmpty)
    }

    func testTakenSugarPillLogsTheDoseWithoutStartingAStreak() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(23, .taken))

        XCTAssertEqual(harness.store.currentDayIndex + 1, 24)
        XCTAssertTrue(harness.store.isTodayTaken)
        XCTAssertEqual(harness.store.currentStreak, 0)
        XCTAssertEqual(harness.recorder.completions, [.onboarding])
    }

    func testRepeatedCommitsConvergeAndReportTheDoseOnce() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 8)
        let store = harness.store
        let today = day(0, from: now)

        harness.commit(pick(11, .taken))
        harness.commit(pick(11, .taken))
        XCTAssertEqual(store.currentDayIndex + 1, 12)
        XCTAssertEqual(store.pack.days.filter { Calendar.current.isDate($0.date, inSameDayAs: today) }.count, 1)
        XCTAssertEqual(store.currentStreak, 1)
        XCTAssertEqual(harness.recorder.completions, [.onboarding])

        harness.commit(pick(0, .notYet))
        XCTAssertEqual(store.currentDayIndex + 1, 1)
        XCTAssertNotEqual(store.statusForDate(today), .taken)

        harness.commit(pick(11, .taken))
        XCTAssertTrue(store.isTodayTaken)
        XCTAssertEqual(store.currentStreak, 1)
        XCTAssertEqual(harness.recorder.completions, [.onboarding])
    }

    func testASecondPassWithANewReminderTimeMovesTheAnchorButReportsOnce() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)
        let store = harness.store

        harness.commit(pick(11, .taken))
        XCTAssertEqual(store.today, day(-1, from: now))

        store.reminderHour = 9
        harness.commit(pick(11, .taken))

        XCTAssertEqual(store.today, day(0, from: now))
        XCTAssertEqual(store.currentDayIndex + 1, 12)
        XCTAssertTrue(store.isTodayTaken)
        XCTAssertEqual(harness.recorder.completions, [.onboarding])
    }

    func testEveryPackSheetPresetSavesIntoTheSchedule() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let expected: [(PillPack.PillRegimenPreset, PackRegimen)] = [
            (.twentyOneSeven, PackRegimen(activeDays: 21, breakDays: 7)),
            (.twentyOneOnly, PackRegimen(activeDays: 21, breakDays: 7, breakKind: .noPills)),
            (.twentyFourFour, PackRegimen(activeDays: 24, breakDays: 4)),
            (.twentySixTwo, PackRegimen(activeDays: 26, breakDays: 2)),
            (.everyDay, PackRegimen(activeDays: 28, breakDays: 0)),
            (.twentyOneFour, PackRegimen(activeDays: 21, breakDays: 4, breakKind: .noPills)),
        ]

        for (preset, regimen) in expected {
            let harness = try makeHarness(now: now, reminderHour: 20, name: "\(#function).\(preset.rawValue)")

            harness.commit(pick(0, .notYet, preset))

            XCTAssertEqual(harness.store.pack.pillRegimen, preset, "\(preset)")
            XCTAssertEqual(harness.store.pack.regimen, regimen, "\(preset)")
        }
    }

    func testATakenPickFromYesterdayCommitsTheNextPillUnlogged() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let now = InMemoryStoreFactory.localDate("2026-09-28", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 8)

        harness.commit(pick(11, .taken), pickedAt: pickedAt)

        let store = harness.store
        XCTAssertEqual(store.currentDayIndex + 1, 13)
        XCTAssertFalse(store.isTodayTaken)
        XCTAssertEqual(store.statusForDate(day(-1, from: now)), .taken)
        XCTAssertTrue(harness.recorder.completions.isEmpty)
    }

    func testANotYetPickFromYesterdayMakesTonightTheNextPill() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let now = InMemoryStoreFactory.localDate("2026-09-28", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .notYet), pickedAt: pickedAt)

        let store = harness.store
        XCTAssertEqual(store.pack.cycleDayIndex(on: day(0, from: now)) + 1, 13)
        XCTAssertEqual(store.statusForDate(day(-1, from: now)), .taken)
        XCTAssertTrue(harness.recorder.completions.isEmpty)
    }

    func testANotYetPickAfterTheReminderIsStillTheOpenPillPastMidnight() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-10-06", hour: 23, minute: 30)
        let now = InMemoryStoreFactory.localDate("2026-10-07", hour: 0, minute: 10)
        let harness = try makeHarness(now: now, reminderHour: 21)

        harness.commit(pick(11, .notYet), pickedAt: pickedAt)

        let store = harness.store
        let pickedDay = day(0, from: pickedAt)
        XCTAssertEqual(store.today, pickedDay)
        XCTAssertEqual(store.currentDayIndex + 1, 12)
        XCTAssertEqual(store.statusForDate(pickedDay), .upcoming)
        XCTAssertFalse(store.isTodayTaken)
    }

    func testANotYetPickWhoseReminderFiresBeforeContinueIsDueNow() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-09-27", hour: 19, minute: 50)
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 10)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .notYet), pickedAt: pickedAt)

        let store = harness.store
        XCTAssertEqual(store.today, day(0, from: now))
        XCTAssertEqual(store.currentDayIndex + 1, 12)
        XCTAssertEqual(store.statusForDate(day(0, from: now)), .upcoming)
    }

    func testCrossingTheReminderBeforeContinueMovesToTheNextPill() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-09-27", hour: 19, minute: 50)
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 20, minute: 10)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .taken), pickedAt: pickedAt)

        let store = harness.store
        XCTAssertEqual(store.currentDayIndex + 1, 13)
        XCTAssertFalse(store.isTodayTaken)
        XCTAssertTrue(harness.recorder.completions.isEmpty)
    }

    func testARollPastThePackEndStartsTheNextPack() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let now = InMemoryStoreFactory.localDate("2026-09-28", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 8)

        harness.commit(pick(27, .taken), pickedAt: pickedAt)

        XCTAssertEqual(harness.store.currentDayIndex + 1, 1)
    }

    func testCustomPackSavesItsOwnRegimenIntoTheSchedule() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 20)
        let custom = PackChoice(PackRegimen(activeDays: 88, breakDays: 3))

        harness.commit(try XCTUnwrap(TodayPillPick(pack: custom, dayIndex: 60, answer: .notYet)))

        XCTAssertEqual(harness.store.pack.pillRegimen, .custom)
        XCTAssertEqual(harness.store.pack.regimen, PackRegimen(activeDays: 88, breakDays: 3))
        XCTAssertEqual(harness.store.pack.cycleDayIndex(on: now), 60)
    }

    func testContinueOnAPickRestoredDaysLaterKeepsTheDayItNamed() throws {
        let pickedAt = InMemoryStoreFactory.localDate("2026-09-27", hour: 12, minute: 24)
        let now = InMemoryStoreFactory.localDate("2026-09-29", hour: 12, minute: 24)
        let harness = try makeHarness(now: now, reminderHour: 8)
        pick(11, .taken).save(to: harness.defaults, at: pickedAt)

        // Resumed two days later, step 7 restores the pick and Continue saves it again unchanged.
        try XCTUnwrap(TodayPillPick.load(from: harness.defaults)).save(to: harness.defaults)
        TodayPillCommit.run(
            try XCTUnwrap(OnboardingDraft<TodayPillPick>.load(from: harness.defaults)),
            store: harness.store,
            now: now,
            defaults: harness.defaults,
            telemetry: harness.telemetry
        )

        XCTAssertEqual(harness.store.currentDayIndex + 1, 14)
        XCTAssertFalse(harness.store.isTodayTaken)
    }

    /// Pill 12 is logged in onboarding on 27 Sep; Home's button logs pills 13 and 14 after the next two reminders.
    func testAPillLoggedInOnboardingStillReachesTheReviewAskAfterTwoCheckInsOnHome() throws {
        let now = InMemoryStoreFactory.localDate("2026-09-27", hour: 21, minute: 5)
        let harness = try makeHarness(now: now, reminderHour: 20)

        harness.commit(pick(11, .taken))

        XCTAssertFalse(harness.store.reviewAskStreakIsReady(defaults: harness.defaults))

        for iso in ["2026-09-28", "2026-09-29"] {
            PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate(iso, hour: 21, minute: 5))
            harness.store.refreshDayContextIfNeeded()
            harness.store.markTodayAsTaken()
        }

        XCTAssertEqual(harness.store.currentStreak, 3)
        XCTAssertTrue(harness.store.reviewAskStreakIsReady(defaults: harness.defaults))
    }
}

private final class CompletionRecorder: AnalyticsTracking {
    private(set) var completions: [AnalyticsSource?] = []

    func track(
        _ event: AnalyticsEvent,
        source: AnalyticsSource?,
        step: AnalyticsStep?,
        stepIndex: Int?,
        screen: AnalyticsScreen?,
        plan: AnalyticsPlan?,
        result: AnalyticsResult?,
        setting: AnalyticsSetting?,
        acquisitionSource: AcquisitionSource?,
        isPlus: Bool?,
        hasBlockingSelection: Bool?,
        interventionCount: Int?,
        shakeCount: Int?,
        trialWarningDay: Int?,
        trialEndCohort: TrialEndPaywallCohort?,
        titleCustomized: Bool?,
        bodyCustomized: Bool?,
        retryTitleCustomized: Bool?,
        retryBodyCustomized: Bool?,
    ) {
        if event == .todayActionCompleted {
            completions.append(source)
        }
    }
}
