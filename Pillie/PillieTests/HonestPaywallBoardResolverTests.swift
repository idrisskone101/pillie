//
//  HonestPaywallBoardResolverTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

struct HonestPaywallBoardResolverTests {
    private let english = Locale(identifier: "en")

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Paris")!
        return cal
    }

    private func date(
        _ year: Int, _ month: Int, _ day: Int,
        _ hour: Int = 12
    ) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour
        ))!
    }

    private func resolve(
        grant: Date?,
        hasEntitlement: Bool = false,
        entry: PaywallEntryPoint,
        trialStats: TrialEndOwnStats? = nil,
        plants: GrowingPlants? = nil,
        now: Date,
        termsCohort: TrialTermsCohort? = nil
    ) -> HonestPaywallBoard? {
        HonestPaywallBoardResolver.resolve(
            access: PlusAccessState(hasEntitlement: hasEntitlement, trialGrantDate: grant),
            entry: entry,
            trialStats: trialStats,
            plants: plants,
            calendar: calendar,
            now: now,
            locale: english,
            hardPaywallEnabled: true,
            termsCohort: termsCohort
        )
    }

    @Test func `Entitled user gets no board`() {
        let board = resolve(
            grant: nil,
            hasEntitlement: true,
            entry: .settingsSubscription,
            now: date(2026, 7, 20)
        )
        #expect(board == nil)
    }

    @Test func `Trial end hard paywall uses locked chrome and the returning story`() {
        let board = resolve(
            grant: date(2026, 8, 14, 0),
            entry: .trialEndAutoPresent,
            now: date(2026, 8, 29),
            termsCohort: .postCutover
        )
        #expect(board?.moment == .trialEnded(.hardPaywall))
        #expect(board?.isTrialEnd == true)
        #expect(board?.chrome == HonestPaywallChrome(
            showsClose: false,
            allowsInteractiveDismiss: false,
            showsContinueFree: false
        ))
        guard case .trialEnded(let story) = board?.story else {
            Issue.record("Expected the trial-ended story")
            return
        }
        #expect(story.title == "Your trial has ended.")
    }

    @Test func `Trial end legacy cohort allows dismiss and continue free`() {
        let board = resolve(
            grant: date(2026, 6, 21, 10),
            entry: .trialEndAutoPresent,
            now: date(2026, 7, 6, 9),
            termsCohort: .preCutover
        )
        #expect(board?.moment == .trialEnded(.legacy))
        #expect(board?.isTrialEnd == true)
        #expect(board?.chrome == HonestPaywallChrome(
            showsClose: true,
            allowsInteractiveDismiss: true,
            showsContinueFree: true
        ))
    }

    @Test func `Board CTA verb is keep during trial and get when free`() {
        let trialBoard = resolve(
            grant: date(2026, 7, 10, 9),
            entry: .trialStatus,
            now: date(2026, 7, 20)
        )
        #expect(trialBoard?.ctaVerb == .keep)

        let freeBoard = resolve(grant: nil, entry: .homeBlockingCard, now: date(2026, 7, 20))
        #expect(freeBoard?.moment == .settingsFree)
        #expect(freeBoard?.ctaVerb == .get)
    }

    @Test func `C1 and C3 chrome close without continue free`() {
        let dismissible = HonestPaywallChrome(
            showsClose: true,
            allowsInteractiveDismiss: true,
            showsContinueFree: false
        )
        let trialBoard = resolve(
            grant: date(2026, 7, 10, 9),
            entry: .settingsSubscription,
            now: date(2026, 7, 20)
        )
        #expect(trialBoard?.chrome == dismissible)
        #expect(trialBoard?.isTrialEnd == false)

        let freeBoard = resolve(grant: nil, entry: .settingsSubscription, now: date(2026, 7, 20))
        #expect(freeBoard?.chrome == dismissible)
    }

    @Test func `Protection off with expired grant resolves to C2`() {
        let board = resolve(
            grant: date(2026, 8, 14, 0),
            entry: .protectionOffCard,
            now: date(2026, 8, 29),
            termsCohort: .postCutover
        )
        #expect(board?.moment == .trialEnded(.hardPaywall))
        #expect(board?.chrome.showsClose == false)
    }

    @Test func `During the trial the board keeps the moment and counts days`() {
        let board = resolve(
            grant: date(2026, 7, 10, 9),
            entry: .trialStatus,
            now: date(2026, 7, 20)
        )
        #expect(board?.moment == .duringTrial)
        #expect(board?.ctaVerb == .keep)
        guard case .duringTrial(let story) = board?.story else {
            Issue.record("Expected the during-trial story")
            return
        }
        #expect(story.title == "You still have Pillie Plus.")
        #expect(story.daysRemaining == 5)
    }

    @Test func `Grant-day paywall count matches the home badge at 14`() {
        let board = resolve(
            grant: date(2026, 7, 1, 10),
            entry: .trialStatus,
            now: date(2026, 7, 1, 10)
        )
        guard case .duringTrial(let story) = board?.story else {
            Issue.record("Expected the during-trial story")
            return
        }
        #expect(story.daysRemaining == 14)
    }

    @Test func `Trial end passes her stats to the story`() {
        let board = resolve(
            grant: date(2026, 6, 21, 10),
            entry: .trialEndAutoPresent,
            trialStats: TrialEndOwnStats(
                blocksIntercepted: 2,
                dosesTaken: 12,
                dosesDue: 14,
                currentStreak: 0
            ),
            now: date(2026, 7, 6, 9),
            termsCohort: .preCutover
        )
        #expect(board?.moment == .trialEnded(.legacy))
        guard case .trialEnded(let story) = board?.story,
              case .stats(let dose, let streak, let plants, let lossLine) = story.body
        else {
            Issue.record("Expected the stats body")
            return
        }
        #expect(story.title == "Your Pillie Plus trial is over.")
        #expect(dose?.value == "12")
        #expect(streak == nil)
        #expect(plants == nil)
        #expect(lossLine == "12 so far. Keep it up.")
    }

    @Test func `During a hard-paywall trial the garden adds a chip, and a legacy trial does not`() {
        func chips(_ cohort: TrialTermsCohort) -> [ClassicPaywallBenefitChip] {
            let board = resolve(
                grant: date(2026, 7, 10, 9),
                entry: .trialStatus,
                plants: .sown(6),
                now: date(2026, 7, 20),
                termsCohort: cohort
            )
            guard case .duringTrial(let story) = board?.story else { return [] }
            return story.benefitChips
        }
        let garden = ClassicPaywallBenefitChip(
            label: PillieLocalization.string(
                "paywall.classic.paywall.story.trial_active.chip.garden",
                table: "Commerce",
                locale: english
            ),
            tint: .lavender
        )
        #expect(chips(.postCutover).count == 4)
        #expect(chips(.postCutover).last == garden)
        #expect(chips(.preCutover).count == 3)
        #expect(!chips(.preCutover).contains(garden))
    }

    @Test func `Trial end on hard terms names her garden`() {
        let board = resolve(
            grant: date(2026, 8, 14, 0),
            entry: .trialEndAutoPresent,
            plants: .sown(6),
            now: date(2026, 8, 29),
            termsCohort: .postCutover
        )
        guard case .trialEnded(let story) = board?.story else {
            Issue.record("Expected the trial-ended story")
            return
        }
        #expect(story.subtitle == PillieLocalization.string(
            "paywall.classic.paywall.story.trial_ended.garden.subtitle",
            table: "Commerce",
            locale: english
        ))
    }

    @Test func `Trial end on legacy terms keeps today's story with a garden`() {
        func board(_ plants: GrowingPlants?) -> HonestPaywallBoard? {
            resolve(
                grant: date(2026, 7, 10, 9),
                entry: .trialEndAutoPresent,
                trialStats: TrialEndOwnStats(blocksIntercepted: nil, dosesTaken: 12, dosesDue: 14, currentStreak: 4),
                plants: plants,
                now: date(2026, 8, 29),
                termsCohort: .preCutover
            )
        }
        #expect(board(.sown(6))?.moment == .trialEnded(.legacy))
        #expect(board(.sown(6)) == board(nil))
    }

    @Test func `Free user resolves to the Get Plus story`() {
        let board = resolve(
            grant: nil,
            entry: .settingsSubscription,
            now: date(2026, 7, 20)
        )
        #expect(board?.moment == .settingsFree)
        #expect(board?.ctaVerb == .get)
        guard case .settingsFree(let story) = board?.story else {
            Issue.record("Expected the settings story")
            return
        }
        #expect(story.title == "Daily reminders are free.")
    }
}
