import Foundation

extension PlantRecipe {
    /// The first 24 plants (ENG-283).
    static let firstBatch: [PlantKind: Build] = [
        .daisy: daisy, .tulip: tulip, .daffodil: daffodil, .sunflower: sunflower, .poppy: poppy, .rose: rose,
        .lavender: lavender, .bluebell: bluebell, .marigold: marigold, .zinnia: zinnia, .cosmos: cosmos, .pansy: pansy,
        .tomato: tomato, .strawberry: strawberry, .chili: chili, .carrot: carrot, .radish: radish, .lettuce: lettuce,
        .onion: onion, .pea: pea, .basil: basil, .mint: mint, .rosemary: rosemary, .chives: chives,
    ]
}
