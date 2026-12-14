import Foundation

extension FruitKit {
    static let eggplant = FruitKit(
        body: "egBody", cap: "egCap", capWidth: 0.86, capK: 0.5, isBall: false,
        unripe: UnripeColor(id: "eg", lo: .init(r: 150, g: 170, b: 120), hi: .init(r: 230, g: 230, b: 206), mid: .init(r: 190, g: 150, b: 204))
    )
}

extension PlantRecipe {
    static func eggplant(parts: PlantParts) -> RigBody {
        fruitBush(parts: parts, seed: 118, FruitBush(
            prefix: "eg", height: 176, lean: -0.04, leaf: 54, flower: 21,
            colors: TubeColors(body: "#7d8f58", light: "#b0bf8a", shade: "#58683a"), kit: .eggplant,
            fruit: [
                .init(stalk: 0, at: 0.5, side: 1, out: 15, length: 54, green: 2.5, ripe: 3.3),
                .init(stalk: 0, at: 0.7, side: -1, out: 13, length: 48, green: 2.7, ripe: 3.4),
                .init(stalk: 1, at: 0.2, side: 1, out: 12, length: 46, green: 2.9, ripe: 3.55),
                .init(stalk: 2, at: 0.18, side: -1, out: 11, length: 40, green: 3.0, ripe: 3.6),
                .init(stalk: 0, at: 0.38, side: -1, out: 13, length: 48, green: 2.6, ripe: 3.35),
            ]
        ))
    }
}
