import Foundation

/// The garden's words, in one place so the screen and VoiceOver say the same thing.
enum GardenCopy {
    static func name(of species: PlantSpecies, locale: Locale) -> String {
        switch species {
        case .daisy: PillieLocalization.string("garden.plant.daisy", locale: locale)
        case .tomato: PillieLocalization.string("garden.plant.tomato", locale: locale)
        }
    }

    /// "Daisy, Bud, Thirsty", or "Empty pot".
    static func pot(_ plant: GardenPlant?, locale: Locale) -> String {
        guard let plant else { return PillieLocalization.string("garden.pot.empty", locale: locale) }
        let words = [name(of: plant.species, locale: locale), stage(of: plant, locale: locale)] + [condition(of: plant, locale: locale)].compactMap { $0 }
        return words.joined(separator: ", ")
    }

    static func status(_ water: GardenWaterLevel, locale: Locale) -> String {
        let key = switch water {
        case .full: "garden.can.full"
        case .poured: "garden.can.poured"
        case .empty: "garden.can.empty"
        }
        return PillieLocalization.string(key, locale: locale)
    }

    static func hint(_ water: GardenWaterLevel, hasPlants: Bool, isBreakDay: Bool, locale: Locale) -> String {
        let key = switch water {
        case .full: hasPlants ? "garden.can.full.hint" : "garden.plant.hint"
        case .poured: "garden.can.poured.hint"
        case .empty: isBreakDay ? "garden.can.break.hint" : "garden.can.empty.hint"
        }
        return PillieLocalization.string(key, locale: locale)
    }

    static func streak(_ days: Int, locale: Locale) -> String? {
        switch days {
        case ...0: nil
        case 1: PillieLocalization.string("shake.streak.day_one", locale: locale)
        default: PillieLocalization.formatted("shake.streak.days_in_a_row", locale: locale, arguments: Int64(days))
        }
    }

    private static func stage(of plant: GardenPlant, locale: Locale) -> String {
        let key = switch (plant.stage, plant.species) {
        case (0, _): "garden.stage.seed"
        case (1, _): "garden.stage.sprout"
        case (2, _): "garden.stage.leaves"
        case (3, .tomato): "garden.stage.growing"
        case (3, _): "garden.stage.bud"
        case (_, .tomato): "garden.stage.ripe"
        default: "garden.stage.bloom"
        }
        return PillieLocalization.string(key, locale: locale)
    }

    private static func condition(of plant: GardenPlant, locale: Locale) -> String? {
        let key: String? = switch plant.dryness {
        case 1: "garden.condition.thirsty"
        case 2: "garden.condition.wilting"
        case 3...: "garden.condition.dried"
        default: nil
        }
        return key.map { PillieLocalization.string($0, locale: locale) }
    }
}
