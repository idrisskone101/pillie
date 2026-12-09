import Foundation

extension HeadKit {
    static let sunflower = HeadKit(
        count: 21, petals: ["sfP1", "sfP2", "sfP1", "sfP3", "sfP2", "sfP1", "sfP3"], petalWidth: 0.165,
        centre: "sfDisc", centreRadius: 0.55, sepals: ["sfBract"],
        sepalAngles: [-1.35, -0.95, -0.55, -0.18, 0.18, 0.55, 0.95, 1.35], sepalLength: 1.1,
        lift: 0.3, r0: 0.4, petalLength: 0.78, mass: 1.35
    )
}

extension PlantRecipe {
    @Sendable
    static func sunflower(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 13, start: .sun, sprout: .oval, habit: .soft)
        let st = b.stem(lengths: [0, 26, 98, 176, 222], lean: -0.03, curve: 0.14, w0: 9.4, w1: 6.6, f: 1.15, n: 7, kink: 0.05)
        b.head(on: st, kit: .sunflower, size: 1.08, bud: 2.3...3.05, opening: 3.15...3.95, tilt: 0.3)
        b.sprouts(on: st, off: 1.4...2.0)
        let leaves: [(d: Double, side: Double, part: String, length: Double)] = [
            (38, -1, "sfL1", 66), (64, 1, "sfL2", 70), (94, -1, "sfL2", 66), (124, 1, "sfL1", 60),
            (152, -1, "sfL3", 50), (178, 1, "sfL3", 40), (200, -1, "sfL3", 30),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index)
            b.leaf(on: st, leaf.part, at: .distance(leaf.d), side: leaf.side, a0: leaf.side * (1.12 - 0.04 * i),
                   size: b.size(leaf.part, length: leaf.length), on: (1.05 + 0.3 * i)...(1.9 + 0.3 * i), z: index < 3 ? -1 : 1,
                   curl: 0.3, f: 2.8)
        }
        return b
    }
}
