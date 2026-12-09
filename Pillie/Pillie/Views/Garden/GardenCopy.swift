import Foundation

/// The garden's words, in one place so the screen and VoiceOver say the same thing.
enum GardenCopy {
    /// A garden string by its catalog key. The wall's strings are in the catalog, and each later
    /// ticket moves its own screen's strings there, translated. Until then a key the catalog
    /// lacks reads from `english`.
    static func text(_ key: String, locale: Locale) -> String {
        let found = PillieLocalization.string(key, locale: locale)
        return found == key ? english[key] ?? key : found
    }

    static func formatted(_ key: String, locale: Locale, arguments: CVarArg...) -> String {
        String(format: text(key, locale: locale), locale: locale, arguments: arguments)
    }

    private static let english = [
        "garden.can.water_all": "Water every plant",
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
    ]

    /// The name on the seed packet. Each batch of plants adds its names to the catalog as `garden.plant.<kind>`.
    static func name(of kind: PlantKind, locale: Locale) -> String {
        GardenCopy.text("garden.plant.\(kind.rawValue)", locale: locale)
    }

    /// "Daisy, Bud, Thirsty", or "Empty pot".
    static func pot(_ plant: GardenPlant?, locale: Locale) -> String {
        guard let plant else { return GardenCopy.text("garden.pot.empty", locale: locale) }
        let words = [name(of: plant.kind, locale: locale), stage(of: plant, locale: locale), condition(of: plant, locale: locale)].compactMap { $0 }
        return words.joined(separator: ", ")
    }

    /// "Full", "Tomorrow" once every plant has had today's water, or "Empty".
    static func canLabel(_ water: GardenWaterLevel, locale: Locale) -> String {
        let key = switch water {
        case .full: "garden.can.label.full"
        case .poured: "garden.can.label.tomorrow"
        case .empty: "garden.can.label.empty"
        }
        return GardenCopy.text(key, locale: locale)
    }

    /// "Opens at 7 days in a row, or 15 seeds", over the outline of the next shelf.
    static func shelfOpens(_ unlock: GardenShelf.Unlock, locale: Locale) -> String {
        GardenCopy.formatted(
            "garden.shelf.opens", locale: locale,
            arguments: GardenCopy.formatted("history.day.streak", locale: locale, arguments: unlock.streak), seeds(unlock.seeds, locale: locale)
        )
    }

    /// "Shelf 5 opens at 60 days, or 60 seeds", pinned over a wall the open shelves fill.
    static func nextShelfOpens(_ shelf: Int, _ unlock: GardenShelf.Unlock, locale: Locale) -> String {
        GardenCopy.formatted(
            "garden.shelf.next_opens", locale: locale,
            arguments: shelf, GardenCopy.formatted("home.countdown.days", locale: locale, arguments: unlock.streak), seeds(unlock.seeds, locale: locale)
        )
    }

    static func shelvesAbove(_ count: Int, locale: Locale) -> String {
        GardenCopy.formatted("garden.shelves.above", locale: locale, arguments: count)
    }

    static func shelvesBelow(_ count: Int, locale: Locale) -> String {
        GardenCopy.formatted("garden.shelves.below", locale: locale, arguments: count)
    }

    /// A seed menu tab: "Flowers".
    static func group(_ group: PlantGroup, locale: Locale) -> String {
        GardenCopy.text("garden.seeds.group.\(group.rawValue)", locale: locale)
    }

    /// What a plant goes into the soil as: "Bulb".
    static func start(of kind: PlantKind, locale: Locale) -> String {
        GardenCopy.text("garden.start.\(startKey(kind.row.start))", locale: locale)
    }

    /// "Goes in as a bulb. Grown after 4 waterings."
    static func goesIn(_ kind: PlantKind, locale: Locale) -> String {
        GardenCopy.text("garden.seeds.goes_in.\(startKey(kind.row.start))", locale: locale)
    }

    /// A seed menu tile for VoiceOver: "Daffodil, Bulb, 10 seeds".
    static func tile(_ kind: PlantKind, locale: Locale) -> String {
        [name(of: kind, locale: locale), start(of: kind, locale: locale), seeds(kind.row.price, locale: locale)].joined(separator: ", ")
    }

    /// An empty pot while she carries a packet, for VoiceOver: "Plant Daffodil".
    static func plantAction(_ kind: PlantKind, locale: Locale) -> String {
        GardenCopy.formatted("garden.action.plant", locale: locale, arguments: name(of: kind, locale: locale))
    }

    /// "Seeds, 13", the seed count chips' label.
    static func seedChip(_ count: Int, locale: Locale) -> String {
        "\(GardenCopy.text("garden.seeds.title", locale: locale)), \(count.formatted(.number.locale(locale)))"
    }

    static func seeds(_ count: Int, locale: Locale) -> String {
        GardenCopy.formatted("garden.count.seeds", locale: locale, arguments: count)
    }

    private static func startKey(_ start: PlantStart) -> String {
        switch start {
        case .seeds: "seeds"
        case .bulb: "bulb"
        case .youngPlant: "young_plant"
        case .corm: "corm"
        case .tuber: "tuber"
        case .bareRoot: "bare_root"
        case .rhizome: "rhizome"
        case .pip: "pip"
        case .crown: "crown"
        case .onionSet: "onion_set"
        case .clove: "clove"
        case .seedPotato: "seed_potato"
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
