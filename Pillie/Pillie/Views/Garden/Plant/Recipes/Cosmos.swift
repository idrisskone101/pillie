import Foundation

extension HeadKit {
    static let cosmos = HeadKit(
        count: 8, petals: ["coP1", "coP2", "coP3"], petalWidth: 0.33, centre: "coDisc", centreRadius: 0.2,
        sepals: ["coSepal"], sepalAngles: [-1.0, -0.35, 0.35, 1.0], lift: 0.25, r0: 0.1, petalLength: 0.95, radius: 40,
        mass: 0.5, jitter: 0.6
    )
}

extension PlantRecipe {
    @Sendable
    static func cosmos(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 52, start: .needle, sprout: .narrow, habit: .soft)
        let g = TubeColors(body: "#7ea552", light: "#b2cc86", shade: "#5a7f38")
        let s0 = b.stem(lengths: [0, 24, 86, 170, 216], lean: 0.04, curve: -0.1, w0: 4.4, w1: 2.8, f: 1.4, n: 7, kink: 0.1,
                        kb: 1.5e8, colors: g)
        b.head(on: s0, kit: .cosmos, size: 1, bud: 2.3...3.0, opening: 3.12...3.95, tilt: -0.1)
        let b1 = b.stem(lengths: [0, 0, 0, 74, 116], lean: 0.5, curve: -0.3, w0: 3.2, w1: 2.4, f: 1.8, n: 5, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 84)
        b.head(on: b1, kit: .cosmos, size: 0.84, bud: 2.6...3.2, opening: 3.3...3.98, tilt: 0.15)
        let b2 = b.stem(lengths: [0, 0, 0, 50, 84], lean: -0.55, curve: 0.32, w0: 3, w1: 2.3, f: 1.9, n: 5, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 120)
        b.head(on: b2, kit: .cosmos, size: 0.72, bud: 2.8...3.4, opening: 3.45...4.0, tilt: -0.2)
        b.sprouts(on: s0, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 0.95, size: b.size(part, length: len), on: on, z: z,
                   curl: 0.25, f: 3.2)
        }
        lf(s0, "coL1", 26, -1, 52, 1.05...2.0, z: -1)
        lf(s0, "coL2", 44, 1, 54, 1.2...2.1, z: -1)
        lf(s0, "coL1", 70, -1, 50, 1.6...2.5)
        lf(s0, "coL2", 100, 1, 46, 1.9...2.8)
        lf(s0, "coL3", 136, -1, 36, 2.3...3.1)
        lf(s0, "coL3", 166, 1, 30, 2.6...3.3)
        lf(b1, "coL3", 40, 1, 30, 2.8...3.4)
        lf(b1, "coL3", 78, -1, 24, 3.0...3.6)
        lf(b2, "coL3", 30, -1, 26, 3.0...3.6)
        return b
    }
}
