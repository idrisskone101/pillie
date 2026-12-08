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
    private func notice(price: String?, now: Date) -> LegacySunsetNoticeContent? {
        LegacySunsetNoticeContent.make(
            offer: LegacySunsetOffer(sunset: sunset, earlyLifetimePrice: price),
            calendar: paris,
            now: now,
            locale: english
        )
    }

    @Test func `Day 0 thanks the user and names the last free day`() throws {
        let content = try #require(notice(price: "$34.99", now: date(2026, 11, 17, 19)))
        #expect(content.tileNumber == "8")
        #expect(content.handwritten == "more days free, on us")
        #expect(content.title == "Thank you for being here from the start.")
        #expect(content.body.hasSuffix("Your reminders stay free until **Tuesday, November 24**, then continue with Pillie Plus."))
        #expect(content.freeRow == "Your reminders stay free for 8 more days")
        #expect(content.thenRow == "After that, they continue with Pillie Plus")
        #expect(content.earlyPriceRow == "As a thank-you, lifetime is $34.99 for you")
        #expect(content.promise == "We’ll remind you 3 days before and again on the last day.")
        #expect(content.primaryAction == "See my options")
        #expect(content.secondaryAction == "Not now")
    }

    @Test func `No early price hides the lifetime row`() throws {
        let content = try #require(notice(price: nil, now: date(2026, 11, 17, 19)))
        #expect(content.earlyPriceRow == nil)
    }

    @Test func `The last free day counts one day`() throws {
        let content = try #require(notice(price: nil, now: date(2026, 11, 24, 9)))
        #expect(content.tileNumber == "1")
        #expect(content.handwritten == "more day free, on us")
        #expect(content.freeRow == "Your reminders stay free for 1 more day")
    }

    @Test func `Nothing once the sunset has ended`() {
        #expect(notice(price: "$34.99", now: date(2026, 11, 25, 9)) == nil)
    }

    @Test func `Due once, only without Plus, only during the free days`() {
        let offer = LegacySunsetOffer(sunset: sunset, earlyLifetimePrice: nil)
        func isDue(offer: LegacySunsetOffer?, plus: Bool = false, shown: Bool = false, now: Date = date(2026, 11, 18)) -> Bool {
            LegacySunsetNoticeContent.isDue(offer: offer, hasPlusAccess: plus, alreadyShown: shown, calendar: paris, now: now)
        }
        #expect(isDue(offer: offer))
        #expect(!isDue(offer: offer, shown: true))
        #expect(!isDue(offer: offer, plus: true))
        #expect(!isDue(offer: nil))
        #expect(!isDue(offer: offer, now: date(2026, 11, 25, 9)))
    }
}

struct LegacySunsetHomeContentTests {
    private func home(_ now: Date) -> LegacySunsetHomeContent? {
        LegacySunsetHomeContent.make(sunset: sunset, calendar: paris, now: now, locale: english)
    }

    @Test func `Day 0 is calm and counts today too`() throws {
        let content = try #require(home(date(2026, 11, 17, 19)))
        #expect(content.chipLabel == "Free until Nov 24")
        #expect(content.markNumber == "8")
        #expect(content.urgency == .calm)
        #expect(content.title == "Free reminders end")
        #expect(content.line == "In 7 days, on Nov 24")
        #expect(content.actionTitle == "See plans")
    }

    @Test func `The last 3 days turn amber`() throws {
        let content = try #require(home(date(2026, 11, 21, 9)))
        #expect(content.urgency == .soon)
        #expect(content.markNumber == "4")
        #expect(content.line == "In 3 days, on Nov 24")
    }

    @Test func `The day before says tomorrow`() throws {
        let content = try #require(home(date(2026, 11, 23, 9)))
        #expect(content.line == "Tomorrow, on Nov 24")
        #expect(content.markNumber == "2")
    }

    @Test func `The last free day says tonight`() throws {
        let content = try #require(home(date(2026, 11, 24, 9)))
        #expect(content.urgency == .lastDay)
        #expect(content.markNumber == "1")
        #expect(content.title == "Last free day")
        #expect(content.line == "Reminders end tonight")
    }

    @Test func `The mark counts down 8 to 1 without a repeat`() {
        let marks = (17...24).compactMap { home(date(2026, 11, $0, 9))?.markNumber }
        #expect(marks == ["8", "7", "6", "5", "4", "3", "2", "1"])
        let tiles = (17...24).compactMap { day in
            LegacySunsetNoticeContent.make(
                offer: LegacySunsetOffer(sunset: sunset, earlyLifetimePrice: nil),
                calendar: paris,
                now: date(2026, 11, day, 9),
                locale: english
            )?.tileNumber
        }
        #expect(tiles == marks)
    }

    @Test func `Home shows nothing once it has ended`() {
        #expect(home(date(2026, 11, 25, 9)) == nil)
    }
}

struct LegacySunsetBoardTests {
    private func resolve(
        entry: PaywallEntryPoint,
        now: Date,
        price: String? = "$34.99",
        design: PaywallDesign = .s3,
        hasEntitlement: Bool = false,
        grant: Date? = date(2026, 6, 1)
    ) -> HonestPaywallBoard? {
        HonestPaywallBoardResolver.resolve(
            access: PlusAccessState(hasEntitlement: hasEntitlement, trialGrantDate: grant),
            entry: entry,
            method: .pill,
            design: design,
            trialStats: nil,
            calendar: paris,
            now: now,
            locale: english,
            hardPaywallEnabled: true,
            termsCohort: .preCutover,
            legacySunset: LegacySunsetOffer(sunset: sunset, earlyLifetimePrice: price)
        )
    }

    private func story(_ board: HonestPaywallBoard?) -> ClassicPaywallTrialEndedStory? {
        guard case .classic(.trialEnded(let story)) = board?.layout else { return nil }
        return story
    }

    @Test func `The plans screen is classic with Close for every design arm`() throws {
        for design in [PaywallDesign.s3, .classic] {
            let board = try #require(resolve(entry: .legacySunset, now: date(2026, 11, 21), design: design))
            #expect(board.moment == .legacySunset(.free(daysLeft: 3)))
            #expect(board.chrome.showsClose)
            #expect(!board.chrome.showsContinueFree)
            #expect(!board.joinsDesignExperiment)
            #expect(!board.isTrialEnd)
            #expect(board.ctaVerb == .keepReminders)
            let story = try #require(story(board))
            #expect(story.title == "Keep your reminders.")
            #expect(story.subtitle == "Thank you for being an early user. Your free reminders end on November 24. Pick a Pillie Plus plan and they keep coming.")
            #expect(story.body == .chips(
                [
                    ClassicPaywallBenefitChip(label: "Daily reminders stay on", tint: .sage),
                    ClassicPaywallBenefitChip(label: "App blocking turns on", tint: .lavender),
                    ClassicPaywallBenefitChip(label: "Your history stays here", tint: .coralSoft),
                ],
                aside: "a thank-you price for early users"
            ))
        }
    }

    @Test func `No early price drops the handwritten aside`() throws {
        let story = try #require(story(resolve(entry: .legacySunset, now: date(2026, 11, 21), price: nil)))
        guard case .chips(_, let aside) = story.body else { Issue.record("expected chips"); return }
        #expect(aside == "")
    }

    @Test func `After the free days every trial-end door opens the wall`() throws {
        for entry in [PaywallEntryPoint.legacySunset, .trialEndAutoPresent, .protectionOffCard] {
            let board = try #require(resolve(entry: entry, now: date(2026, 11, 26)))
            #expect(board.moment == .legacySunset(.ended))
            #expect(!board.chrome.showsClose)
            #expect(!board.chrome.allowsInteractiveDismiss)
            #expect(board.isTrialEnd)
            #expect(board.ctaVerb == .getRemindersBack)
            let story = try #require(story(board))
            #expect(story.title == "Free reminders have ended.")
            #expect(story.subtitle.hasSuffix("Your early price is still here."))
        }
    }

    @Test func `The wall works without any trial grant`() throws {
        let board = try #require(resolve(entry: .trialEndAutoPresent, now: date(2026, 11, 26), price: nil, grant: nil))
        #expect(board.moment == .legacySunset(.ended))
        #expect(story(board)?.subtitle == "Thank you for all the time you’ve spent with Pillie. Pick a Pillie Plus plan to turn your reminders back on.")
    }

    @Test func `A Plus user sees no sunset board`() {
        #expect(resolve(entry: .legacySunset, now: date(2026, 11, 21), hasEntitlement: true) == nil)
    }
}

struct LegacySunsetCheckoutTests {
    private func checkout(verb: PaywallCTAVerb, lifetime: String?, selection: PaywallPurchaseIntent = .subscribe(.year)) -> ClassicPaywallCheckout {
        ClassicPaywallCheckoutBuilder.build(
            verb: verb,
            offerings: .fixture(
                annualDisplay: "$29.99",
                monthlyDisplay: "$4.99",
                lifetimeDisplay: lifetime,
                annual: 29.99,
                monthly: 4.99,
                lifetime: lifetime == nil ? nil : 34.99
            ),
            selection: selection,
            locale: english
        )
    }

    @Test func `The early lifetime leads, with its tag, and Year stays picked`() {
        let plans = checkout(verb: .keepReminders, lifetime: "$34.99")
        #expect(plans.tiles.map(\.intent) == [.lifetime, .subscribe(.year), .subscribe(.month)])
        #expect(plans.tiles[0].primaryLine == "$34.99, paid once")
        #expect(plans.tiles[0].tag == "Early price")
        #expect(plans.tiles[0].trailingPrice == nil)
        #expect(plans.tiles[1].primaryLine == "$2.50/mo · $29.99 a year")
        #expect(plans.tiles[1].isSelected)
        #expect(plans.selectedIntent == .subscribe(.year))
        #expect(plans.primaryCTA == "Keep my reminders · $29.99 a year")
    }

    @Test func `Each plan has its own reminders CTA`() {
        #expect(checkout(verb: .keepReminders, lifetime: "$34.99", selection: .subscribe(.month)).primaryCTA
            == "Keep my reminders · $4.99 a month")
        #expect(checkout(verb: .keepReminders, lifetime: "$34.99", selection: .lifetime).primaryCTA
            == "Keep my reminders · $34.99 once")
        #expect(checkout(verb: .getRemindersBack, lifetime: "$34.99").primaryCTA
            == "Get my reminders back · $29.99 a year")
        #expect(checkout(verb: .getRemindersBack, lifetime: nil, selection: .subscribe(.month)).primaryCTA
            == "Get my reminders back · $4.99 a month")
    }

    @Test func `Without an early price there is no lifetime tile`() {
        let plans = checkout(verb: .getRemindersBack, lifetime: nil)
        #expect(plans.tiles.map(\.intent) == [.subscribe(.year), .subscribe(.month)])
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

struct LegacySunsetNoticeCopyTests {
    private typealias Notice = ReminderSchedulePlanner.LegacySunsetNoticeIntent

    private func notice(_ kind: Notice.Kind, method: ContraceptiveMethod = .pill, early: Bool) -> Notice {
        Notice(
            kind: kind,
            fireDate: date(2026, 11, 21, 20),
            lastFreeDay: sunset.lastFreeDay(calendar: paris),
            method: method,
            mentionsEarlyPrice: early
        )
    }

    @Test func `Day 4 names the weekday and the early price only when it exists`() {
        #expect(LegacySunsetNoticeCopy.title(for: notice(.threeDaysLeft, early: true), locale: english)
            == "Your free reminders end in 3 days")
        #expect(LegacySunsetNoticeCopy.body(for: notice(.threeDaysLeft, early: true), calendar: paris, locale: english)
            == "Thank you for being with Pillie from the start. Pick a Pillie Plus plan by Tuesday to keep your reminders, at your early price.")
        #expect(LegacySunsetNoticeCopy.body(for: notice(.threeDaysLeft, early: false), calendar: paris, locale: english)
            == "Thank you for being with Pillie from the start. Pick a Pillie Plus plan by Tuesday to keep your reminders.")
    }

    @Test func `The last day says tonight`() {
        #expect(LegacySunsetNoticeCopy.title(for: notice(.lastDay, early: true), locale: english) == "Last day of free reminders")
        #expect(LegacySunsetNoticeCopy.body(for: notice(.lastDay, early: true), calendar: paris, locale: english)
            == "They end tonight. Thank you for using Pillie for this long. Pick a Pillie Plus plan to keep them coming.")
    }

    @Test func `Day 8 follows the method`() {
        #expect(LegacySunsetNoticeCopy.title(for: notice(.ended, early: true), locale: english) == "Your reminders are off")
        #expect(LegacySunsetNoticeCopy.body(for: notice(.ended, method: .ring, early: true), calendar: paris, locale: english)
            == "Your free reminders ended yesterday. Pick a Pillie Plus plan and they’re back for your next ring. Your early price is still here.")
        #expect(LegacySunsetNoticeCopy.body(for: notice(.ended, method: .patch, early: false), calendar: paris, locale: english)
            == "Your free reminders ended yesterday. Pick a Pillie Plus plan and they’re back for your next patch.")
    }
}

@MainActor
struct LegacySunsetReminderPlannerTests {
    private let planner = ReminderSchedulePlanner()

    private func plan(
        now: Date,
        sunsetStart: Date?,
        hasEntitlement: Bool = false,
        earlyPrice: Bool = true,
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
                legacySunset: sunsetStart.map(LegacySunset.init(startedAt:)),
                legacySunsetEarlyPrice: earlyPrice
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
        #expect(planned.allSatisfy { $0.mentionsEarlyPrice && $0.method == .pill })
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

    @Test func `Win-backs follow the sunset end without the expiry-day slot`() throws {
        defer { InMemoryStoreFactory.resetClockAndDefaults() }
        let now = InMemoryStoreFactory.fixedDate("2026-05-26", hour: 9)
        let start = try #require(Calendar.current.date(byAdding: .day, value: -2, to: now))
        let context = WinbackContext(daysLogged: 4, lastAppOpen: nil, slot2Arm: .control)

        let slots = try plan(now: now, sunsetStart: start, winback: context).compactMap { intent -> WinbackSlot? in
            if case .winback(let winback) = intent { return winback.slot }
            return nil
        }

        #expect(slots == [.dayAfter, .lastNote])
    }
}

struct LegacySunsetWinbackTests {
    private func plan(
        ending: WinbackEnding,
        cohort: TrialEndPaywallCohort,
        daysLogged: Int = 5,
        arm: WinbackSlot2Arm = .control
    ) -> [WinbackIntent] {
        WinbackPlanner.plan(
            WinbackPlanInput(
                now: date(2026, 11, 24, 12),
                expiry: sunset.accessEnd(calendar: paris),
                reminderHour: 21,
                reminderMinute: 0,
                cohort: cohort,
                context: WinbackContext(daysLogged: daysLogged, lastAppOpen: nil, slot2Arm: arm),
                calendar: paris,
                ending: ending
            )
        )
    }

    @Test func `Free reminders ending skips slot 1 and every app-lock line`() {
        let intents = plan(ending: .freeRemindersEnded, cohort: .blockerConfigured)
        #expect(intents.map(\.slot) == [.dayAfter, .lastNote])
        #expect(intents.map(\.variant) == [.freeRemindersEnded, .days])
    }

    @Test func `Slot 2 says the free reminders ended, slot 4 thanks a newcomer plainly`() {
        let intents = plan(ending: .freeRemindersEnded, cohort: .reminderOnly, daysLogged: 1)
        #expect(intents.map(\.variant) == [.freeRemindersEnded, .new])
        #expect(WinbackCopy.body(for: intents[0], locale: english) == "Your free reminders have ended. Tap to bring them back.")
        #expect(WinbackCopy.titleKey(slot: .dayAfter, variant: .freeRemindersEnded, reminderHour: 21) == "notification.winback.slot2.title")
    }

    @Test func `The challenger arm keeps its own line`() {
        #expect(plan(ending: .freeRemindersEnded, cohort: .reminderOnly, arm: .challenger).map(\.variant) == [.notAReminder, .days])
    }

    @Test func `A trial ending keeps all three slots and the blocker lines`() {
        #expect(plan(ending: .trialEnded, cohort: .blockerConfigured).map(\.variant) == [.blocker, .blocker, .blocker])
    }
}
