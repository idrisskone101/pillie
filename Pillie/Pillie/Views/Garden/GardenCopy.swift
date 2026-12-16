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
        "garden.pot.empty": "Empty pot",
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

    /// The word after a plant's name on its label up close: how dry it is, or its stage while it is fresh.
    static func state(of plant: GardenPlant, locale: Locale) -> (word: String, isDry: Bool) {
        if let dry = condition(of: plant, locale: locale) { return (dry, true) }
        return (stage(of: plant, locale: locale), false)
    }

    /// "Full", "Pouring" while Water all rains, "Tomorrow" once every plant has had today's water,
    /// "Empty", or "Resting" on a day with nothing to take.
    static func canLabel(_ can: GardenHint.Can, locale: Locale) -> String {
        let key = switch can {
        case .full: "garden.can.label.full"
        case .pouring: "garden.can.label.pouring"
        case .tomorrow: "garden.can.label.tomorrow"
        case .empty: "garden.can.label.empty"
        case .resting: "garden.can.label.resting"
        }
        return GardenCopy.text(key, locale: locale)
    }

    /// The hint row's two halves: "Can’s full" and "6 plants still to go", or "Watered at 8:02 AM" and "with your check-in".
    static func line(_ hint: GardenHint, locale: Locale) -> (status: String, hint: String) {
        if case .onSale(let base, let missedDays) = hint {
            let own = line(base, locale: locale)
            return base.keepsHintOnSale ? own : (own.status, formatted(hint.hintKey, locale: locale, arguments: missedDays))
        }
        let status = switch hint {
        case .itself(.watered(let at?)):
            formatted(hint.statusKey, locale: locale, arguments: at.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)))
        case .nothingPlanted(.headStart(let shelves, _), _): formatted(hint.statusKey, locale: locale, arguments: shelves)
        case .nothingPlanted(.seeds(let seeds, _), _): formatted(hint.statusKey, locale: locale, arguments: seeds)
        default:
            text(hint.statusKey, locale: locale)
        }
        let detail = switch hint {
        case .canFull(worn: .patch(let day, let days)?), .canFull(worn: .ring(let day, let days)?):
            formatted(hint.hintKey, locale: locale, arguments: day, days)
        case .nothingPlanted(.headStart(_, let days), _): formatted(hint.hintKey, locale: locale, arguments: days)
        case .nothingPlanted(.seeds(_, let price), _): formatted(hint.hintKey, locale: locale, arguments: price)
        case .plantsToGo(let count): formatted(hint.hintKey, locale: locale, arguments: count)
        case .raining(let shelf, let shelves): formatted(hint.hintKey, locale: locale, arguments: shelf, shelves)
        case .resting(.breakDay(let day, let days)), .itself(.resting(.breakDay(let day, let days))):
            formatted(hint.hintKey, locale: locale, arguments: day, days)
        case .trouble(.dry(_, let missedDays), _): formatted(hint.hintKey, locale: locale, arguments: missedDays)
        default: text(hint.hintKey, locale: locale)
        }
        return (status, detail)
    }

    /// The row on the pill taken screen: "1 seed earned" and "The can is full and ready to pour".
    static func pillRow(_ row: GardenPillRow, locale: Locale) -> (title: String, subtitle: String) {
        let subtitle = if case .nothingPlanted(let seeds, let price) = row.news {
            formatted(row.subtitleKey, locale: locale, arguments: Int64(seeds), Int64(price))
        } else {
            text(row.subtitleKey, locale: locale)
        }
        return (text(row.titleKey, locale: locale), subtitle)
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

    /// "It opens by itself in 4 days, at 7 days in a row. Or open it today for 15 seeds.", or, when
    /// seeds are missing, "… Opening it today costs 15 seeds and you have 3."
    static func shelfSheetBody(_ offer: ShelfOffer, locale: Locale) -> String {
        let days = GardenCopy.formatted("home.countdown.days", locale: locale, arguments: offer.daysLeft)
        let streak = GardenCopy.formatted("history.day.streak", locale: locale, arguments: offer.unlock.streak)
        let price = seeds(offer.unlock.seeds, locale: locale)
        return offer.missing == 0
            ? GardenCopy.formatted("garden.shelf.sheet.body", locale: locale, arguments: days, streak, price)
            : GardenCopy.formatted("garden.shelf.sheet.body_short", locale: locale, arguments: days, streak, price, offer.seeds)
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

    /// What VoiceOver calls a pot action.
    static func action(_ action: GardenPotAction, locale: Locale) -> String {
        switch action {
        case .plant(let kind): plantAction(kind, locale: locale)
        case .plantHere: text("garden.action.plant_here", locale: locale)
        case .water: text("garden.home.water", locale: locale)
        case .trim: text("garden.action.trim", locale: locale)
        case .remove: text("garden.action.remove", locale: locale)
        case .stepCloser: text("garden.action.step_closer", locale: locale)
        }
    }

    /// The Home card as VoiceOver reads it: "Garden, Can’s full, 6 plants still to go, 13 seeds".
    static func homeCard(_ row: HomeGardenRow, seeds: Int, locale: Locale) -> String {
        let words = line(row.hint, locale: locale)
        return [text("garden.navigation.title", locale: locale), words.status, words.hint, GardenCopy.seeds(seeds, locale: locale)].joined(separator: ", ")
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
        plant.condition.key.map { GardenCopy.text($0, locale: locale) }
    }
}
