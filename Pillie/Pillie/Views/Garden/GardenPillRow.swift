import Foundation

/// The one row under the week on the pill taken screen: what this pill does for the garden
/// (board section 2). It is shown before the pill is logged, so it is a forecast.
struct GardenPillRow: Equatable {
    enum Seeds: Equatable { case one, four }

    /// The one thing the row says after the seeds, picked in this order, the first that holds.
    enum News: Equatable {
        case shelfOpened
        /// The first pill back, with missed days still open: cans are on sale until the day ends.
        case canOnSale
        /// No living plant. `seeds` is what she holds after the pill, `price` a daisy's.
        case nothingPlanted(seeds: Int, price: Int)
        case watered
        case thirsty
        case weekInARow
        case canFull
    }

    let seeds: Seeds
    let news: News

    /// `garden` is the garden after `changes`. Nil when the pill pays no seed today: a sugar pill,
    /// a break, a day already settled on track, or a seed paid only because the log was corrected.
    init?(changes: [GardenChange], garden: Garden) {
        let paid = changes.lazy.compactMap { change -> Seeds? in
            guard case .seedsPaid(_, let reason) = change else { return nil }
            switch reason {
            case .day: return .one
            case .seventhDay: return .four
            case .corrected: return nil
            }
        }.last
        // Only a pill that fills the can is today's own: anything else is an older day catching up.
        guard let paid, changes.contains(.canFilled) else { return nil }
        seeds = paid
        let opensShelf = changes.contains { change in
            if case .shelfOpened(_, by: .streak) = change { true } else { false }
        }
        news = if opensShelf {
            .shelfOpened
        } else if garden.canOffer != nil {
            .canOnSale
        } else if !garden.plants.values.contains(where: { !$0.isDead }) {
            .nothingPlanted(seeds: garden.seeds, price: PlantKind.daisy.row.price)
        } else if garden.watersItself {
            .watered
        } else if garden.plants.values.contains(where: \.isDry) {
            .thirsty
        } else if paid == .four {
            .weekInARow
        } else {
            .canFull
        }
    }

    var titleKey: String {
        switch seeds {
        case .one: "garden.pill.seeds.one"
        case .four: "garden.pill.seeds.four"
        }
    }

    /// `garden.pill.plant` takes the seeds held and the price.
    var subtitleKey: String {
        switch news {
        case .shelfOpened: "garden.pill.shelf"
        case .canOnSale: "garden.pill.can_on_sale"
        case .nothingPlanted: "garden.pill.plant"
        case .watered: "garden.pill.watered"
        case .thirsty: "garden.pill.thirsty"
        case .weekInARow: "garden.pill.week"
        case .canFull: "garden.pill.can_full"
        }
    }
}

extension Garden {
    /// What settling `days` would do, worked out on a copy, so nothing is kept. Nil while the
    /// garden is frozen (hidden, or without Plus), and until it has settled today: the changes
    /// of a garden that is behind hold older days too, and the row would credit them to this pill.
    func pillRow(settling days: [GardenDay], today: DayStamp) -> GardenPillRow? {
        guard !isFrozen, self.today == today else { return nil }
        var next = self
        let changes = next.settle(days, today: today)
        return GardenPillRow(changes: changes, garden: next)
    }
}
