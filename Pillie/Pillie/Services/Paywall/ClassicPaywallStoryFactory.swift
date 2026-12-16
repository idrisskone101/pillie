//
//  ClassicPaywallStoryFactory.swift
//  Pillie
//
//  Most of its copy lives under `paywall.classic.` in Commerce.xcstrings.
//

import Foundation

enum ClassicPaywallStoryFactory {
    static func duringTrial(
        displayedDaysRemaining: Int,
        garden: PaywallGardenSnapshot = .off,
        concept: PaywallConcept = .control,
        method: ContraceptiveMethod,
        locale: Locale
    ) -> ClassicPaywallTrialActiveStory {
        return ClassicPaywallTrialActiveStory(
            title: commerce("paywall.classic.paywall.story.trial_active.title", locale),
            subtitle: commerce("paywall.classic.paywall.story.trial_active.subtitle", locale),
            daysRemaining: displayedDaysRemaining,
            daysStampText: commerce("paywall.story.trial_active.stamp", locale),
            garden: gardenRecord(garden, concept: concept, locale: locale),
            plusList: .highlights([
                PlusHighlightRow(
                    highlight: .followUps,
                    label: commerce("paywall.classic.paywall.story.trial_active.chip.reminders", locale)
                ),
                PlusHighlightRow(
                    highlight: .appBlocking,
                    label: commerce("paywall.classic.paywall.story.trial_active.chip.blocking", locale)
                ),
                PlusHighlightRow(
                    highlight: .history,
                    label: commerce("paywall.classic.paywall.story.trial_active.chip.history", locale)
                ),
            ].withGarden(
                commerce(
                    garden.growing == nil
                        ? "paywall.classic.paywall.story.trial_active.chip.garden.empty"
                        : "paywall.classic.paywall.story.trial_active.chip.garden",
                    locale
                ),
                isOn: garden.isOn
            )),
            reviews: concept == .reviews
                ? reviews([.easy, .routine(method), .love], locale: locale)
                : nil
        )
    }

    /// `ending` names what ran out: a plan she paid for takes the trial's title.
    static func trialEnded(
        stats: TrialEndOwnStats,
        terms: TrialEndAccessTerms,
        ending: PlusEnding = .trial,
        garden: PaywallGardenSnapshot = .off,
        concept: PaywallConcept = .control,
        method: ContraceptiveMethod,
        locale: Locale
    ) -> ClassicPaywallTrialEndedStory {
        let hardSubtitle = garden.growing != nil
            ? "paywall.classic.paywall.story.trial_ended.garden.subtitle"
            : "paywall.classic.paywall.story.trial_ended.returning.hard.subtitle"
        let planEndedTitle = ending == .plan ? "paywall.classic.paywall.story.plan_ended.title" : nil
        let plusList: ClassicPaywallPlusList = switch terms {
        case .legacy: .included
        case .hardPaywall: .highlights(returningHighlights(garden: garden, locale: locale))
        }
        let reviews = concept == .reviews
            ? reviews([.routine(method), .easy, .love], locale: locale)
            : nil
        let gardenBody = gardenRecord(garden, concept: concept, locale: locale)
            .map(ClassicPaywallTrialEndedBody.garden)
        if let body = ownRecordBody(stats: stats, plants: garden.growing, locale: locale) {
            return ClassicPaywallTrialEndedStory(
                title: commerce(planEndedTitle ?? "paywall.classic.paywall.story.trial_ended.title", locale),
                subtitle: commerce(
                    terms == .hardPaywall ? hardSubtitle : "paywall.classic.paywall.story.trial_ended.subtitle",
                    locale
                ),
                body: gardenBody ?? body,
                aside: reviews == nil ? ownRecordAside(stats: stats, plants: garden.growing, locale: locale) : nil,
                plusList: plusList,
                reviews: reviews
            )
        }

        switch terms {
        case .legacy:
            let settings = settingsFree(locale: locale)
            return ClassicPaywallTrialEndedStory(
                title: commerce("paywall.classic.paywall.story.trial_ended.returning.legacy.title", locale),
                subtitle: commerce("paywall.classic.paywall.story.trial_ended.returning.legacy.subtitle", locale),
                body: .comparison(free: settings.freeCard, plus: settings.plusCard),
                aside: nil,
                plusList: plusList,
                reviews: reviews
            )
        case .hardPaywall:
            let asideKey = gardenBody == nil
                ? "paywall.classic.paywall.story.trial_ended.returning.hard.aside"
                : "paywall.classic.paywall.story.trial_ended.garden.aside"
            return ClassicPaywallTrialEndedStory(
                title: commerce(planEndedTitle ?? "paywall.classic.paywall.story.trial_ended.returning.hard.title", locale),
                subtitle: commerce(hardSubtitle, locale),
                body: gardenBody ?? .plusListOnly,
                aside: reviews == nil ? commerce(asideKey, locale) : nil,
                plusList: plusList,
                reviews: reviews
            )
        }
    }

    static func settingsFree(locale: Locale) -> ClassicPaywallSettingsStory {
        ClassicPaywallSettingsStory(
            title: commerce("paywall.classic.paywall.story.settings_free.title", locale),
            subtitle: commerce("paywall.classic.paywall.story.settings_free.subtitle", locale),
            freeCard: ClassicPaywallComparisonCard(
                tierLabel: PillieLocalization.string("global.status.free", locale: locale),
                bullets: [
                    commerce("paywall.feature.daily_reminders", locale),
                ],
                background: .lavender
            ),
            plusCard: ClassicPaywallComparisonCard(
                tierLabel: commerce("paywall.classic.paywall.story.settings_free.plus_label", locale),
                bullets: [
                    commerce("paywall.feature.daily_reminders", locale),
                    commerce("paywall.feature.smart_reminders", locale),
                    commerce("paywall.feature.app_blocking.compact", locale),
                ],
                background: .coralSoft
            ),
            plusList: .included
        )
    }

    /// One quote a reviewer, so three cards are three people.
    private enum ReviewQuote: String {
        case reminders, simple, easy, love

        /// Both are from one review. The reminders quote says "my pill", so a
        /// patch or ring user reads the other.
        static func routine(_ method: ContraceptiveMethod) -> ReviewQuote {
            method == .pill ? .reminders : .simple
        }
    }

    private static func reviews(
        _ quotes: [ReviewQuote],
        locale: Locale
    ) -> PaywallReviews {
        PaywallReviews(
            header: commerce("paywall.review.sources", locale),
            cardSource: commerce("paywall.review.source", locale),
            quotes: quotes.map { commerce("paywall.review.\($0.rawValue)", locale) }
        )
    }

    /// The card of the garden arm. Nil without a living plant, and the board
    /// reads as it does outside the test.
    private static func gardenRecord(
        _ garden: PaywallGardenSnapshot,
        concept: PaywallConcept,
        locale: Locale
    ) -> PaywallGardenRecord? {
        guard concept == .garden, let plants = garden.growing else { return nil }
        return PaywallGardenRecord(
            count: "\(plants.count)",
            label: plantsLabel(plants, locale: locale),
            streak: garden.streak > 0
                ? PillieLocalization.formatted(
                    "paywall.classic.paywall.story.trial_ended.garden.streak",
                    table: "Commerce",
                    locale: locale,
                    arguments: Int64(garden.streak)
                )
                : nil,
            plants: garden.finest
        )
    }

    private static func plantsLabel(_ plants: GrowingPlants, locale: Locale) -> String {
        PillieLocalization.formatted(
            "paywall.classic.paywall.story.trial_ended.tile.plants",
            table: "Commerce",
            locale: locale,
            arguments: plants.count
        )
    }

    private static func ownRecordBody(
        stats: TrialEndOwnStats,
        plants: GrowingPlants?,
        locale: Locale
    ) -> ClassicPaywallTrialEndedBody? {
        let doseTile = statTile(
            value: stats.dosesTaken,
            labelKey: "paywall.classic.paywall.story.trial_ended.tile.doses",
            background: .coralSoft,
            locale: locale
        )
        let streakTile = statTile(
            value: stats.currentStreak,
            labelKey: "paywall.classic.paywall.story.trial_ended.tile.streak",
            background: .ink,
            locale: locale
        )
        guard doseTile != nil || streakTile != nil else { return nil }

        if let plants {
            let plantsTile = ClassicPaywallStatTile(
                label: plantsLabel(plants, locale: locale),
                value: "\(plants.count)",
                background: .lavender
            )
            return .stats(dose: doseTile, streak: streakTile, plants: plantsTile)
        }

        return .stats(dose: doseTile, streak: streakTile, plants: nil)
    }

    private static func ownRecordAside(
        stats: TrialEndOwnStats,
        plants: GrowingPlants?,
        locale: Locale
    ) -> String? {
        if plants != nil {
            return commerce("paywall.classic.paywall.story.trial_ended.garden.aside", locale)
        }
        let lossCount = [stats.dosesTaken, stats.currentStreak, stats.blocksIntercepted]
            .compactMap { $0 }
            .first { $0 > 0 }
        return lossCount.map { count in
            PillieLocalization.formatted(
                "paywall.classic.paywall.story.trial_ended.aside",
                table: "Commerce",
                locale: locale,
                arguments: Int64(count)
            )
        }
    }

    private static func returningHighlights(
        garden: PaywallGardenSnapshot,
        locale: Locale
    ) -> [PlusHighlightRow] {
        [
            PlusHighlightRow(
                highlight: .appBlocking,
                label: commerce("paywall.classic.paywall.story.trial_ended.returning.hard.chip.blocking", locale)
            ),
            PlusHighlightRow(
                highlight: .followUps,
                label: commerce("paywall.classic.paywall.story.trial_ended.returning.hard.chip.reminders", locale)
            ),
            PlusHighlightRow(
                highlight: .history,
                label: commerce("paywall.classic.paywall.story.trial_ended.returning.hard.chip.history", locale)
            ),
        ].withGarden(
            commerce(
                garden.growing == nil
                    ? "paywall.classic.paywall.story.trial_ended.returning.hard.chip.garden.empty"
                    : "paywall.classic.paywall.story.trial_ended.returning.hard.chip.garden",
                locale
            ),
            isOn: garden.isOn
        )
    }

    private static func statTile(
        value: Int?,
        labelKey: String,
        background: ClassicPaywallTileBackground,
        locale: Locale
    ) -> ClassicPaywallStatTile? {
        guard let value, value > 0 else { return nil }
        return ClassicPaywallStatTile(
            label: commerce(labelKey, locale),
            value: "\(value)",
            background: background
        )
    }

    private static func commerce(_ key: String, _ locale: Locale) -> String {
        PillieLocalization.string(key, table: "Commerce", locale: locale)
    }
}
