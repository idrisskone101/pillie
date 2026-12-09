//
//  EarlyGiftTests.swift
//  PillieTests
//
//  ADR 0008, 2026-12-08: early users are gifted lifetime Pillie Plus.
//

import Foundation
import Testing

@testable import Pillie

private var paris: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    paris.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

/// Handed out Tuesday, November 17, 2026 at 18:30: the last waiting day is
/// Thursday, December 17, and the gift becomes the wall at midnight into
/// December 18.
private let gift = EarlyGift(startedAt: date(2026, 11, 17, 18, 30))

struct EarlyGiftPhaseTests {
    @Test func `The start day has 30 days left and the last waiting day none`() {
        #expect(gift.phase(now: date(2026, 11, 17, 18, 30), calendar: paris) == .waiting(daysLeft: 30))
        #expect(gift.phase(now: date(2026, 11, 27, 9), calendar: paris) == .waiting(daysLeft: 20))
        #expect(gift.phase(now: date(2026, 12, 17, 23, 59), calendar: paris) == .waiting(daysLeft: 0))
    }

    @Test func `It is required from local midnight after the last waiting day`() {
        #expect(gift.phase(now: date(2026, 12, 18, 0, 0), calendar: paris) == .required)
        #expect(gift.phase(now: date(2027, 6, 1), calendar: paris) == .required)
    }

    @Test func `Last waiting day and required moment are local midnights`() {
        #expect(gift.lastWaitingDay(calendar: paris) == date(2026, 12, 17, 0, 0))
        #expect(gift.requiredAt(calendar: paris) == date(2026, 12, 18, 0, 0))
    }

    @Test func `A clock set before the start still reads 30 days`() {
        #expect(gift.phase(now: date(2026, 11, 16), calendar: paris) == .waiting(daysLeft: 30))
    }
}

struct EarlyGiftCodeTests {
    @Test func `Letters and digits make a code`() {
        #expect(EarlyGiftCode("EARLY2026")?.rawValue == "EARLY2026")
        #expect(EarlyGiftCode(offeringMetadata: ["early_gift_code": "Pillie7"])?.rawValue == "Pillie7")
    }

    @Test func `Missing, empty, or anything else is no gift`() {
        #expect(EarlyGiftCode(nil) == nil)
        #expect(EarlyGiftCode("") == nil)
        #expect(EarlyGiftCode("EARLY 2026") == nil)
        #expect(EarlyGiftCode("EARLY-2026") == nil)
        #expect(EarlyGiftCode("CODE&id=1") == nil)
        #expect(EarlyGiftCode("ÉARLY") == nil)
        #expect(EarlyGiftCode(offeringMetadata: [:]) == nil)
        #expect(EarlyGiftCode(offeringMetadata: ["early_gift_code": 42]) == nil)
    }

    @Test func `The code opens Apple's redemption page for Pillie`() {
        #expect(EarlyGiftCode("EARLY2026")?.redemptionURL.absoluteString
            == "https://apps.apple.com/redeem?ctx=offercodes&id=6759352439&code=EARLY2026")
    }
}

struct EarlyGiftStartTests {
    private func state(
        cohort: TrialTermsCohort = .preCutover,
        alreadyStarted: Bool = false,
        onboarded: Bool = true,
        entitlementResolved: Bool = true,
        configurationResolved: Bool = true,
        hardPaywallEnabled: Bool = true,
        hasGiftCode: Bool = true,
        hasPlusAccess: Bool = false
    ) -> EarlyGiftStart.State {
        EarlyGiftStart.State(
            termsCohort: cohort,
            alreadyStarted: alreadyStarted,
            isOnboardingComplete: onboarded,
            isEntitlementResolved: entitlementResolved,
            isConfigurationResolved: configurationResolved,
            hardPaywallEnabled: hardPaywallEnabled,
            hasGiftCode: hasGiftCode,
            hasPlusAccess: hasPlusAccess
        )
    }

    @Test func `A resolved, onboarded, non-paying grandfathered install with a code starts`() {
        #expect(EarlyGiftStart.evaluate(state()) == .start)
    }

    @Test func `Every guard suppresses with its own reason`() {
        #expect(EarlyGiftStart.evaluate(state(cohort: .postCutover)) == .suppressed(.postCutoverInstall))
        #expect(EarlyGiftStart.evaluate(state(alreadyStarted: true)) == .suppressed(.alreadyStarted))
        #expect(EarlyGiftStart.evaluate(state(onboarded: false)) == .suppressed(.stillOnboarding))
        #expect(EarlyGiftStart.evaluate(state(entitlementResolved: false)) == .suppressed(.entitlementUnresolved))
        #expect(EarlyGiftStart.evaluate(state(configurationResolved: false)) == .suppressed(.configurationUnresolved))
        #expect(EarlyGiftStart.evaluate(state(hardPaywallEnabled: false)) == .suppressed(.hardPaywallDisabled))
        #expect(EarlyGiftStart.evaluate(state(hasGiftCode: false)) == .suppressed(.noGiftCode))
        #expect(EarlyGiftStart.evaluate(state(hasPlusAccess: true)) == .suppressed(.hasPlusAccess))
    }
}

struct EarlyGiftClaimTests {
    @Test func `Claiming waits on Apple, then the entitlement decides`() {
        let redeeming = EarlyGiftClaim.idle.next(.claimTapped)
        #expect(redeeming == .redeeming)
        #expect(redeeming.next(.redemptionEnded(entitled: true)) == .claimed)
        #expect(redeeming.next(.redemptionEnded(entitled: false)) == .idle)
    }

    @Test func `An entitlement that turns on at any point is the claim`() {
        #expect(EarlyGiftClaim.idle.next(.entitlementActivated) == .claimed)
        #expect(EarlyGiftClaim.redeeming.next(.entitlementActivated) == .claimed)
    }

    @Test func `A claim never goes back, and stray events change nothing`() {
        #expect(EarlyGiftClaim.claimed.next(.redemptionEnded(entitled: false)) == .claimed)
        #expect(EarlyGiftClaim.claimed.next(.claimTapped) == .claimed)
        #expect(EarlyGiftClaim.idle.next(.redemptionEnded(entitled: false)) == .idle)
        #expect(EarlyGiftClaim.redeeming.next(.claimTapped) == .redeeming)
    }
}

struct EarlyGiftTermsTests {
    @Test func `Early installs keep legacy terms until the gift is required`() {
        func terms(_ phase: EarlyGift.Phase?) -> TrialEndAccessTerms {
            HardPaywallPolicy.terms(for: .preCutover, hardPaywallEnabled: true, earlyGift: phase)
        }
        #expect(terms(nil) == .legacy)
        #expect(terms(.waiting(daysLeft: 0)) == .legacy)
        #expect(terms(.required) == .hardPaywall)
    }

    @Test func `The kill switch returns a required gift to legacy`() {
        #expect(HardPaywallPolicy.terms(for: .preCutover, hardPaywallEnabled: false, earlyGift: .required) == .legacy)
    }

    @Test func `Post-cutover terms ignore the gift`() {
        #expect(HardPaywallPolicy.terms(for: .postCutover, hardPaywallEnabled: true, earlyGift: nil) == .hardPaywall)
        #expect(HardPaywallPolicy.terms(for: .postCutover, hardPaywallEnabled: true, earlyGift: .waiting(daysLeft: 3)) == .hardPaywall)
    }
}

struct EarlyGiftTrialWallTests {
    private func shouldPresent(grant: Date?, terms: TrialEndAccessTerms, phase: EarlyGift.Phase?, shown: Bool = false) -> Bool {
        TrialEndPaywallAutoPresentation.shouldPresent(
            state: PlusAccessState(hasEntitlement: false, trialGrantDate: grant),
            terms: terms,
            termsCohort: .preCutover,
            entitlementResolved: true,
            alreadyShown: shown,
            earlyGift: phase,
            calendar: paris,
            now: date(2026, 12, 20)
        )
    }

    @Test func `A gifted install never gets the trial-end paywall`() {
        #expect(!shouldPresent(grant: date(2026, 6, 1), terms: .legacy, phase: .waiting(daysLeft: 3)))
        #expect(!shouldPresent(grant: date(2026, 6, 1), terms: .hardPaywall, phase: .required))
        #expect(!shouldPresent(grant: nil, terms: .hardPaywall, phase: .required))
    }

    @Test func `Without a gift the one-shot legacy wall is unchanged`() {
        #expect(shouldPresent(grant: date(2026, 6, 1), terms: .legacy, phase: nil))
        #expect(!shouldPresent(grant: date(2026, 6, 1), terms: .legacy, phase: nil, shown: true))
        #expect(!shouldPresent(grant: nil, terms: .legacy, phase: nil))
    }
}

@MainActor
struct EarlyGiftReminderPlannerTests {
    private let planner = ReminderSchedulePlanner()

    private func plan(now: Date, giftStart: Date?, hasEntitlement: Bool = false) throws -> [ReminderSchedulePlanner.Intent] {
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
                winback: nil,
                servedBaseFireDateByDueDayEpoch: [:],
                calendar: .current,
                earlyGift: giftStart.map(EarlyGift.init(startedAt:))
            )
        )
    }

    private func notices(_ intents: [ReminderSchedulePlanner.Intent]) -> [ReminderSchedulePlanner.EarlyGiftNoticeIntent] {
        intents.compactMap { intent in
            if case .earlyGiftNotice(let notice) = intent { return notice }
            return nil
        }
    }

    @Test func `Two notices, 3 days before day 30 at 20:00 and on the first required day`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let calendar = Calendar.current
        let start = try #require(calendar.date(byAdding: .day, value: -2, to: now))

        let planned = notices(try plan(now: now, giftStart: start))

        #expect(planned.map(\.kind) == [.waiting, .required])
        let parts = planned.map { calendar.dateComponents([.month, .day, .hour, .minute], from: $0.fireDate) }
        #expect(parts.map(\.month) == [6, 6])
        #expect(parts.map(\.day) == [20, 24])
        #expect(parts.first?.hour == 20)
        #expect(parts.first?.minute == 0)
    }

    @Test func `Nothing fires on day 0`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let calendar = Calendar.current
        let planned = notices(try plan(now: now, giftStart: now))
        #expect(planned.allSatisfy { !calendar.isDate($0.fireDate, inSameDayAs: now) })
    }

    @Test func `Dose reminders stop when the gift is required`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let calendar = Calendar.current
        let start = try #require(calendar.date(byAdding: .day, value: -28, to: now))
        let requiredAt = EarlyGift(startedAt: start).requiredAt(calendar: calendar)

        let reminderDates = try plan(now: now, giftStart: start).compactMap(\.reminderFireDate)

        #expect(!reminderDates.isEmpty)
        #expect(reminderDates.allSatisfy { $0 < requiredAt })
        let withoutGift = try plan(now: now, giftStart: nil).compactMap(\.reminderFireDate)
        #expect(withoutGift.contains { $0 >= requiredAt })
    }

    @Test func `Past notices drop out and Plus members get none`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let start = try #require(Calendar.current.date(byAdding: .day, value: -28, to: now))

        #expect(notices(try plan(now: now, giftStart: start)).map(\.kind) == [.required])
        #expect(notices(try plan(now: now, giftStart: start, hasEntitlement: true)).isEmpty)
    }
}

struct EarlyGiftCopyTests {
    private let english = Locale(identifier: "en")

    @Test func `The gift screen reads the approved copy`() {
        let content = EarlyGiftContent.make(mode: .offer, locale: english)
        #expect(content.handwritten == "a little gift, for being early")
        #expect(content.title == "Thank you for being here from the start.")
        #expect(content.body == "You picked Pillie when it was brand new, and you’ve stuck with it since. That means a lot. Pillie is a paid app now, but not for you.")
        #expect(content.ticketLabel == "Your gift")
        #expect(content.ticketName == "Pillie Plus Lifetime")
        #expect(content.ticketBadge == "Free")
        #expect(content.rows == [
            "Everything in Pillie Plus, for life",
            "You’ll never be charged",
            "No subscription, nothing to cancel",
        ])
        #expect(content.note == "Apple will ask you to confirm. No charge.")
        #expect(content.claimAction == "Claim my gift")
        #expect(content.laterAction == "Later")
    }

    @Test func `The typed code line names the code`() throws {
        let code = try #require(EarlyGiftCode("EARLY2026"))
        #expect(EarlyGiftContent.typedCodeLine(code, locale: english) == "If Apple asks for a code, enter EARLY2026")
    }

    @Test func `The thank-you and the Home row read the approved copy`() throws {
        let thanks = EarlyGiftThanksContent.make(locale: english)
        #expect(thanks.handwritten == "all yours, for good")
        #expect(thanks.title == "Pillie Plus is yours for life.")
        #expect(thanks.body == "Nothing to renew and nothing to pay, ever. Thank you for helping Pillie get this far.")
        #expect(thanks.status == "Pillie Plus · Lifetime · Early member")
        #expect(thanks.action == "Back to my pack")

        let home = try #require(EarlyGiftHomeContent.make(phase: .waiting(daysLeft: 12), locale: english))
        #expect(home.title == "Your gift is waiting")
        #expect(home.line == "Lifetime Pillie Plus, free")
        #expect(home.actionTitle == "Open")
        #expect(EarlyGiftHomeContent.make(phase: .required, locale: english) == nil)
        #expect(EarlyGiftHomeContent.make(phase: nil, locale: english) == nil)
    }

    @Test func `The two notices read the approved copy`() {
        #expect(EarlyGiftNoticeCopy.title(for: .waiting, locale: english) == "Your gift is still waiting")
        #expect(EarlyGiftNoticeCopy.body(for: .waiting, locale: english) == "Lifetime Pillie Plus, free, as a thank-you for being early. Open Pillie to claim it.")
        #expect(EarlyGiftNoticeCopy.title(for: .required, locale: english) == "Claim your gift to keep your reminders")
        #expect(EarlyGiftNoticeCopy.body(for: .required, locale: english) == "Pillie Plus is yours for life, free. It takes one tap.")
    }

    @Test func `German reads German`() {
        let german = Locale(identifier: "de")
        #expect(EarlyGiftContent.make(mode: .required, locale: german).claimAction == "Geschenk einlösen")
        #expect(EarlyGiftThanksContent.make(locale: german).title == "Pillie Plus gehört dir für immer.")
    }
}
