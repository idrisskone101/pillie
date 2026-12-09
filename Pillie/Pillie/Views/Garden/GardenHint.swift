import Foundation

/// The one line under the wall: a status word, then what to do about it. One case is shown at a
/// time, picked from the garden's state. Later tickets add their cases here.
enum GardenHint: Equatable {
    case canFull
    case nothingToWater
    case allWatered
    case canEmpty
    case resting

    init(_ garden: Garden, isBreakDay: Bool) {
        switch garden.water {
        case .full: self = garden.plants.isEmpty ? .nothingToWater : .canFull
        case .poured: self = .allWatered
        case .empty: self = isBreakDay ? .resting : .canEmpty
        }
    }

    var statusKey: String {
        switch self {
        case .canFull: "garden.status.can_full"
        case .nothingToWater: "garden.status.nothing_to_water"
        case .allWatered: "garden.status.all_watered"
        case .canEmpty: "garden.status.can_empty"
        case .resting: "garden.status.resting"
        }
    }

    var hintKey: String {
        switch self {
        case .canFull: "garden.hint.drag_to_pour"
        case .nothingToWater: "garden.hint.plant_first"
        case .allWatered: "garden.hint.fills_tomorrow"
        case .canEmpty: "garden.hint.pill_fills"
        case .resting: "garden.hint.nothing_dries"
        }
    }
}
