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
        method: ContraceptiveMethod,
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
            reviews: concept == .reviews
                ? reviews([.trial, .reminders, .blocking], method: method, locale: locale)
                : nil
        )
    }

    static func trialEnded(
        stats: TrialEndOwnStats,
        terms: TrialEndAccessTerms,
        plants: GrowingPlants? = nil,
        finestPlants: [GardenPlant] = [],
        gardenIsOn: Bool = GardenSwitch.isOn,
        concept: PaywallConcept = .control,
        method: ContraceptiveMethod,
        locale: Locale
    ) -> ClassicPaywallTrialEndedStory {
        let hardSubtitle = plants != nil
            ? "paywall.classic.paywall.story.trial_ended.garden.subtitle"
            : "paywall.classic.paywall.story.trial_ended.returning.hard.subtitle"
        let plusList: ClassicPaywallPlusList = switch terms {
        case .legacy: .included
        case .hardPaywall: .highlights(returningHighlights(plants: plants, gardenIsOn: gardenIsOn, locale: locale))
        }
        let reviews = concept == .reviews
            ? reviews([.reminders, .trial, .blocking], method: method, locale: locale)
            : nil
        let gardenBody = concept == .garden
            ? gardenBody(stats: stats, plants: plants, finestPlants: finestPlants, locale: locale)
            : nil
        if let body = ownRecordBody(stats: stats, plants: plants, locale: locale) {
            return ClassicPaywallTrialEndedStory(
                title: commerce("paywall.classic.paywall.story.trial_ended.title", locale),
                subtitle: commerce(
                    terms == .hardPaywall ? hardSubtitle : "paywall.classic.paywall.story.trial_ended.subtitle",
                    locale
                ),
                body: gardenBody ?? (reviews == nil ? body : body.withoutAside),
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
                plusList: plusList,
                reviews: reviews
            )
        case .hardPaywall:
            let aside = ClassicPaywallTrialEndedBody.aside(
                commerce("paywall.classic.paywall.story.trial_ended.returning.hard.aside", locale)
            )
            return ClassicPaywallTrialEndedStory(
                title: commerce("paywall.classic.paywall.story.trial_ended.returning.hard.title", locale),
                subtitle: commerce(hardSubtitle, locale),
                body: gardenBody ?? (reviews == nil ? aside : aside.withoutAside),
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

    private enum ReviewQuote: String {
        case reminders, trial, blocking
    }

    /// The reminders quote says "my pill", so a patch or ring user never reads it.
    private static func reviews(
        _ quotes: [ReviewQuote],
        method: ContraceptiveMethod,
        locale: Locale
    ) -> PaywallReviews {
        PaywallReviews(
            header: commerce("paywall.review.sources", locale),
            cardSource: commerce("paywall.review.source", locale),
            quotes: quotes
                .filter { method == .pill || $0 != .reminders }
                .map { commerce("paywall.review.\($0.rawValue)", locale) }
        )
    }

    /// Nil without a living plant, and the wall reads as it does outside the test.
    private static func gardenBody(
        stats: TrialEndOwnStats,
        plants: GrowingPlants?,
        finestPlants: [GardenPlant],
        locale: Locale
    ) -> ClassicPaywallTrialEndedBody? {
        guard let plants else { return nil }
        let streak = stats.currentStreak.flatMap { $0 > 0 ? $0 : nil }
        return .garden(
            PaywallGardenRecord(
                count: "\(plants.count)",
                label: plantsLabel(plants, locale: locale),
                streak: streak.map {
                    PillieLocalization.formatted(
                        "paywall.classic.paywall.story.trial_ended.garden.streak",
                        table: "Commerce",
                        locale: locale,
                        arguments: Int64($0)
                    )
                },
                plants: finestPlants
            ),
            aside: commerce("paywall.classic.paywall.story.trial_ended.garden.aside", locale)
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

private extension ClassicPaywallTrialEndedBody {
    /// The reviews take the handwritten line's place: with both, the buy
    /// button leaves the screen.
    var withoutAside: Self {
        switch self {
        case .stats(let dose, let streak, let plants, _):
            .stats(dose: dose, streak: streak, plants: plants, lossLine: "")
        case .garden(let record, _): .garden(record, aside: "")
        case .aside: .aside("")
        case .comparison: self
        }
    }
}
