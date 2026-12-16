import Foundation

extension HeadKit {
    static let mum = HeadKit(
        count: 22, petals: ["muP1", "muP2", "muP3", "muP2", "muP1"], petalWidth: 0.17, centre: "muDisc", centreRadius: 0.52,
        sepals: ["sepalB", "sepalA"], sepalAngles: [-1.05, -0.5, 0, 0.5, 1.05], lift: 0.3, r0: 0.22, petalLength: 0.86,
        radius: 42, mass: 1.1
    )
}

extension PlantRecipe {
    static func chrysanthemum(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 184, start: .plug, sprout: .none, habit: .soft)
        let g = TubeColors(body: "#7a9a46", light: "#aac27a", shade: "#56762e")
        let s0 = b.stem(lengths: [0, 28, 76, 124, 152], lean: 0.02, curve: -0.06, w0: 6, w1: 4.2, f: 1.5, n: 6, kink: 0.07,
                        kb: 8e7, colors: g)
        b.head(on: s0, kit: .mum, size: 1.04, bud: 2.2...3.0, opening: 3.1...3.9, tilt: 0.1)
        let b1 = b.stem(lengths: [0, 0, 0, 54, 86], lean: -0.62, curve: 0.42, w0: 4.2, w1: 3.2, f: 1.9, n: 4, kb: 8e7,
                        colors: g, on: s0, at: 62)
        b.head(on: b1, kit: .mum, size: 0.84, bud: 2.6...3.2, opening: 3.35...4.0, tilt: -0.2)
        let b2 = b.stem(lengths: [0, 0, 0, 40, 66], lean: 0.64, curve: -0.44, w0: 4, w1: 3, f: 2, n: 4, kb: 8e7, colors: g,
                        on: s0, at: 86)
        b.head(on: b2, kit: .mum, size: 0.74, bud: 2.8...3.4, opening: 3.5...4.05, tilt: 0.2)
        let s1 = b.stem(lengths: [0, 0, 36, 84, 110], lean: 0.46, curve: 0.06, w0: 4.6, w1: 3.4, f: 1.8, dx: 6, n: 5,
                        kb: 8e7, colors: g)
        b.head(on: s1, kit: .mum, size: 0.8, bud: 2.9...3.5, opening: 3.6...4.2, tilt: 0.24)
        let b3 = b.stem(lengths: [0, 0, 0, 14, 26], lean: -0.6, curve: 0.2, w0: 2.8, w1: 2.3, f: 2.2, n: 3, kb: 8e7,
                        colors: g, on: s0, at: 114)
        b.leaf(on: b3, "muBud", at: .tip, side: -1, a0: -0.1, size: b.size("muBud", length: 24), on: 2.9...3.6, n: 2,
               curl: 0.03)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ length: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 1.0, size: b.size(part, length: length), on: on,
                   z: z, curl: 0.28, f: 3)
        }
        lf(s0, "muL1", 20, -1, 46, 0.5...1.4, z: -1)
        lf(s0, "muL2", 34, 1, 48, 0.6...1.5, z: -1)
        lf(s0, "muL1", 56, -1, 46, 1.4...2.3, z: -1)
        lf(s0, "muL2", 80, 1, 42, 1.8...2.7)
        lf(s0, "muL1", 104, -1, 36, 2.2...3.0)
        lf(s0, "muL3", 130, 1, 28, 2.6...3.3)
        lf(b1, "muL3", 30, -1, 30, 2.8...3.4)
        lf(b1, "muL3", 58, 1, 24, 3.0...3.6)
        lf(b2, "muL3", 26, 1, 28, 2.9...3.5)
        lf(s1, "muL1", 24, 1, 42, 1.7...2.6, z: -1)
        lf(s1, "muL2", 52, -1, 36, 2.2...3.0)
        lf(s1, "muL3", 80, 1, 28, 2.7...3.4)
        return b
    }
}
