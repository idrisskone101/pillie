import Foundation

extension FruitKit {
    static let bellpepper = FruitKit(
        body: "bpBody", cap: "bpCap", capWidth: 0.78, capK: 0.56, isBall: false,
        unripe: UnripeColor(id: "bp", lo: .init(r: 60, g: 130, b: 40), hi: .init(r: 190, g: 220, b: 130), mid: .init(r: 240, g: 200, b: 60))
    )
}

extension PlantRecipe {
    static func bellpepper(parts: PlantParts) -> RigBody {
        fruitBush(parts: parts, seed: 121, FruitBush(
            prefix: "bp", height: 162, lean: 0.04, leaf: 48, flower: 15,
            colors: TubeColors(body: "#7fa844", light: "#b2cc78", shade: "#5a802c"), kit: .bellpepper,
            fruit: [
                .init(stalk: 0, at: 0.46, side: -1, out: 13, length: 42, green: 2.5, ripe: 3.3),
                .init(stalk: 0, at: 0.68, side: 1, out: 12, length: 40, green: 2.7, ripe: 3.4),
                .init(stalk: 1, at: 0.22, side: 1, out: 11, length: 38, green: 2.9, ripe: 3.55),
                .init(stalk: 2, at: 0.2, side: -1, out: 10, length: 34, green: 3.0, ripe: 3.6),
            ]
        ))
    }
}
