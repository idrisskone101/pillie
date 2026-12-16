import Foundation

/// The names PostHog sees for the garden (ENG-301). The only place a garden event or property
/// name is spelled.
extension GardenEvent {
    var analyticsEvent: AnalyticsEvent {
        switch self {
        case .opened: .gardenOpened
        case .homeCardViewed: .homeGardenCardViewed
        case .homeCardTapped: .homeGardenCardTapped
        case .seedsChanged: .gardenSeedsChanged
        case .watered: .gardenWatered
        case .seedMenuOpened: .gardenSeedMenuOpened
        case .plantPlanted: .gardenPlantPlanted
        case .plantGrown: .gardenPlantGrown
        case .plantCut: .gardenPlantCut
        case .shelfZoomed: .gardenShelfZoomed
        case .shelfOfferViewed: .gardenShelfOfferViewed
        case .shelfUnlocked: .gardenShelfUnlocked
        case .conditionChanged: .gardenConditionChanged
        case .wallDied: .gardenWallDied
        case .canOfferViewed: .gardenCanOfferViewed
        case .canBought: .gardenCanBought
        case .lockedViewed: .gardenLockedViewed
        case .settingSaved: .settingsChangeSaved
        }
    }

    /// A garden setting is saved from Settings, like every other setting.
    var analyticsSource: AnalyticsSource? {
        if case .settingSaved = self { .settings } else { nil }
    }

    var properties: [String: AnalyticsPropertyValue] {
        switch self {
        case .opened(let source, let wall):
            [
                "source": .string(source.rawValue),
                "plants_alive": .int(wall.plantsAlive),
                "plants_dead": .int(wall.plantsDead),
                "pots_empty": .int(wall.potsEmpty),
                "shelves_open": .int(wall.shelvesOpen),
                "seeds": .int(wall.seeds),
                "condition": .string(wall.condition.rawValue),
                "can": .string(wall.can.rawValue),
            ]
        case .homeCardViewed(let wall):
            [
                "condition": .string(wall.condition.rawValue),
                "can": .string(wall.can.rawValue),
                "plants_alive": .int(wall.plantsAlive),
            ]
        case .homeCardTapped(let action):
            ["action": .string(action.rawValue)]
        case .seedsChanged(let amount, let reason, let seeds):
            ["amount": .int(amount), "reason": .string(reason.rawValue), "seeds": .int(seeds)]
        case .watered(let method, let plantsWatered, let plantsGrew) where method.byHand:
            [
                "method": .string(method.rawValue),
                "surface": .string(CanSurface.garden.rawValue),
                "plants_watered": .int(plantsWatered),
                "plants_grew": .int(plantsGrew),
            ]
        case .watered(let method, let plantsWatered, let plantsGrew):
            ["method": .string(method.rawValue), "plants_watered": .int(plantsWatered), "plants_grew": .int(plantsGrew)]
        case .seedMenuOpened(let seeds, let potsEmpty, let blocked):
            ["seeds": .int(seeds), "pots_empty": .int(potsEmpty), "blocked": .string(blocked.rawValue)]
        case .plantPlanted(let kind, let price, let shelf, let seeds, let first):
            [
                "plant": .string(kind.rawValue),
                "group": .string(kind.row.group.rawValue),
                "price": .int(price),
                "shelf": .int(shelf),
                "seeds": .int(seeds),
                "first": .bool(first),
            ]
        case .plantGrown(let kind, let days?):
            ["plant": .string(kind.rawValue), "group": .string(kind.row.group.rawValue), "days": .int(days)]
        case .plantGrown(let kind, nil):
            ["plant": .string(kind.rawValue), "group": .string(kind.row.group.rawValue)]
        case .plantCut(let action, let kind, let stage):
            ["action": .string(action.rawValue), "plant": .string(kind.rawValue), "stage": .string(stage.analyticsName)]
        case .shelfZoomed(let shelf):
            ["shelf": .int(shelf)]
        case .shelfOfferViewed(let shelf, let price, let seeds, let daysLeft):
            ["shelf": .int(shelf), "price": .int(price), "seeds": .int(seeds), "days_left": .int(daysLeft)]
        case .shelfUnlocked(let shelf, .streak):
            ["shelf": .int(shelf), "method": .string("streak")]
        case .shelfUnlocked(let shelf, .seeds(let price)):
            ["shelf": .int(shelf), "method": .string("seeds"), "price": .int(price)]
        case .conditionChanged(let from, let to, let reason, let plantsAlive):
            [
                "from": .string(from.rawValue),
                "to": .string(to.rawValue),
                "reason": .string(reason.rawValue),
                "plants_alive": .int(plantsAlive),
            ]
        case .wallDied(let plantsLost, let shelvesOpen, let seeds):
            ["plants_lost": .int(plantsLost), "shelves_open": .int(shelvesOpen), "seeds": .int(seeds)]
        case .canOfferViewed(let surface, let missedDays, let seeds, let canAfford):
            [
                "surface": .string(surface.rawValue),
                "missed_days": .int(missedDays.value),
                "seeds": .int(seeds),
                "can_afford": .bool(canAfford),
            ]
        case .canBought(let cans, let missedDays?, let keptStreak, let seeds):
            [
                "surface": .string(CanSurface.garden.rawValue),
                "cans": .int(cans),
                "missed_days": .int(missedDays.value),
                "kept_streak": .bool(keptStreak),
                "seeds": .int(seeds),
            ]
        case .canBought(let cans, nil, let keptStreak, let seeds):
            [
                "surface": .string(CanSurface.garden.rawValue),
                "cans": .int(cans),
                "kept_streak": .bool(keptStreak),
                "seeds": .int(seeds),
            ]
        case .lockedViewed(let plantsAlive, let seeds, let hadPlus):
            ["plants_alive": .int(plantsAlive), "seeds": .int(seeds), "had_plus": .bool(hadPlus)]
        case .settingSaved(let setting, let enabled):
            ["setting": .string(setting.analyticsSetting.rawValue), "enabled": .bool(enabled)]
        }
    }
}

extension GardenPersonState {
    var personProperties: [String: AnalyticsPropertyValue] {
        var properties: [String: AnalyticsPropertyValue] = ["garden_state": .string(state.rawValue)]
        if let plantsAlive { properties["garden_plants_alive"] = .int(plantsAlive) }
        if let shelvesOpen { properties["garden_shelves_open"] = .int(shelvesOpen) }
        return properties
    }
}

private extension GardenEvent.WaterMethod {
    /// Poured on the Garden tab, the only place a hand waters.
    var byHand: Bool { self == .pour || self == .waterAll }
}

private extension GardenPlant.Stage {
    var analyticsName: String {
        switch self {
        case .planted: "planted"
        case .sprout: "sprout"
        case .leaves: "leaves"
        case .budding: "budding"
        case .grown: "grown"
        }
    }
}

private extension GardenSetting {
    var analyticsSetting: AnalyticsSetting {
        switch self {
        case .watersItself: .gardenWatersItself
        case .hidden: .gardenHidden
        }
    }
}
