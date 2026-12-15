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
        plants: GrowingPlants? = nil,
        gardenIsOn: Bool = GardenSwitch.isOn,
        concept: PaywallConcept = .control,
        locale: Locale
    ) -> ClassicPaywallTrialActiveStory {
        return ClassicPaywallTrialActiveStory(
            title: commerce("paywall.classic.paywall.story.trial_active.title", locale),
            subtitle: commerce("paywall.classic.paywall.story.trial_active.subtitle", locale),
            daysRemaining: displayedDaysRemaining,
            daysStampText: commerce("paywall.story.trial_active.stamp", locale),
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
                    plants == nil
                        ? "paywall.classic.paywall.story.trial_active.chip.garden.empty"
                        : "paywall.classic.paywall.story.trial_active.chip.garden",
                    locale
                ),
                isOn: gardenIsOn
            )),
            review: conceptReview(concept, quoteKey: "paywall.review.trial", locale: locale)
        )
    }

    static func trialEnded(
        stats: TrialEndOwnStats,
        terms: TrialEndAccessTerms,
        plants: GrowingPlants? = nil,
        gardenIsOn: Bool = GardenSwitch.isOn,
        concept: PaywallConcept = .control,
        method: ContraceptiveMethod = .pill,
        locale: Locale
    ) -> ClassicPaywallTrialEndedStory {
        let hardSubtitle = plants != nil
            ? "paywall.classic.paywall.story.trial_ended.garden.subtitle"
            : "paywall.classic.paywall.story.trial_ended.returning.hard.subtitle"
        let plusList: ClassicPaywallPlusList = switch terms {
        case .legacy: .included
        case .hardPaywall: .highlights(returningHighlights(plants: plants, gardenIsOn: gardenIsOn, locale: locale))
        }
        let review: PaywallReview? = switch terms {
        case .legacy: nil
        case .hardPaywall: conceptReview(concept, quoteKey: wallQuoteKey(method), locale: locale)
        }
        if let body = ownRecordBody(stats: stats, plants: plants, locale: locale) {
            return ClassicPaywallTrialEndedStory(
                title: commerce("paywall.classic.paywall.story.trial_ended.title", locale),
                subtitle: commerce(
                    terms == .hardPaywall ? hardSubtitle : "paywall.classic.paywall.story.trial_ended.subtitle",
                    locale
                ),
                body: body,
                plusList: plusList,
                review: review
            )
        }

        switch terms {
        case .legacy:
            let settings = settingsFree(locale: locale)
            return ClassicPaywallTrialEndedStory(
                title: commerce("paywall.classic.paywall.story.trial_ended.returning.legacy.title", locale),
                subtitle: commerce("paywall.classic.paywall.story.trial_ended.returning.legacy.subtitle", locale),
                body: .comparison(free: settings.freeCard, plus: settings.plusCard),
                plusList: plusList,
                review: review
            )
        case .hardPaywall:
            return ClassicPaywallTrialEndedStory(
                title: commerce("paywall.classic.paywall.story.trial_ended.returning.hard.title", locale),
                subtitle: commerce(hardSubtitle, locale),
                body: .aside(commerce("paywall.classic.paywall.story.trial_ended.returning.hard.aside", locale)),
                plusList: plusList,
                review: review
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

    private static func conceptReview(_ concept: PaywallConcept, quoteKey: String, locale: Locale) -> PaywallReview? {
        switch concept {
        case .control: nil
        case .reviews: PaywallReview(
            quote: commerce(quoteKey, locale),
            source: commerce("paywall.review.source", locale)
        )
        }
    }

    /// The reminders quote says "my pill", so a patch or ring user reads the trial one.
    private static func wallQuoteKey(_ method: ContraceptiveMethod) -> String {
        switch method {
        case .pill: "paywall.review.reminders"
        case .patch, .ring: "paywall.review.trial"
        }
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
                label: PillieLocalization.formatted(
                    "paywall.classic.paywall.story.trial_ended.tile.plants",
                    table: "Commerce",
                    locale: locale,
                    arguments: plants.count
                ),
                value: "\(plants.count)",
                background: .lavender
            )
            return .stats(
                dose: doseTile,
                streak: streakTile,
                plants: plantsTile,
                lossLine: commerce("paywall.classic.paywall.story.trial_ended.garden.aside", locale)
            )
        }

        let lossCount = [stats.dosesTaken, stats.currentStreak, stats.blocksIntercepted]
            .compactMap { $0 }
            .first { $0 > 0 }
        let lossLine = lossCount.map { count in
            PillieLocalization.formatted(
                "paywall.classic.paywall.story.trial_ended.aside",
                table: "Commerce",
                locale: locale,
                arguments: Int64(count)
            )
        } ?? ""

        return .stats(dose: doseTile, streak: streakTile, plants: nil, lossLine: lossLine)
    }

    private static func returningHighlights(
        plants: GrowingPlants?,
        gardenIsOn: Bool,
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
                plants == nil
                    ? "paywall.classic.paywall.story.trial_ended.returning.hard.chip.garden.empty"
                    : "paywall.classic.paywall.story.trial_ended.returning.hard.chip.garden",
                locale
            ),
            isOn: gardenIsOn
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
