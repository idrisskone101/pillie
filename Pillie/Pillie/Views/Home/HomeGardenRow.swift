import Foundation

/// The row under the Home card's title (`.gcan`): the tray's hint as Home says it, the picture
/// beside it and the button after it. Home has no can to drag, so a full can counts the plants.
struct HomeGardenRow: Equatable {
    enum Picture: Equatable {
        case can(hasWater: Bool)
        /// A day with nothing to take.
        case moon
        /// The pill waters the garden, so there is no can.
        case drops
    }

    /// `.gb`: Water while there is water to pour, Open for looking. Both open the Garden tab.
    enum Button: Equatable {
        case water, open

        var key: String {
            switch self {
            case .water: "garden.home.water"
            case .open: "garden.home.open"
            }
        }
    }

    let hint: GardenHint

    init(_ garden: Garden, rest: GardenHint.Rest?, pillTakenAt: Date? = nil) {
        let hint = GardenHint(garden, rest: rest, pillTakenAt: pillTakenAt)
        if case .canFull = hint {
            self.hint = .plantsToGo(garden.potsToWater.count)
        } else {
            self.hint = hint
        }
    }

    var picture: Picture {
        switch hint.can {
        case .resting: .moon
        case .full, .pouring: .can(hasWater: true)
        case .tomorrow, .empty: .can(hasWater: false)
        case nil:
            if case .itself(.resting) = hint { .moon } else { .drops }
        }
    }

    /// Nil when today's pill is the only thing to do.
    var button: Button? {
        switch hint {
        case .canFull, .holdOverPlant, .plantsToGo, .raining: .water
        case .canEmpty, .resting, .itself(.notWatered), .itself(.resting): nil
        // Cans are bought in the Garden tab, so a row with cans on sale offers the way in.
        case .nothingPlanted, .allWatered, .trouble, .itself(.watered), .covered, .onSale, .shears: .open
        }
    }
}

extension Garden {
    /// The shelves the Home card shows, lowest first: two neighbours, the pair where today
    /// changes the most plants. Ties go to the lower pair.
    var homeShelves: Range<Int> {
        guard shelves > 2 else { return 0..<shelves }
        let changing: [Int] = (0..<shelves).map { shelf in
            (0..<Self.potsPerShelf).count { column in
                guard let plant = plants[shelf * Self.potsPerShelf + column], !plant.isDead else { return false }
                return plant.stage < .grown || plant.isDry
            }
        }
        let pairs: [Int] = (0..<shelves - 1).map { changing[$0] + changing[$0 + 1] }
        // `max` keeps the first of equals, which is the lower pair.
        let lower = pairs.indices.max { pairs[$0] < pairs[$1] } ?? 0
        return lower..<lower + 2
    }
}
