import Foundation

/// The plant table: every plant the garden can hold, with its group, its price in seeds and
/// what it is planted as. The rows are `swift-port-kit/species.json`.
enum PlantKind: String, Codable, CaseIterable, Sendable {
    case daisy, tulip, daffodil, sunflower, poppy, rose
    case lavender, bluebell, marigold, zinnia, cosmos, pansy
    case crocus, hyacinth, snowdrop, lily, dahlia, peony
    case foxglove, geranium, cornflower, nasturtium, sweetpea, hydrangea
    case iris, ranunculus, anemone, allium, lupin, snapdragon
    case fuchsia, morningglory, coneflower, calla, lilyvalley, chrysanthemum
    case tomato, strawberry, chili, carrot, radish, lettuce
    case onion, pea, cucumber, eggplant, bellpepper, pumpkin
    case beetroot, garlic, corn, blueberry, zucchini, broccoli
    case cabbage, potato, greenbean, leek, raspberry, lemon
    case basil, mint, rosemary, chives, parsley, thyme
    case sage, dill, coriander, oregano, chamomile, bay

    var row: PlantRow {
        switch self {
        case .daisy: PlantRow(group: .flowers, price: 5, start: .seeds)
        case .tulip: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .daffodil: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .sunflower: PlantRow(group: .flowers, price: 20, start: .seeds)
        case .poppy: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .rose: PlantRow(group: .flowers, price: 20, start: .youngPlant)
        case .lavender: PlantRow(group: .flowers, price: 20, start: .youngPlant)
        case .bluebell: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .marigold: PlantRow(group: .flowers, price: 5, start: .seeds)
        case .zinnia: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .cosmos: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .pansy: PlantRow(group: .flowers, price: 5, start: .seeds)
        case .crocus: PlantRow(group: .flowers, price: 10, start: .corm)
        case .hyacinth: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .snowdrop: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .lily: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .dahlia: PlantRow(group: .flowers, price: 10, start: .tuber)
        case .peony: PlantRow(group: .flowers, price: 20, start: .bareRoot)
        case .foxglove: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .geranium: PlantRow(group: .flowers, price: 10, start: .youngPlant)
        case .cornflower: PlantRow(group: .flowers, price: 5, start: .seeds)
        case .nasturtium: PlantRow(group: .flowers, price: 5, start: .seeds)
        case .sweetpea: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .hydrangea: PlantRow(group: .flowers, price: 20, start: .youngPlant)
        case .iris: PlantRow(group: .flowers, price: 10, start: .rhizome)
        case .ranunculus: PlantRow(group: .flowers, price: 10, start: .corm)
        case .anemone: PlantRow(group: .flowers, price: 10, start: .corm)
        case .allium: PlantRow(group: .flowers, price: 10, start: .bulb)
        case .lupin: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .snapdragon: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .fuchsia: PlantRow(group: .flowers, price: 20, start: .youngPlant)
        case .morningglory: PlantRow(group: .flowers, price: 5, start: .seeds)
        case .coneflower: PlantRow(group: .flowers, price: 10, start: .seeds)
        case .calla: PlantRow(group: .flowers, price: 10, start: .rhizome)
        case .lilyvalley: PlantRow(group: .flowers, price: 10, start: .pip)
        case .chrysanthemum: PlantRow(group: .flowers, price: 10, start: .youngPlant)
        case .tomato: PlantRow(group: .food, price: 10, start: .seeds)
        case .strawberry: PlantRow(group: .food, price: 10, start: .crown)
        case .chili: PlantRow(group: .food, price: 10, start: .seeds)
        case .carrot: PlantRow(group: .food, price: 5, start: .seeds)
        case .radish: PlantRow(group: .food, price: 5, start: .seeds)
        case .lettuce: PlantRow(group: .food, price: 5, start: .seeds)
        case .onion: PlantRow(group: .food, price: 10, start: .onionSet)
        case .pea: PlantRow(group: .food, price: 10, start: .seeds)
        case .cucumber: PlantRow(group: .food, price: 10, start: .seeds)
        case .eggplant: PlantRow(group: .food, price: 10, start: .seeds)
        case .bellpepper: PlantRow(group: .food, price: 10, start: .seeds)
        case .pumpkin: PlantRow(group: .food, price: 20, start: .seeds)
        case .beetroot: PlantRow(group: .food, price: 5, start: .seeds)
        case .garlic: PlantRow(group: .food, price: 10, start: .clove)
        case .corn: PlantRow(group: .food, price: 10, start: .seeds)
        case .blueberry: PlantRow(group: .food, price: 20, start: .youngPlant)
        case .zucchini: PlantRow(group: .food, price: 5, start: .seeds)
        case .broccoli: PlantRow(group: .food, price: 10, start: .seeds)
        case .cabbage: PlantRow(group: .food, price: 10, start: .seeds)
        case .potato: PlantRow(group: .food, price: 10, start: .seedPotato)
        case .greenbean: PlantRow(group: .food, price: 5, start: .seeds)
        case .leek: PlantRow(group: .food, price: 10, start: .seeds)
        case .raspberry: PlantRow(group: .food, price: 20, start: .youngPlant)
        case .lemon: PlantRow(group: .food, price: 20, start: .youngPlant)
        case .basil: PlantRow(group: .herbs, price: 5, start: .seeds)
        case .mint: PlantRow(group: .herbs, price: 10, start: .youngPlant)
        case .rosemary: PlantRow(group: .herbs, price: 20, start: .youngPlant)
        case .chives: PlantRow(group: .herbs, price: 5, start: .seeds)
        case .parsley: PlantRow(group: .herbs, price: 5, start: .seeds)
        case .thyme: PlantRow(group: .herbs, price: 10, start: .youngPlant)
        case .sage: PlantRow(group: .herbs, price: 10, start: .youngPlant)
        case .dill: PlantRow(group: .herbs, price: 5, start: .seeds)
        case .coriander: PlantRow(group: .herbs, price: 5, start: .seeds)
        case .oregano: PlantRow(group: .herbs, price: 10, start: .youngPlant)
        case .chamomile: PlantRow(group: .herbs, price: 5, start: .seeds)
        case .bay: PlantRow(group: .herbs, price: 20, start: .youngPlant)
        }
    }
}

struct PlantRow: Equatable, Sendable {
    let group: PlantGroup
    /// In seeds: 5, 10 or 20 by how long the plant takes.
    let price: Int
    let start: PlantStart
}

enum PlantGroup: String, CaseIterable, Sendable {
    case flowers, food, herbs
}

/// What goes into the soil when a plant is planted.
enum PlantStart: String, CaseIterable, Sendable {
    case seeds, bulb, youngPlant, corm, tuber, bareRoot
    case rhizome, pip, crown, onionSet, clove, seedPotato
}
