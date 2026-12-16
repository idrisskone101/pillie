//
//  PlanEndTests.swift
//  PillieTests
//
//  A paid plan that stops: how RevenueCat's entitlement reads as a plan end,
//  where the reminders stop, the two notices, and the wall's title. Value
//  types and a bare `PillPack` only, on a Toronto calendar.
//

import Foundation
import Testing

@testable import Pillie

struct PlanEndDerivationTests {
    private let expiry = Date(timeIntervalSince1970: 1_797_000_000)

    @Test func `The entitlement reads as a plan end only when it stops`() {
        func end(_ isActive: Bool, _ willRenew: Bool, _ expirationDate: Date?) -> Date? {
            PlanEnd(isActive: isActive, willRenew: willRenew, expirationDate: expirationDate)?.endsAt
        }

        #expect(end(true, true, expiry) == nil, "renews")
        #expect(end(true, false, expiry) == expiry, "renewal turned off")
        #expect(end(false, false, expiry) == expiry, "ended")
        #expect(end(false, true, expiry) == expiry, "ended in billing retry")
        #expect(end(true, false, nil) == nil, "Lifetime")
        #expect(end(true, true, nil) == nil, "no expiration")
        #expect(end(false, false, nil) == nil, "never paid")
    }

    @Test func `Whichever ended last names the ending`() {
        let trialExpiry = expiry
        let later = PlanEnd(endsAt: expiry.addingTimeInterval(86_400))
        let earlier = PlanEnd(endsAt: expiry.addingTimeInterval(-86_400))

        #expect(PlusEnding(planEnd: nil, trialExpiry: trialExpiry) == .trial)
        #expect(PlusEnding(planEnd: nil, trialExpiry: nil) == .trial)
        #expect(PlusEnding(planEnd: later, trialExpiry: nil) == .plan)
        #expect(PlusEnding(planEnd: later, trialExpiry: trialExpiry) == .plan)
        #expect(PlusEnding(planEnd: PlanEnd(endsAt: trialExpiry), trialExpiry: trialExpiry) == .plan)
        #expect(PlusEnding(planEnd: earlier, trialExpiry: trialExpiry) == .trial)
    }
}

struct PlanEndPlannerTests {
    private static var retainedPacks: [PillPack] = []
    private let english = Locale(identifier: "en_US")

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func plan(
        now: Date,
        endsAt: Date?,
        reminderHour: Int = 21,
        hasEntitlement: Bool = true,
        terms: TrialEndAccessTerms = .hardPaywall,
        cohort: TrialEndPaywallCohort = .reminderOnly,
        earlyGift: EarlyGift? = nil,
        trialGranted: Bool = true
    ) -> [ReminderSchedulePlanner.Intent] {
        let pack = PillPack(method: .pill, pillRegimen: .twentyOneSeven, startDate: at(1, 0), packNumber: 1)
        Self.retainedPacks.append(pack)
        return ReminderSchedulePlanner().planReminders(
            ReminderSchedulePlanner.Input(
                now: now,
                scheduleDay: calendar.startOfDay(for: now),
                pack: pack,
                reminderHour: reminderHour,
                reminderMinute: 0,
                autoReminderIntervalMinutes: 30,
                autoReminderRetryLimit: 2,
                refillReminderThresholdDays: 5,
                patchRestockReminderThresholdPatches: 1,
                candidateDueActions: DoseScheduleEngine.nextDueActions(
                    from: now,
                    limit: ReminderSchedulePlanner.dueScanLimit,
                    pack: pack,
                    calendar: calendar
                ),
                statusByEpochDay: [:],
                smartRemindersEnabled: true,
                cycleTransitionEnabled: true,
                trialGrantDate: trialGranted ? calendar.date(from: DateComponents(year: 2026, month: 6, day: 1)) : nil,
                hasEntitlement: hasEntitlement,
                trialCohort: cohort,
                trialEndTerms: terms,
                servedBaseFireDateByDueDayEpoch: [:],
                calendar: calendar,
                earlyGift: earlyGift,
                planEnd: endsAt.map(PlanEnd.init(endsAt:))
            )
        )
    }

    private func notices(_ intents: [ReminderSchedulePlanner.Intent]) -> [ReminderSchedulePlanner.PlanEndNoticeIntent] {
        intents.compactMap { intent in
            guard case .planEndNotice(let notice) = intent else { return nil }
            return notice
        }
    }

    private func fireDates(_ intents: [ReminderSchedulePlanner.Intent]) -> [ReminderSchedulePlanner.PlanEndNoticeIntent.Kind: Date] {
        Dictionary(uniqueKeysWithValues: notices(intents).map { ($0.kind, $0.fireDate) })
    }

    @Test func `A subscriber's reminders stop where her plan ends`() {
        let endsAt = at(12, 15)
        let ending = plan(now: at(10, 7), endsAt: endsAt)
        let renewing = plan(now: at(10, 7), endsAt: nil)

        let endingReminders = ending.compactMap(\.reminderFireDate)
        #expect(!endingReminders.isEmpty)
        #expect(endingReminders.allSatisfy { $0 < endsAt })
        #expect(Set(endingReminders.map { calendar.component(.day, from: $0) }) == [10, 11])
        #expect(renewing.compactMap(\.reminderFireDate).contains { $0 > endsAt })
    }

    @Test func `The warning comes two days before at 20:00 and the note at her evening reminder`() {
        let intents = plan(now: at(10, 7), endsAt: at(12, 15))

        #expect(fireDates(intents) == [.warning: at(10, 20), .ended: at(12, 21)])
    }

    @Test func `A reminder earlier than the end leaves the note at the end itself`() {
        #expect(fireDates(plan(now: at(10, 7), endsAt: at(12, 15), reminderHour: 8))[.ended] == at(12, 15))
        #expect(fireDates(plan(now: at(10, 7), endsAt: at(12, 15), reminderHour: 15))[.ended] == at(12, 15))
    }

    @Test func `The note never comes before 09:00`() {
        let intents = plan(now: at(10, 7), endsAt: at(12, 8, 30), reminderHour: 8)

        #expect(fireDates(intents)[.ended] == at(12, 9))
    }

    @Test func `Only notices still ahead are planned`() {
        #expect(fireDates(plan(now: at(11, 9), endsAt: at(12, 15))) == [.ended: at(12, 21)])
        #expect(notices(plan(now: at(13, 9), endsAt: at(12, 15), hasEntitlement: false)).isEmpty)
    }

    @Test func `Legacy terms, a governing gift, and a renewing plan get no notices`() {
        let gift = EarlyGift(startedAt: at(1, 9))

        let legacy = plan(now: at(10, 7), endsAt: at(12, 15), terms: .legacy)
        let gifted = plan(now: at(10, 7), endsAt: at(12, 15), hasEntitlement: false, earlyGift: gift)
        let renewing = plan(now: at(10, 7), endsAt: nil)

        #expect(notices(legacy).isEmpty)
        #expect(legacy.compactMap(\.reminderFireDate).contains { $0 > at(12, 15) })
        #expect(notices(gifted).isEmpty)
        #expect(notices(renewing).isEmpty)
    }

    @Test func `An install with no trial grant keeps its reminders and hears nothing`() {
        let ungranted = plan(now: at(10, 7), endsAt: at(12, 15), trialGranted: false)

        #expect(notices(ungranted).isEmpty)
        #expect(ungranted.compactMap(\.reminderFireDate).contains { $0 > at(12, 15) })
    }

    @Test func `The notices carry her cohort and her reminder into their words`() throws {
        let reminderOnly = try #require(notices(plan(now: at(10, 7), endsAt: at(12, 15))).first { $0.kind == .ended })
        let blocker = try #require(
            notices(plan(now: at(10, 7), endsAt: at(12, 15), cohort: .blockerConfigured)).first { $0.kind == .ended }
        )
        let warning = try #require(notices(plan(now: at(10, 7), endsAt: at(12, 15))).first { $0.kind == .warning })
        let time = SettingsPresentation.time(hour: 21, minute: 0, locale: english)

        #expect(PlanEndNoticeCopy.title(for: warning, calendar: calendar, locale: english) == "Your Pillie Plus ends on Saturday")
        #expect(PlanEndNoticeCopy.body(for: warning, locale: english) == "Your daily reminders stop then. Tap to keep them.")
        #expect(PlanEndNoticeCopy.title(for: reminderOnly, calendar: calendar, locale: english) == "Your Pillie Plus ended today")
        #expect(PlanEndNoticeCopy.body(for: reminderOnly, locale: english) == "Your \(time) reminder is off now. One tap brings it back.")
        #expect(
            PlanEndNoticeCopy.body(for: blocker, locale: english)
                == "Pillie Plus ended, so your reminder and app lock are off. Tap to turn both back on."
        )
    }

    @Test func `The tap payload round-trips`() {
        for kind in ReminderSchedulePlanner.PlanEndNoticeIntent.Kind.allCases {
            #expect(PlanEndNoticeTap.kind(from: PlanEndNoticeTap.userInfo(for: kind)) == kind)
        }
        #expect(PlanEndNoticeTap.kind(from: [NotificationManager.PayloadKey.requestKind: "winback"]) == nil)
    }
}

struct PlanEndWallTests {
    private let english = Locale(identifier: "en")
    private let record = TrialEndOwnStats(blocksIntercepted: 3, dosesTaken: 11, dosesDue: 15, currentStreak: 3)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    @Test func `An ended plan retitles both hard walls and keeps the rest`() {
        let trial = ClassicPaywallStoryFactory.trialEnded(stats: .none, terms: .hardPaywall, method: .pill, locale: english)
        let plan = ClassicPaywallStoryFactory.trialEnded(stats: .none, terms: .hardPaywall, ending: .plan, method: .pill, locale: english)
        let ownTrial = ClassicPaywallStoryFactory.trialEnded(stats: record, terms: .hardPaywall, method: .pill, locale: english)
        let ownPlan = ClassicPaywallStoryFactory.trialEnded(stats: record, terms: .hardPaywall, ending: .plan, method: .pill, locale: english)

        #expect(trial.title == "Your trial has ended.")
        #expect(plan.title == "Your Pillie Plus has ended.")
        #expect(ownTrial.title == "Your Pillie Plus trial is over.")
        #expect(ownPlan.title == "Your Pillie Plus has ended.")
        #expect(plan.subtitle == trial.subtitle)
        #expect(plan.body == trial.body)
        #expect(plan.plusList == trial.plusList)
        #expect(ownPlan.subtitle == ownTrial.subtitle)
        #expect(ownPlan.body == ownTrial.body)
    }

    @Test func `Legacy returning wall keeps its welcome back`() {
        let story = ClassicPaywallStoryFactory.trialEnded(stats: .none, terms: .legacy, ending: .plan, method: .pill, locale: english)
        #expect(story.title == "Welcome back.")
    }

    @Test func `The wall reads the plan end from her access`() {
        func title(planEnd: PlanEnd?) -> String? {
            let board = HonestPaywallBoardResolver.resolve(
                access: PlusAccessState(hasEntitlement: false, trialGrantDate: date(2026, 8, 14), planEnd: planEnd),
                entry: .trialEndAutoPresent,
                trialStats: nil,
                garden: .off,
                method: .pill,
                calendar: calendar,
                now: date(2026, 12, 15),
                locale: english,
                hardPaywallEnabled: true,
                termsCohort: .postCutover
            )
            guard case .trialEnded(let story) = board?.story else { return nil }
            return story.title
        }

        #expect(title(planEnd: PlanEnd(endsAt: date(2026, 12, 14))) == "Your Pillie Plus has ended.")
        #expect(title(planEnd: nil) == "Your trial has ended.")
    }
}
