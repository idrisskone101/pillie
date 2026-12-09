import Foundation

extension HeadKit {
    static let peony = HeadKit(
        count: 10, petals: ["pnP1", "pnP2", "pnP3", "pnP1", "pnP2"], petalWidth: 0.5, centre: "pnHeart", centreRadius: 0.7,
        sepals: ["pnSepal"], sepalAngles: [-1.0, -0.35, 0.35, 1.0], sepalLength: 1, lift: 0.3, r0: 0.08, petalLength: 0.98,
        radius: 48, mass: 1.2
    )
}

extension PlantRecipe {
    static func peony(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 94, start: .root, sprout: .none, habit: .soft)
        let g = TubeColors(body: "#8a9a44", light: "#b9c478", shade: "#66762c")
        let s0 = b.stem(lengths: [0, 22, 76, 140, 176], lean: -0.04, curve: 0.1, w0: 6.4, w1: 4.6, f: 1.5, kink: 0.1, kb: 5e7,
                        colors: g)
        b.head(on: s0, kit: .peony, size: 1.02, bud: 2.2...3.0, opening: 3.12...3.95, tilt: 0.12)
        let s1 = b.stem(lengths: [0, 0, 40, 104, 138], lean: 0.4, curve: 0.06, w0: 5.4, w1: 4, f: 1.7, dx: 5, n: 5, kb: 5e7,
                        colors: g)
        b.head(on: s1, kit: .peony, size: 0.84, bud: 2.6...3.25, opening: 3.35...4.0, tilt: 0.22)
        let s2 = b.stem(lengths: [0, 0, 30, 86, 116], lean: -0.46, curve: -0.06, w0: 5.2, w1: 3.8, f: 1.8, dx: -5, n: 5,
                        kb: 5e7, colors: g)
        b.head(on: s2, kit: .peony, size: 0.7, bud: 2.9...3.5, opening: 3.7...4.4, tilt: -0.2)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 1.0, size: b.size(part, length: len), on: on, z: z,
                   curl: 0.28, f: 3)
        }
        lf(s0, "pnL1", 30, -1, 48, 1.15...2.0, z: -1)
        lf(s0, "pnL1", 56, 1, 52, 1.35...2.2, z: -1)
        lf(s0, "pnL2", 88, -1, 46, 1.8...2.7)
        lf(s0, "pnL1", 118, 1, 42, 2.2...3.0)
        lf(s0, "pnL2", 146, -1, 32, 2.6...3.3)
        lf(s1, "pnL1", 34, 1, 46, 1.7...2.6, z: -1)
        lf(s1, "pnL2", 66, -1, 40, 2.2...3.0)
        lf(s1, "pnL2", 98, 1, 34, 2.7...3.4)
        lf(s2, "pnL1", 28, -1, 44, 1.8...2.7, z: -1)
        lf(s2, "pnL2", 56, 1, 38, 2.4...3.1)
        lf(s2, "pnL2", 84, -1, 30, 2.8...3.5)
        return b
    }
}
