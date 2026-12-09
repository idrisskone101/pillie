//
//  LegacySunsetTests.swift
//  PillieTests
//
//  ADR 0008, 2026-12 amendment: the 7 free days a grandfathered install gets
//  before the hard wall.
//

import Foundation
import Testing

@testable import Pillie

private let english = Locale(identifier: "en_US")

private var paris: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    paris.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

/// Started Tuesday, November 17, 2026 at 18:30: the last free day is Tuesday,
/// November 24, and reminders stop at midnight into November 25.
private let sunset = LegacySunset(startedAt: date(2026, 11, 17, 18, 30))

struct LegacySunsetPhaseTests {
    @Test func `The start day has 7 days left and the last free day none`() {
        #expect(sunset.phase(calendar: paris, now: date(2026, 11, 17, 18, 30)) == .free(daysLeft: 7))
        #expect(sunset.phase(calendar: paris, now: date(2026, 11, 21, 9)) == .free(daysLeft: 3))
        #expect(sunset.phase(calendar: paris, now: date(2026, 11, 24, 23, 59)) == .free(daysLeft: 0))
    }

    @Test func `It ends at local midnight after the last free day`() {
        #expect(sunset.phase(calendar: paris, now: date(2026, 11, 25, 0, 0)) == .ended)
        #expect(sunset.phase(calendar: paris, now: date(2027, 2, 1)) == .ended)
    }

    @Test func `Last free day and access end are local midnights`() {
        #expect(sunset.lastFreeDay(calendar: paris) == date(2026, 11, 24, 0, 0))
        #expect(sunset.accessEnd(calendar: paris) == date(2026, 11, 25, 0, 0))
    }

    @Test func `A clock set before the start still reads 7 days`() {
        #expect(sunset.phase(calendar: paris, now: date(2026, 11, 16)) == .free(daysLeft: 7))
    }
}

struct LegacySunsetStartTests {
    private func state(
        cohort: TrialTermsCohort = .preCutover,
        alreadyStarted: Bool = false,
        onboarded: Bool = true,
        entitlementResolved: Bool = true,
        configurationResolved: Bool = true,
        hardPaywallEnabled: Bool = true,
        hasPlusAccess: Bool = false
    ) -> LegacySunsetStart.State {
        LegacySunsetStart.State(
            termsCohort: cohort,
            alreadyStarted: alreadyStarted,
            isOnboardingComplete: onboarded,
            isEntitlementResolved: entitlementResolved,
            isConfigurationResolved: configurationResolved,
            hardPaywallEnabled: hardPaywallEnabled,
            hasPlusAccess: hasPlusAccess
        )
    }

    @Test func `A resolved, onboarded, non-paying grandfathered install starts`() {
        #expect(LegacySunsetStart.evaluate(state()) == .start)
    }

    @Test func `Every guard suppresses with its own reason`() {
        #expect(LegacySunsetStart.evaluate(state(cohort: .postCutover)) == .suppressed(.postCutoverInstall))
        #expect(LegacySunsetStart.evaluate(state(alreadyStarted: true)) == .suppressed(.alreadyStarted))
        #expect(LegacySunsetStart.evaluate(state(onboarded: false)) == .suppressed(.stillOnboarding))
        #expect(LegacySunsetStart.evaluate(state(entitlementResolved: false)) == .suppressed(.entitlementUnresolved))
        #expect(LegacySunsetStart.evaluate(state(configurationResolved: false)) == .suppressed(.configurationUnresolved))
        #expect(LegacySunsetStart.evaluate(state(hardPaywallEnabled: false)) == .suppressed(.hardPaywallDisabled))
        #expect(LegacySunsetStart.evaluate(state(hasPlusAccess: true)) == .suppressed(.hasPlusAccess))
    }

    @Test func `A start already recorded never moves, even for a later lapse`() {
        #expect(LegacySunsetStart.evaluate(state(alreadyStarted: true, hasPlusAccess: false)) == .suppressed(.alreadyStarted))
    }
}

struct LegacySunsetTermsTests {
    @Test func `Grandfathered terms stay legacy until the sunset ends`() {
        func terms(_ phase: LegacySunset.Phase?) -> TrialEndAccessTerms {
            HardPaywallPolicy.terms(for: .preCutover, hardPaywallEnabled: true, legacySunset: phase)
        }
        #expect(terms(nil) == .legacy)
        #expect(terms(.free(daysLeft: 0)) == .legacy)
        #expect(terms(.ended) == .hardPaywall)
    }

    @Test func `The kill switch rolls an ended sunset back to legacy`() {
        #expect(HardPaywallPolicy.terms(for: .preCutover, hardPaywallEnabled: false, legacySunset: .ended) == .legacy)
    }

    @Test func `Post-cutover terms ignore the sunset`() {
        #expect(HardPaywallPolicy.terms(for: .postCutover, hardPaywallEnabled: true, legacySunset: nil) == .hardPaywall)
        #expect(HardPaywallPolicy.terms(for: .postCutover, hardPaywallEnabled: true, legacySunset: .free(daysLeft: 3)) == .hardPaywall)
    }
}

struct LegacySunsetNoticeContentTests {
    private func notice(now: Date) -> LegacySunsetNoticeContent? {
        LegacySunsetNoticeContent.make(
            sunset: sunset,
            calendar: paris,
            now: now,
            locale: english
        )
    }

    @Test func `Day 0 thanks the user and names the last free day`() throws {
        let content = try #require(notice(now: date(2026, 11, 17, 19)))
        #expect(content.tileNumber == "7")
        #expect(content.handwritten == "more days free, on us")
        #expect(content.title == "Thank you for being here from the start.")
        #expect(content.body.hasSuffix("Your reminders stay free until **Tuesday, November 24**, then continue with Pillie Plus."))
        #expect(content.freeRow == "Your reminders stay free for 7 more days")
        #expect(content.thenRow == "After that, they continue with Pillie Plus")
        #expect(content.promise == "We’ll remind you 3 days before and again on the last day.")
        #expect(content.primaryAction == "See my options")
        #expect(content.secondaryAction == "Not now")
    }

    @Test func `The last free day counts one day`() throws {
        let content = try #require(notice(now: date(2026, 11, 24, 9)))
        #expect(content.tileNumber == "1")
        #expect(content.handwritten == "more day free, on us")
        #expect(content.freeRow == "Your reminders stay free for 1 more day")
    }

    @Test func `Nothing once the sunset has ended`() {
        #expect(notice(now: date(2026, 11, 25, 9)) == nil)
    }

    @Test func `Due once, only without Plus, only during the free days`() {
        func isDue(sunset: LegacySunset?, plus: Bool = false, shown: Bool = false, now: Date = date(2026, 11, 18)) -> Bool {
            LegacySunsetNoticeContent.isDue(sunset: sunset, hasPlusAccess: plus, alreadyShown: shown, calendar: paris, now: now)
        }
        #expect(isDue(sunset: sunset))
        #expect(!isDue(sunset: sunset, shown: true))
        #expect(!isDue(sunset: sunset, plus: true))
        #expect(!isDue(sunset: nil))
        #expect(!isDue(sunset: sunset, now: date(2026, 11, 25, 9)))
    }
}

struct LegacySunsetHomeContentTests {
    private func home(_ now: Date) -> LegacySunsetHomeContent? {
        LegacySunsetHomeContent.make(sunset: sunset, calendar: paris, now: now, locale: english)
    }

    @Test func `Day 0 is calm and counts 7 days`() throws {
        let content = try #require(home(date(2026, 11, 17, 19)))
        #expect(content.chipLabel == "Free until Nov 24")
        #expect(content.markNumber == "7")
        #expect(content.urgency == .calm)
        #expect(content.title == "Free reminders end")
        #expect(content.line == "In 7 days, on Nov 24")
        #expect(content.actionTitle == "See plans")
    }

    @Test func `The last 3 days turn amber`() throws {
        let content = try #require(home(date(2026, 11, 21, 9)))
        #expect(content.urgency == .soon)
        #expect(content.markNumber == "3")
        #expect(content.line == "In 3 days, on Nov 24")
    }

    @Test func `The day before says tomorrow`() throws {
        let content = try #require(home(date(2026, 11, 23, 9)))
        #expect(content.line == "Tomorrow, on Nov 24")
        #expect(content.markNumber == "1")
    }

    @Test func `The last free day says tonight`() throws {
        let content = try #require(home(date(2026, 11, 24, 9)))
        #expect(content.urgency == .lastDay)
        #expect(content.markNumber == nil)
        #expect(content.title == "Last free day")
        #expect(content.line == "Reminders end tonight")
    }

    @Test func `Home shows nothing once it has ended`() {
        #expect(home(date(2026, 11, 25, 9)) == nil)
    }
}

struct LegacySunsetWallPresentationTests {
    private func shouldPresent(grant: Date?, terms: TrialEndAccessTerms, phase: LegacySunset.Phase?, shown: Bool = false) -> Bool {
        TrialEndPaywallAutoPresentation.shouldPresent(
            state: PlusAccessState(hasEntitlement: false, trialGrantDate: grant),
            terms: terms,
            termsCohort: .preCutover,
            entitlementResolved: true,
            alreadyShown: shown,
            legacySunset: phase,
            calendar: paris,
            now: date(2026, 11, 26)
        )
    }

    @Test func `The free days hold back the one-shot legacy wall`() {
        #expect(!shouldPresent(grant: date(2026, 6, 1), terms: .legacy, phase: .free(daysLeft: 3)))
        #expect(shouldPresent(grant: date(2026, 6, 1), terms: .legacy, phase: nil))
    }

    @Test func `An ended sunset presents the hard wall every time, grant or not`() {
        #expect(shouldPresent(grant: date(2026, 6, 1), terms: .hardPaywall, phase: .ended, shown: true))
        #expect(shouldPresent(grant: nil, terms: .hardPaywall, phase: .ended, shown: true))
        #expect(!shouldPresent(grant: nil, terms: .legacy, phase: nil))
    }

    @Test func `Trial-end content needs no grant once the sunset has ended`() throws {
        func content(phase: LegacySunset.Phase?, enabled: Bool = true) -> TrialEndPaywallContent? {
            TrialEndPaywallContent.make(
                state: PlusAccessState(hasEntitlement: false, trialGrantDate: nil),
                blockerConfigSaved: false,
                stats: .none,
                calendar: paris,
                now: date(2026, 11, 26),
                locale: english,
                hardPaywallEnabled: enabled,
                termsCohort: .preCutover,
                legacySunset: phase
            )
        }
        let wall = try #require(content(phase: .ended))
        #expect(wall.terms == .hardPaywall)
        #expect(!wall.allowsContinueFree)
        #expect(content(phase: .free(daysLeft: 2)) == nil)
        #expect(content(phase: .ended, enabled: false) == nil)
    }
}

@MainActor
struct LegacySunsetReminderPlannerTests {
    private let planner = ReminderSchedulePlanner()

    private func plan(
        now: Date,
        sunsetStart: Date?,
        hasEntitlement: Bool = false,
        winback: WinbackContext? = nil
    ) throws -> [ReminderSchedulePlanner.Intent] {
        let grant = try #require(Calendar.current.date(byAdding: .day, value: -60, to: now))
        let fixture = try InMemoryStoreFactory.makeStore(now: now, startDate: now)
        defer { withExtendedLifetime(fixture) {} }
        let store = fixture.store
        let candidateDueActions = DoseScheduleEngine.nextDueActions(
            from: now,
            limit: ReminderSchedulePlanner.dueScanLimit,
            pack: store.pack
        )
        return planner.planReminders(
            ReminderSchedulePlanner.Input(
                now: now,
                scheduleDay: store.today,
                pack: store.pack,
                reminderHour: store.reminderHour,
                reminderMinute: store.reminderMinute,
                autoReminderIntervalMinutes: store.autoReminderIntervalMinutes,
                autoReminderRetryLimit: store.autoReminderRetryLimit,
                refillReminderThresholdDays: store.refillReminderThresholdDays,
                patchRestockReminderThresholdPatches: store.patchRestockReminderThresholdPatches,
                candidateDueActions: candidateDueActions,
                statusByEpochDay: store.statusesByEpochDay(for: candidateDueActions.map(\.date)),
                snoozeOverride: nil,
                smartRemindersEnabled: false,
                cycleTransitionEnabled: true,
                trialGrantDate: grant,
                hasEntitlement: hasEntitlement,
                trialEndTerms: .legacy,
                winback: winback,
                servedBaseFireDateByDueDayEpoch: [:],
                calendar: .current,
                legacySunset: sunsetStart.map(LegacySunset.init(startedAt:))
            )
        )
    }

    private func notices(_ intents: [ReminderSchedulePlanner.Intent]) -> [ReminderSchedulePlanner.LegacySunsetNoticeIntent] {
        intents.compactMap { intent in
            if case .legacySunsetNotice(let notice) = intent { return notice }
            return nil
        }
    }

    @Test func `Three notices on day 4, the last free day, and day 8`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let calendar = Calendar.current
        let start = try #require(calendar.date(byAdding: .day, value: -2, to: now))

        let planned = notices(try plan(now: now, sunsetStart: start))

        #expect(planned.map(\.kind) == [.threeDaysLeft, .lastDay, .ended])
        let parts = planned.map { calendar.dateComponents([.month, .day, .hour, .minute], from: $0.fireDate) }
        #expect(parts.map(\.day) == [28, 31, 1])
        #expect(parts.prefix(2).map(\.hour) == [20, 10])
        #expect(planned.allSatisfy { $0.method == .pill })
    }

    @Test func `Dose reminders stop at the sunset access end`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let calendar = Calendar.current
        let start = try #require(calendar.date(byAdding: .day, value: -2, to: now))
        let accessEnd = LegacySunset(startedAt: start).accessEnd(calendar: calendar)

        let intents = try plan(now: now, sunsetStart: start)
        let reminderDates = intents.compactMap(\.reminderFireDate)

        #expect(!reminderDates.isEmpty)
        #expect(reminderDates.allSatisfy { $0 < accessEnd })
        let withoutSunset = try plan(now: now, sunsetStart: nil).compactMap(\.reminderFireDate)
        #expect(withoutSunset.contains { $0 >= accessEnd })
    }

    @Test func `Past notices drop out and Plus users get none`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let start = try #require(Calendar.current.date(byAdding: .day, value: -6, to: now))

        #expect(notices(try plan(now: now, sunsetStart: start)).map(\.kind) == [.lastDay, .ended])
        #expect(notices(try plan(now: now, sunsetStart: start, hasEntitlement: true)).isEmpty)
    }
}
