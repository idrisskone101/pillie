import Foundation

/// What can be done to one pot without a drag: VoiceOver's actions on a pot, on the wall and up close.
enum GardenPotAction: Hashable {
    /// The packet she carries goes into this empty pot.
    case plant(PlantKind)
    /// Opens the seed menu for this empty pot. What she picks goes straight in.
    case plantHere
    case water
    /// Cuts the plant back once, as a stroke of the shears does.
    case trim
    case remove
    case stepCloser
}

extension GardenPotAction {
    /// In the order VoiceOver offers them. A frozen garden takes no care, but its shelves can
    /// still be looked at closer.
    static func offered(for pot: Int, in garden: Garden, carrying: PlantKind?, isUpClose: Bool) -> [GardenPotAction] {
        var actions: [GardenPotAction] = []
        if !garden.isFrozen {
            if let plant = garden.plants[pot] {
                if !plant.isDead {
                    if garden.canWater(pot) { actions.append(.water) }
                    if !plant.isUnderground { actions.append(.trim) }
                }
                actions.append(.remove)
            } else {
                actions.append(carrying.map(GardenPotAction.plant) ?? .plantHere)
            }
        }
        if !isUpClose, carrying == nil { actions.append(.stepCloser) }
        return actions
    }

    /// The word for it in `pillie://debug/garden-action?do=`.
    var name: String {
        switch self {
        case .plant: "plant"
        case .plantHere: "plant_here"
        case .water: "water"
        case .trim: "trim"
        case .remove: "remove"
        case .stepCloser: "step_closer"
        }
    }
}

#if DEBUG
/// `pillie://debug/garden-action?pot=N&do=water`: a pot action as VoiceOver would ask for it,
/// for the simulator tools, which cannot press a custom action.
struct GardenPotActionLink: Equatable {
    let pot: Int
    let name: String

    init?(_ url: URL) {
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in query.last(where: { $0.name == name })?.value }
        guard let pot = value("pot").flatMap(Int.init), pot >= 0, let name = value("do") else { return nil }
        self.pot = pot
        self.name = name
    }

    /// The action the link names, if the pot offers it now.
    func action(in offered: [GardenPotAction]) -> GardenPotAction? {
        offered.first { $0.name == name }
    }
}
#endif
