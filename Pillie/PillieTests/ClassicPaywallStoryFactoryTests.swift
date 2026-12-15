//
//  ClassicPaywallStoryFactoryTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

struct ClassicPaywallStoryFactoryTests {
    private let english = Locale(identifier: "en_US")

    private let record = TrialEndOwnStats(blocksIntercepted: 3, dosesTaken: 11, dosesDue: 15, currentStreak: 3)

    private let wallRows = [
        PlusHighlightRow(highlight: .appBlocking, label: "App blocking turns back on"),
        PlusHighlightRow(highlight: .followUps, label: "Daily reminders come back"),
        PlusHighlightRow(highlight: .history, label: "Your history comes back"),
    ]

    @Test func `During trial reads the classic copy`() {
        let story = ClassicPaywallStoryFactory.duringTrial(displayedDaysRemaining: 6, method: .pill, locale: english)
        #expect(story.title == "You still have Pillie Plus.")
        #expect(story.subtitle == "Keep Plus to have follow-up reminders and app blocking after your trial.")
        #expect(story.daysRemaining == 6)
        #expect(story.daysStampText == "days left on Pillie Plus")
    }

    @Test(arguments: [(nil, "Your garden stays open"), (6, "Your garden keeps growing")])
    func `During trial four rows end in the garden`(plants: Int?, garden: String) {
        let story = ClassicPaywallStoryFactory.duringTrial(
            displayedDaysRemaining: 6,
            plants: plants.flatMap { .sown($0) },
            gardenIsOn: true,
            method: .pill,
            locale: english
        )
        #expect(story.plusList == .highlights([
            PlusHighlightRow(highlight: .followUps, label: "Follow-up reminders stay on"),
            PlusHighlightRow(highlight: .appBlocking, label: "App blocking stays on"),
            PlusHighlightRow(highlight: .history, label: "Your history stays here"),
            PlusHighlightRow(highlight: .garden, label: garden),
        ]))
    }

    @Test func `With the garden switched off no row names it`() {
        let trial = ClassicPaywallStoryFactory.duringTrial(displayedDaysRemaining: 6, gardenIsOn: false, method: .pill, locale: english)
        #expect(trial.plusList == .highlights([
            PlusHighlightRow(highlight: .followUps, label: "Follow-up reminders stay on"),
            PlusHighlightRow(highlight: .appBlocking, label: "App blocking stays on"),
            PlusHighlightRow(highlight: .history, label: "Your history stays here"),
        ]))

        let wall = ClassicPaywallStoryFactory.trialEnded(
            stats: .none, terms: .hardPaywall, gardenIsOn: false, method: .pill, locale: english
        )
        #expect(wall.plusList == .highlights(wallRows))
    }

    @Test(arguments: [(nil, "Your garden opens again"), (6, "Your garden grows again")])
    func `The hard wall lists four rows with and without a record`(plants: Int?, garden: String) {
        for stats in [TrialEndOwnStats.none, record] {
            let story = ClassicPaywallStoryFactory.trialEnded(
                stats: stats,
                terms: .hardPaywall,
                plants: plants.flatMap { .sown($0) },
                gardenIsOn: true,
                method: .pill,
                locale: english
            )
            #expect(story.plusList == .highlights(
                wallRows + [PlusHighlightRow(highlight: .garden, label: garden)]
            ))
        }
    }

    @Test func `Boards on legacy terms keep the included list`() {
        for stats in [TrialEndOwnStats.none, record] {
            let story = ClassicPaywallStoryFactory.trialEnded(
                stats: stats, terms: .legacy, gardenIsOn: true, method: .pill, locale: english
            )
            #expect(story.plusList == .included)
        }
        #expect(ClassicPaywallStoryFactory.settingsFree(locale: english).plusList == .included)
    }

    @Test func `Known stats become tiles`() {
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: TrialEndOwnStats(
                blocksIntercepted: 3,
                dosesTaken: 11,
                dosesDue: 15,
                currentStreak: 3
            ),
            terms: .hardPaywall,
            method: .pill,
            locale: english
        )
        #expect(story.title == "Your Pillie Plus trial is over.")
        #expect(story.subtitle == "Your daily reminders and app blocking are off. Pick a plan to turn them back on.")
        #expect(story.body == .stats(
            dose: ClassicPaywallStatTile(label: "doses taken", value: "11", background: .coralSoft),
            streak: ClassicPaywallStatTile(label: "day streak", value: "3", background: .ink),
            plants: nil
        ))
        #expect(story.aside == "11 so far. Keep it up.")
    }

    @Test func `Known stats on legacy terms keep the stay-on subtitle`() {
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: TrialEndOwnStats(
                blocksIntercepted: nil,
                dosesTaken: nil,
                dosesDue: nil,
                currentStreak: 4
            ),
            terms: .legacy,
            method: .pill,
            locale: english
        )
        #expect(story.subtitle == "Stay on Pillie Plus to keep follow-up reminders and app blocking.")
        #expect(story.body == .stats(
            dose: nil,
            streak: ClassicPaywallStatTile(label: "day streak", value: "4", background: .ink),
            plants: nil
        ))
        #expect(story.aside == "4 so far. Keep it up.")
    }

    @Test func `Empty stats on hard terms use the returning story`() {
        let story = ClassicPaywallStoryFactory.trialEnded(stats: .none, terms: .hardPaywall, method: .pill, locale: english)
        #expect(story.title == "Your trial has ended.")
        #expect(story.subtitle == "Your daily reminders and app blocking are off. Pick a plan to turn them back on.")
        #expect(story.body == .plusListOnly)
        #expect(story.aside == "pick up where you left off")
    }

    @Test func `Zero stats on legacy terms use the welcome-back comparison`() {
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: TrialEndOwnStats(
                blocksIntercepted: 0,
                dosesTaken: 0,
                dosesDue: 14,
                currentStreak: 0
            ),
            terms: .legacy,
            method: .pill,
            locale: english
        )
        #expect(story.title == "Welcome back.")
        #expect(story.subtitle == "Your trial ended. Daily reminders stay free.")
        guard case .comparison(let free, let plus) = story.body else {
            Issue.record("Expected the free and Plus comparison")
            return
        }
        #expect(free.bullets == ["Daily reminders"])
        #expect(plus.tierLabel == "Pillie Plus")
    }

    @Test func `Settings free compares Free with Plus`() {
        let story = ClassicPaywallStoryFactory.settingsFree(locale: english)
        #expect(story.title == "Daily reminders are free.")
        #expect(story.subtitle == "Pillie Plus adds follow-up reminders and app blocking.")
        #expect(story.freeCard == ClassicPaywallComparisonCard(
            tierLabel: "Free",
            bullets: ["Daily reminders"],
            background: .lavender
        ))
        #expect(story.plusCard == ClassicPaywallComparisonCard(
            tierLabel: "Pillie Plus",
            bullets: ["Daily reminders", "Follow-up reminders", "App blocking"],
            background: .coralSoft
        ))
    }

    @Test func `Hard terms with plants add a plants tile and name the garden`() {
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: TrialEndOwnStats(
                blocksIntercepted: 3,
                dosesTaken: 11,
                dosesDue: 15,
                currentStreak: 3
            ),
            terms: .hardPaywall,
            plants: .sown(6),
            method: .pill,
            locale: english
        )
        #expect(story.title == "Your Pillie Plus trial is over.")
        #expect(story.subtitle == commerce("paywall.classic.paywall.story.trial_ended.garden.subtitle"))
        #expect(story.body == .stats(
            dose: ClassicPaywallStatTile(label: "doses taken", value: "11", background: .coralSoft),
            streak: ClassicPaywallStatTile(label: "day streak", value: "3", background: .ink),
            plants: ClassicPaywallStatTile(
                label: PillieLocalization.formatted(
                    "paywall.classic.paywall.story.trial_ended.tile.plants",
                    table: "Commerce",
                    locale: english,
                    arguments: 6
                ),
                value: "6",
                background: .lavender
            )
        ))
        #expect(story.aside == commerce("paywall.classic.paywall.story.trial_ended.garden.aside"))
    }

    @Test func `Hard terms with plants and no stats name the garden over the rows`() {
        let story = ClassicPaywallStoryFactory.trialEnded(stats: .none, terms: .hardPaywall, plants: .sown(1), method: .pill, locale: english)
        #expect(story.title == "Your trial has ended.")
        #expect(story.subtitle == commerce("paywall.classic.paywall.story.trial_ended.garden.subtitle"))
        #expect(story.body == .plusListOnly)
        #expect(story.aside == "pick up where you left off")
    }

    private static let remindersQuote = "I have always struggled with keeping up with my pill. Now I don't even have to think about it!"
    private static let trialQuote = "Within just 10 days of my free trial, I was already convinced that I would be getting a membership."
    private static let blockingQuote = "I especially like that I can choose which apps I want to block until I take my pill."

    @Test(arguments: [
        (ContraceptiveMethod.pill, [remindersQuote, trialQuote, blockingQuote]),
        (.patch, [trialQuote, blockingQuote]),
        (.ring, [trialQuote, blockingQuote]),
    ])
    func `The hard wall leads with the review that fits her method`(method: ContraceptiveMethod, quotes: [String]) {
        for stats in [TrialEndOwnStats.none, record] {
            let story = ClassicPaywallStoryFactory.trialEnded(
                stats: stats, terms: .hardPaywall, concept: .reviews, method: method, locale: english
            )
            #expect(story.reviews?.header == "5-star reviews on the App Store")
            #expect(story.reviews?.cardSource == "5-star review on the App Store")
            #expect(story.reviews?.quotes.map(straight) == quotes)
            #expect(story.aside == nil)
        }
    }

    @Test(arguments: [
        (ContraceptiveMethod.pill, [trialQuote, remindersQuote, blockingQuote]),
        (.ring, [trialQuote, blockingQuote]),
    ])
    func `During trial the trial review leads`(method: ContraceptiveMethod, quotes: [String]) {
        let story = ClassicPaywallStoryFactory.duringTrial(
            displayedDaysRemaining: 6, concept: .reviews, method: method, locale: english
        )
        #expect(story.reviews?.quotes.map(straight) == quotes)
    }

    @Test(arguments: [PaywallConcept.control, .garden, .priceByDay, .lifetime])
    func `Only the reviews arm shows reviews`(concept: PaywallConcept) {
        let trial = ClassicPaywallStoryFactory.duringTrial(
            displayedDaysRemaining: 6, concept: concept, method: .pill, locale: english
        )
        let wall = ClassicPaywallStoryFactory.trialEnded(
            stats: record, terms: .hardPaywall, concept: concept, method: .pill, locale: english
        )
        #expect(trial.reviews == nil)
        #expect(wall.reviews == nil)
    }

    @Test(arguments: [(9, "9 day streak"), (1, "1 day streak"), (0, nil), (nil, nil)])
    func `The garden arm puts plants and streak on one card`(streak: Int?, pill: String?) {
        let finest = [GardenPlant(kind: .tulip, plantedOn: DayStamp(Date(timeIntervalSince1970: 0)))]
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: TrialEndOwnStats(blocksIntercepted: nil, dosesTaken: 9, dosesDue: 14, currentStreak: streak),
            terms: .hardPaywall,
            plants: .sown(3),
            finestPlants: finest,
            concept: .garden,
            method: .pill,
            locale: english
        )
        #expect(story.title == "Your Pillie Plus trial is over.")
        #expect(story.body == .garden(
            PaywallGardenRecord(count: "3", label: "plants growing", streak: pill, plants: finest)
        ))
        #expect(story.aside == "Nothing in your garden dries out while you’re away.")
    }

    @Test func `The garden arm shows the card with no check-ins on record`() {
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: .none, terms: .hardPaywall, plants: .sown(1), concept: .garden, method: .pill, locale: english
        )
        #expect(story.title == "Your trial has ended.")
        guard case .garden(let card) = story.body else {
            Issue.record("Expected the garden card")
            return
        }
        #expect(card.count == "1")
        #expect(card.label == "plant growing")
        #expect(story.aside == "Nothing in your garden dries out while you’re away.")
        #expect(card.streak == nil)
    }

    @Test func `The garden arm without a plant is the control wall`() {
        func wall(_ concept: PaywallConcept) -> ClassicPaywallTrialEndedStory {
            ClassicPaywallStoryFactory.trialEnded(
                stats: record, terms: .hardPaywall, concept: concept, method: .pill, locale: english
            )
        }
        #expect(wall(.garden) == wall(.control))
    }

    @Test func `German reads the restored classic translation`() {
        let story = ClassicPaywallStoryFactory.trialEnded(
            stats: .none,
            terms: .legacy,
            method: .pill,
            locale: Locale(identifier: "de")
        )
        #expect(story.title == "Willkommen zurück.")
    }

    private func straight(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{2019}", with: "'")
    }

    private func commerce(_ key: String) -> String {
        PillieLocalization.string(key, table: "Commerce", locale: english)
    }
}
