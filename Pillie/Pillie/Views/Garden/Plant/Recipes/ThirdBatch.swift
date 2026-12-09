import Foundation

extension PlantRecipe {
    /// The last 24 plants (ENG-285).
    static let thirdBatch: [PlantKind: Build] = [
        .iris: iris, .ranunculus: ranunculus, .anemone: anemone, .allium: allium, .lupin: lupin, .snapdragon: snapdragon,
        .fuchsia: fuchsia, .morningglory: morningglory, .coneflower: coneflower, .calla: calla, .lilyvalley: lilyvalley,
        .chrysanthemum: chrysanthemum,
        .zucchini: zucchini, .broccoli: broccoli, .cabbage: cabbage, .potato: potato, .greenbean: greenbean, .leek: leek,
        .raspberry: raspberry, .lemon: lemon, .coriander: coriander, .oregano: oregano, .chamomile: chamomile, .bay: bay,
    ]
}
