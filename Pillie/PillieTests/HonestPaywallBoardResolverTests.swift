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
        garden: PaywallGardenSnapshot = .sown(0),
        concept: PaywallConcept = .control,
        method: ContraceptiveMethod = .pill,
        language: String = "en",
        now: Date,
        termsCohort: TrialTermsCohort? = nil
    ) -> HonestPaywallBoard? {
        HonestPaywallBoardResolver.resolve(
            access: PlusAccessState(hasEntitlement: hasEntitlement, trialGrantDate: grant),
            entry: entry,
            trialStats: trialStats,
            garden: garden,
            assignment: PaywallConceptAssignment(concept: concept, isFromFlag: true),
            method: method,
            calendar: calendar,
            now: now,
            locale: Locale(identifier: language),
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
              case .stats(let dose, let streak, let plants) = story.body
        else {
            Issue.record("Expected the stats body")
            return
        }
        #expect(story.title == "Your Pillie Plus trial is over.")
        #expect(dose?.value == "12")
        #expect(streak == nil)
        #expect(plants == nil)
        #expect(story.aside == "12 so far. Keep it up.")
    }

    @Test func `The garden row is on a hard-paywall trial, not on a legacy one`() {
        func labels(_ cohort: TrialTermsCohort) -> [String]? {
            let board = resolve(
                grant: date(2026, 7, 10, 9),
                entry: .trialStatus,
                garden: .sown(6),
                now: date(2026, 7, 20),
                termsCohort: cohort
            )
            guard case .duringTrial(let story) = board?.story,
                  case .highlights(let rows) = story.plusList else { return nil }
            return rows.map(\.label)
        }
        #expect(labels(.postCutover) == [
            "Follow-up reminders stay on",
            "App blocking stays on",
            "Your history stays here",
            "Your garden keeps growing",
        ])
        #expect(labels(.preCutover) == [
            "Follow-up reminders stay on",
            "App blocking stays on",
            "Your history stays here",
        ])
    }

    @Test func `Trial end on hard terms names her garden`() {
        let board = resolve(
            grant: date(2026, 8, 14, 0),
            entry: .trialEndAutoPresent,
            garden: .sown(6),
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
        func board(_ garden: PaywallGardenSnapshot) -> HonestPaywallBoard? {
            resolve(
                grant: date(2026, 7, 10, 9),
                entry: .trialEndAutoPresent,
                trialStats: TrialEndOwnStats(blocksIntercepted: nil, dosesTaken: 12, dosesDue: 14, currentStreak: 4),
                garden: garden,
                now: date(2026, 8, 29),
                termsCohort: .preCutover
            )
        }
        #expect(board(.sown(6))?.moment == .trialEnded(.legacy))
        #expect(board(.sown(6)) == board(.off))
    }

    private func reviews(_ board: HonestPaywallBoard?) -> PaywallReviews? {
        switch board?.story {
        case .duringTrial(let story): story.reviews
        case .trialEnded(let story): story.reviews
        case .settingsFree, nil: nil
        }
    }

    @Test(arguments: [PaywallEntryPoint.trialStatus, .trialEndAutoPresent])
    func `The reviews concept adds only reviews to a hard-terms board`(entry: PaywallEntryPoint) {
        func board(_ concept: PaywallConcept) -> HonestPaywallBoard? {
            resolve(
                grant: date(2026, 8, 14, 0),
                entry: entry,
                concept: concept,
                now: entry == .trialStatus ? date(2026, 8, 20) : date(2026, 8, 29),
                termsCohort: .postCutover
            )
        }
        #expect(board(.control)?.exposure == PaywallConceptAssignment(concept: .control, isFromFlag: true))
        #expect(board(.reviews)?.exposure == PaywallConceptAssignment(concept: .reviews, isFromFlag: true))
        #expect(reviews(board(.control)) == nil)
        #expect(reviews(board(.reviews)) != nil)
        #expect(board(.reviews)?.moment == board(.control)?.moment)
    }

    @Test func `The leading trial-end review follows her method`() {
        func quote(_ method: ContraceptiveMethod) -> String? {
            reviews(resolve(
                grant: date(2026, 8, 14, 0),
                entry: .trialEndAutoPresent,
                concept: .reviews,
                method: method,
                now: date(2026, 8, 29),
                termsCohort: .postCutover
            ))?.quotes.first
        }
        #expect(quote(.pill)?.contains("my pill") == true)
        #expect(quote(.patch)?.contains("my pill") == false)
        #expect(quote(.ring)?.contains("my pill") == false)
    }

    @Test(
        arguments: [PaywallEntryPoint.trialStatus, .trialEndAutoPresent, .settingsSubscription],
        [PaywallConcept.reviews, .garden, .priceByDay, .lifetime]
    )
    func `No arm touches legacy and settings boards`(entry: PaywallEntryPoint, concept: PaywallConcept) {
        func board(_ concept: PaywallConcept) -> HonestPaywallBoard? {
            resolve(
                grant: entry == .settingsSubscription ? nil : date(2026, 7, 10, 9),
                entry: entry,
                concept: concept,
                now: entry == .trialEndAutoPresent ? date(2026, 8, 29) : date(2026, 7, 20),
                termsCohort: entry == .settingsSubscription ? .postCutover : .preCutover
            )
        }
        #expect(board(concept) != nil)
        #expect(board(concept) == board(.control))
        #expect(board(concept)?.exposure == nil)
        #expect(board(concept)?.concept == .control)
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

    @Test(arguments: [
        (PaywallConcept.reviews, "en", PaywallConcept.reviews, true),
        (.reviews, "en-GB", .reviews, true),
        (.reviews, "de", .control, false),
        (.lifetime, "en", .lifetime, true),
        (.lifetime, "de", .control, false),
        (.priceByDay, "de", .priceByDay, true),
        (.control, "de", .control, true),
    ])
    func `Reviews and Lifetime are tested in English only`(
        assigned: PaywallConcept, language: String, shown: PaywallConcept, isExposed: Bool
    ) {
        func board(_ concept: PaywallConcept) -> HonestPaywallBoard? {
            resolve(
                grant: date(2026, 8, 14, 0),
                entry: .trialEndAutoPresent,
                concept: concept,
                language: language,
                now: date(2026, 8, 29),
                termsCohort: .postCutover
            )
        }
        #expect(board(assigned)?.exposure == PaywallConceptAssignment(concept: shown, isFromFlag: isExposed))
        #expect(board(assigned)?.story == board(shown)?.story)
    }

    @Test(arguments: [PaywallEntryPoint.trialStatus, .trialEndAutoPresent])
    func `The garden arm counts only where its card shows`(entry: PaywallEntryPoint) {
        func board(_ concept: PaywallConcept, _ garden: PaywallGardenSnapshot) -> HonestPaywallBoard? {
            resolve(
                grant: date(2026, 8, 14, 0),
                entry: entry,
                garden: garden,
                concept: concept,
                language: "de",
                now: entry == .trialStatus ? date(2026, 8, 20) : date(2026, 8, 29),
                termsCohort: .postCutover
            )
        }
        #expect(board(.garden, .sown(3))?.exposure == PaywallConceptAssignment(concept: .garden, isFromFlag: true))
        #expect(board(.garden, .sown(3))?.story != board(.control, .sown(3))?.story)
        for nothingToShow in [PaywallGardenSnapshot.sown(0), .off] {
            #expect(board(.garden, nothingToShow)?.exposure == .outsideTest)
            #expect(board(.garden, nothingToShow)?.story == board(.control, nothingToShow)?.story)
        }
    }

    @Test func `The lifetime arm counts once an offering brings Lifetime`() throws {
        func offerings(lifetime: String?) -> PaywallOfferingsSnapshot {
            .fixture(
                annualDisplay: "$29.99", monthlyDisplay: "$4.99", lifetimeDisplay: lifetime,
                annual: 29.99, monthly: 4.99, lifetime: nil
            )
        }
        func board(_ concept: PaywallConcept) throws -> HonestPaywallBoard {
            try #require(resolve(
                grant: date(2026, 8, 14, 0),
                entry: .trialEndAutoPresent,
                concept: concept,
                now: date(2026, 8, 29),
                termsCohort: .postCutover
            ))
        }
        let lifetime = try board(.lifetime)
        #expect(lifetime.exposure(with: nil) == nil)
        #expect(lifetime.exposure(with: offerings(lifetime: nil)) == nil)
        #expect(lifetime.exposure(with: offerings(lifetime: "$69.99"))?.concept == .lifetime)
        #expect(try board(.control).exposure(with: nil)?.concept == .control)
    }
}
