import Foundation

/// The one line under the wall: a status word, what to do about it, and the button beside it
/// when there is something to tap. One case is shown at a time, picked from the garden and what
/// the screen is doing, and it also says what the can in the tray reads.
enum GardenHint: Equatable {
    case canFull
    /// The can is up with water in it.
    case holdOverPlant
    /// Some plants drank today's water and this many still wait for it.
    case plantsToGo(Int)
    /// Water all is raining on shelf `shelf` of `shelves`, counted from the top.
    case raining(shelf: Int, of: Int)
    case nothingToWater
    case allWatered
    case canEmpty
    case resting(Rest)
    /// Plants are dry or dead. `hasCan` is false when the pill waters the garden.
    case trouble(Trouble, hasCan: Bool)
    /// The pill waters the garden, so the tray has no can.
    case itself(Itself)
    /// Cans cover every missed day behind today and every living plant is fresh. `hasCan` is
    /// false when the pill waters the garden.
    case covered(hasCan: Bool)
    /// Cans are for sale for the open run of missed days: the row reads as `base` with its own
    /// count of missed days, and Buy a can takes the place of Water all until the day ends.
    indirect case onSale(GardenHint, missedDays: Int)

    /// Today has nothing to take.
    enum Rest: Equatable {
        /// Day `day` of a break `of` days long, counted from 1.
        case breakDay(Int, of: Int)
        /// A skipped day, or another day with nothing to take.
        case day
    }

    enum Trouble: Equatable {
        /// The driest living plant, and the open run of missed days behind today.
        case dry(GardenPlant.Condition, missedDays: Int)
        case dead(plants: Int)
    }

    enum Itself: Equatable {
        /// `at` is when today's pill was taken, when the screen knows it.
        case watered(at: Date?)
        case notWatered
        case resting(Rest)
    }

    enum Action: Equatable {
        case waterAll, waterRest, buyCan

        var key: String {
            switch self {
            case .waterAll: "garden.action.water_all"
            case .waterRest: "garden.action.water_rest"
            case .buyCan: "garden.action.buy_can"
            }
        }
    }

    /// What the can in the tray reads.
    enum Can: Equatable {
        case full, pouring, tomorrow, empty, resting
    }

    /// `rest` is nil on a day with a pill to take. `rainShelf` is the shelf under Water all's
    /// rain, counted from the lowest as the pots are.
    init(_ garden: Garden, rest: Rest?, canIsLifted: Bool = false, rainShelf: Int? = nil, pillTakenAt: Date? = nil) {
        let base = GardenHint(base: garden, rest: rest, canIsLifted: canIsLifted, rainShelf: rainShelf, pillTakenAt: pillTakenAt)
        if let offer = garden.canOffer, !canIsLifted, rainShelf == nil {
            self = .onSale(base, missedDays: offer.missedDays)
        } else {
            self = base
        }
    }

    private init(base garden: Garden, rest: Rest?, canIsLifted: Bool, rainShelf: Int?, pillTakenAt: Date?) {
        let hasCan = !garden.watersItself
        if hasCan, let rainShelf {
            self = .raining(shelf: garden.shelves - rainShelf, of: garden.shelves)
            return
        }
        let living = garden.plants.values.filter { !$0.isDead }
        let dead = garden.plants.count - living.count
        // A can filled over a wall with no living plant reads as poured, so the dead win here.
        if dead > 0, living.isEmpty || garden.water == .empty {
            self = .trouble(.dead(plants: dead), hasCan: hasCan)
            return
        }
        switch (garden.water, hasCan) {
        case (.empty, _):
            if let rest {
                self = hasCan ? .resting(rest) : .itself(.resting(rest))
            } else if let driest = living.map(\.condition).max(), driest > .fresh {
                self = .trouble(.dry(driest, missedDays: garden.missedDays), hasCan: hasCan)
            } else if garden.isRunCovered {
                self = .covered(hasCan: hasCan)
            } else {
                self = hasCan ? .canEmpty : .itself(.notWatered)
            }
        case (_, false):
            self = .itself(.watered(at: pillTakenAt))
        case (.full, true):
            if garden.plants.isEmpty {
                self = .nothingToWater
            } else if canIsLifted {
                self = .holdOverPlant
            } else if garden.hasPouredToday {
                self = .plantsToGo(garden.potsToWater.count)
            } else {
                self = .canFull
            }
        case (.poured, true):
            self = .allWatered
        }
    }

    var statusKey: String {
        switch self {
        case .canFull, .holdOverPlant, .plantsToGo: "garden.status.can_full"
        case .raining: "garden.status.watering"
        case .nothingToWater: "garden.status.nothing_to_water"
        case .allWatered: "garden.status.all_watered"
        case .canEmpty: "garden.status.can_empty"
        case .resting, .itself(.resting): "garden.status.resting"
        case .trouble(.dry(let condition, _), _): condition.key ?? "garden.condition.dried"
        case .trouble(.dead, _): "garden.status.no_water_helps"
        case .itself(.watered(let at)): at == nil ? "garden.status.watered" : "garden.status.watered_at"
        case .itself(.notWatered): "garden.status.not_watered"
        case .covered: "garden.status.watered"
        case .onSale(let base, _): base.statusKey
        }
    }

    var hintKey: String {
        switch self {
        case .canFull: "garden.hint.drag_to_pour"
        case .holdOverPlant: "garden.hint.hold_over_plant"
        case .plantsToGo: "garden.hint.plants_to_go"
        case .raining: "garden.hint.shelf_of"
        case .nothingToWater: "garden.hint.plant_first"
        case .allWatered: "garden.hint.fills_tomorrow"
        case .canEmpty: "garden.hint.pill_fills"
        case .resting(.breakDay), .itself(.resting(.breakDay)): "garden.hint.break_day"
        case .resting(.day), .itself(.resting(.day)): "garden.hint.nothing_dries"
        case .trouble(.dry(_, missedDays: 0), let hasCan): hasCan ? "garden.hint.pill_fills" : "garden.hint.pill_waters"
        case .trouble(.dry(_, missedDays: 1...2), _): "garden.hint.missed_days"
        case .trouble(.dry, _): "garden.hint.one_more"
        case .trouble(.dead, _): "garden.hint.cut_at_soil"
        case .itself(.watered): "garden.hint.with_your_pill"
        case .itself(.notWatered): "garden.hint.pill_waters"
        case .covered: "garden.hint.covered"
        case .onSale(let base, _): base.keepsHintOnSale ? base.hintKey : "garden.hint.missed_days"
        }
    }

    /// Trouble and a day of rest already say what matters more than the count of missed days,
    /// so they keep their own words beside Buy a can.
    var keepsHintOnSale: Bool {
        switch self {
        case .trouble, .resting, .itself(.resting): true
        default: false
        }
    }

    var action: Action? {
        switch self {
        case .canFull: .waterAll
        case .plantsToGo: .waterRest
        case .onSale: .buyCan
        default: nil
        }
    }

    /// The water button Buy a can took the place of, kept for VoiceOver.
    var actionSetAside: Action? {
        if case .onSale(let base, _) = self { base.action } else { nil }
    }

    /// Nil when the garden waters itself and the can has left the tray.
    var can: Can? {
        switch self {
        case .canFull, .holdOverPlant, .plantsToGo, .nothingToWater: .full
        case .raining: .pouring
        case .allWatered: .tomorrow
        case .canEmpty, .trouble(_, hasCan: true), .covered(hasCan: true): .empty
        case .resting: .resting
        case .trouble, .itself, .covered: nil
        case .onSale(let base, _): base.can
        }
    }

    /// Plants are drying or dead: the row's dot turns amber.
    var isWarning: Bool {
        switch self {
        case .trouble: true
        case .onSale(let base, _): base.isWarning
        default: false
        }
    }
}

extension GardenPlant.Condition {
    /// The word a pot's label and the hint row use. Nil for a fresh plant, which says nothing.
    var key: String? {
        switch self {
        case .fresh: nil
        case .thirsty: "garden.condition.thirsty"
        case .wilting: "garden.condition.wilting"
        case .dried: "garden.condition.dried"
        case .dead: "garden.condition.dead"
        }
    }
}
