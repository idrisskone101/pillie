import Foundation

/// The garden's words, in one place so the screen and VoiceOver say the same thing.
enum GardenCopy {
    /// A garden string by its catalog key. Only the tab's name is in the catalog so far, and each
    /// later ticket moves its own screen's strings there, translated. Until then a key the
    /// catalog lacks reads from `english`.
    static func text(_ key: String, locale: Locale) -> String {
        let found = PillieLocalization.string(key, locale: locale)
        return found == key ? english[key] ?? key : found
    }

    static func formatted(_ key: String, locale: Locale, arguments: CVarArg...) -> String {
        String(format: text(key, locale: locale), locale: locale, arguments: arguments)
    }

    private static let english = [
        "garden.seeds.title": "Seeds",
        "garden.can.full": "Can is full",
        "garden.can.full.hint": "Drag the can over your plants",
        "garden.plant.hint": "Drag a seed packet onto a pot",
        "garden.can.poured": "All watered",
        "garden.can.poured.hint": "The can fills when you check in tomorrow",
        "garden.can.empty": "Can is empty",
        "garden.can.empty.hint": "Check in today to fill it",
        "garden.can.break.hint": "It fills again after your break",
        "garden.can.label.full": "Full",
        "garden.can.label.empty": "Empty",
        "garden.can.water_all": "Water every plant",
        "garden.shelf.opens": "Opens at %lld days in a row",
        "garden.shelf.open_now": "Open now",
        "garden.plant.daisy": "Daisy",
        "garden.plant.tomato": "Tomato",
        "garden.pot.empty": "Empty pot",
        "garden.stage.seed": "Seed",
        "garden.stage.sprout": "Sprout",
        "garden.stage.leaves": "Leaves",
        "garden.stage.bud": "Bud",
        "garden.stage.bloom": "In bloom",
        "garden.stage.growing": "Growing",
        "garden.stage.ripe": "Ripe",
        "garden.condition.thirsty": "Thirsty",
        "garden.condition.wilting": "Wilting",
        "garden.condition.dried": "Dried out",
        "garden.action.plant": "Plant %@",
    ]

    static func name(of species: PlantSpecies, locale: Locale) -> String {
        switch species {
        case .daisy: GardenCopy.text("garden.plant.daisy", locale: locale)
        case .tomato: GardenCopy.text("garden.plant.tomato", locale: locale)
        }
    }

    /// "Daisy, Bud, Thirsty", or "Empty pot".
    static func pot(_ plant: GardenPlant?, locale: Locale) -> String {
        guard let plant else { return GardenCopy.text("garden.pot.empty", locale: locale) }
        let words = [plant.kind.drawn.map { name(of: $0, locale: locale) }, stage(of: plant, locale: locale), condition(of: plant, locale: locale)].compactMap { $0 }
        return words.joined(separator: ", ")
    }

    static func status(_ water: GardenWaterLevel, locale: Locale) -> String {
        let key = switch water {
        case .full: "garden.can.full"
        case .poured: "garden.can.poured"
        case .empty: "garden.can.empty"
        }
        return GardenCopy.text(key, locale: locale)
    }

    static func hint(_ water: GardenWaterLevel, hasPlants: Bool, isBreakDay: Bool, locale: Locale) -> String {
        let key = switch water {
        case .full: hasPlants ? "garden.can.full.hint" : "garden.plant.hint"
        case .poured: "garden.can.poured.hint"
        case .empty: isBreakDay ? "garden.can.break.hint" : "garden.can.empty.hint"
        }
        return GardenCopy.text(key, locale: locale)
    }

    static func streak(_ days: Int, locale: Locale) -> String? {
        switch days {
        case ...0: nil
        case 1: GardenCopy.text("shake.streak.day_one", locale: locale)
        default: GardenCopy.formatted("shake.streak.days_in_a_row", locale: locale, arguments: Int64(days))
        }
    }

    private static func stage(of plant: GardenPlant, locale: Locale) -> String {
        let key = switch (plant.stage, plant.kind) {
        case (.planted, _): "garden.stage.seed"
        case (.sprout, _): "garden.stage.sprout"
        case (.leaves, _): "garden.stage.leaves"
        case (.budding, .tomato): "garden.stage.growing"
        case (.budding, _): "garden.stage.bud"
        case (.grown, .tomato): "garden.stage.ripe"
        case (.grown, _): "garden.stage.bloom"
        }
        return GardenCopy.text(key, locale: locale)
    }

    private static func condition(of plant: GardenPlant, locale: Locale) -> String? {
        let key: String? = switch plant.condition {
        case .thirsty: "garden.condition.thirsty"
        case .wilting: "garden.condition.wilting"
        case .dried, .dead: "garden.condition.dried"
        case .fresh: nil
        }
        return key.map { GardenCopy.text($0, locale: locale) }
    }
}
