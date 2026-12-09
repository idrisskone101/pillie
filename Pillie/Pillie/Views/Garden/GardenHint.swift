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
    case resting
    /// The pill waters the garden, so the tray has no can.
    case itself(Itself)

    enum Itself: Equatable {
        /// `at` is when today's pill was taken, when the screen knows it.
        case watered(at: Date?)
        case notWatered
        case resting
    }

    enum Action: Equatable {
        case waterAll, waterRest

        var key: String {
            switch self {
            case .waterAll: "garden.action.water_all"
            case .waterRest: "garden.action.water_rest"
            }
        }
    }

    /// What the can in the tray reads.
    enum Can: Equatable {
        case full, pouring, tomorrow, empty
    }

    /// `rainShelf` is the shelf under Water all's rain, counted from the lowest as the pots are.
    init(_ garden: Garden, isBreakDay: Bool, canIsLifted: Bool = false, rainShelf: Int? = nil, pillTakenAt: Date? = nil) {
        if garden.watersItself {
            self = .itself(garden.water != .empty ? .watered(at: pillTakenAt) : isBreakDay ? .resting : .notWatered)
            return
        }
        if let rainShelf {
            self = .raining(shelf: garden.shelves - rainShelf, of: garden.shelves)
            return
        }
        switch garden.water {
        case .full:
            if garden.plants.isEmpty {
                self = .nothingToWater
            } else if canIsLifted {
                self = .holdOverPlant
            } else if garden.hasPouredToday {
                self = .plantsToGo(garden.potsToWater.count)
            } else {
                self = .canFull
            }
        case .poured: self = .allWatered
        case .empty: self = isBreakDay ? .resting : .canEmpty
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
        case .itself(.watered(let at)): at == nil ? "garden.status.watered" : "garden.status.watered_at"
        case .itself(.notWatered): "garden.status.not_watered"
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
        case .resting, .itself(.resting): "garden.hint.nothing_dries"
        case .itself(.watered): "garden.hint.with_your_pill"
        case .itself(.notWatered): "garden.hint.pill_waters"
        }
    }

    var action: Action? {
        switch self {
        case .canFull: .waterAll
        case .plantsToGo: .waterRest
        default: nil
        }
    }

    /// Nil when the garden waters itself and the can has left the tray.
    var can: Can? {
        switch self {
        case .canFull, .holdOverPlant, .plantsToGo, .nothingToWater: .full
        case .raining: .pouring
        case .allWatered: .tomorrow
        case .canEmpty, .resting: .empty
        case .itself: nil
        }
    }
}
