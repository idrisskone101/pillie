//
//  HonestPaywallBoardResolver.swift
//  Pillie
//

import Foundation

enum HonestPaywallBoardResolver {
    static func resolve(
        access: PlusAccessState,
        entry: PaywallEntryPoint,
        trialStats: TrialEndOwnStats?,
        plants: GrowingPlants? = nil,
        finestPlants: [GardenPlant] = [],
        gardenIsOn: Bool = GardenSwitch.isOn,
        assignment: PaywallConceptAssignment = .outsideTest,
        method: ContraceptiveMethod,
        calendar: Calendar,
        now: Date,
        locale: Locale,
        hardPaywallEnabled: Bool,
        termsCohort: TrialTermsCohort?,
        earlyGift: EarlyGift.Phase? = nil
    ) -> HonestPaywallBoard? {
        guard !access.hasEntitlement else { return nil }

        let cohort = termsCohort
            ?? access.trialGrantDate.map(HardPaywallPolicy.cohort(forTrialGrantedAt:))
            ?? .postCutover
        let terms = HardPaywallPolicy.terms(
            for: cohort,
            hardPaywallEnabled: hardPaywallEnabled,
            earlyGift: earlyGift
        )
        // Legacy terms keep today's story: the garden is named only where Plus is the way back to it.
        let plants = terms == .hardPaywall ? plants : nil
        let exposure = terms == .hardPaywall ? assignment : nil
        let concept = exposure?.concept ?? .control

        if let clock = access.trialClock, clock.isActive(calendar: calendar, now: now) {
            return HonestPaywallBoard(
                moment: .duringTrial,
                story: .duringTrial(ClassicPaywallStoryFactory.duringTrial(
                    displayedDaysRemaining: clock.displayedDaysRemaining(calendar: calendar, now: now),
                    plants: plants,
                    gardenIsOn: gardenIsOn && terms == .hardPaywall,
                    concept: concept,
                    method: method,
                    locale: locale
                )),
                exposure: exposure
            )
        }

        if access.trialGrantDate != nil, Self.showsTrialEndedBoard(entry) {
            return HonestPaywallBoard(
                moment: .trialEnded(terms),
                story: .trialEnded(ClassicPaywallStoryFactory.trialEnded(
                    stats: trialStats ?? .none,
                    terms: terms,
                    plants: plants,
                    finestPlants: finestPlants,
                    gardenIsOn: gardenIsOn,
                    concept: concept,
                    method: method,
                    locale: locale
                )),
                exposure: exposure
            )
        }

        return HonestPaywallBoard(
            moment: .settingsFree,
            story: .settingsFree(ClassicPaywallStoryFactory.settingsFree(locale: locale))
        )
    }

    private static func showsTrialEndedBoard(_ entry: PaywallEntryPoint) -> Bool {
        switch entry {
        case .trialEndAutoPresent, .protectionOffCard:
            true
        case .trialStatus, .settingsSubscription, .homeBlockingCard, .plusUpsell:
            false
        }
    }
}

#if DEBUG
extension PlusAccessState {
    static var trialActiveFixture: PlusAccessState {
        PlusAccessState(
            hasEntitlement: false,
            trialGrantDate: Date(timeIntervalSince1970: 0)
        )
    }
}
#endif
