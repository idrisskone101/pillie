import Foundation

extension HeadKit {
    static let coneflower = HeadKit(
        count: 13, petals: ["ecP1", "ecP2", "ecP3", "ecP2"], petalWidth: 0.2, centre: "ecCone", centreRadius: 0.5,
        sepals: ["sepalB", "sepalA"], sepalAngles: [-1.05, -0.5, 0, 0.5, 1.05], lift: 0.3, r0: 0.3, petalLength: 0.9,
        radius: 42, mass: 0.9
    )
}

extension PlantRecipe {
    static func coneflower(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 175, start: .needle, sprout: .narrow, habit: .soft)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a")
        let s0 = b.stem(lengths: [0, 22, 80, 150, 190], lean: -0.03, curve: 0.08, w0: 4.8, w1: 3.2, f: 1.4, n: 7,
                        kink: 0.08, kb: 1.3e8, colors: g)
        b.head(on: s0, kit: .coneflower, size: 1.1, bud: 2.3...3.0, opening: 3.12...3.95, tilt: 0.1)
        let b1 = b.stem(lengths: [0, 0, 0, 66, 104], lean: -0.5, curve: 0.32, w0: 3.6, w1: 2.6, f: 1.8, n: 5, kink: 0.08,
                        kb: 1.3e8, colors: g, on: s0, at: 74)
        b.head(on: b1, kit: .coneflower, size: 0.88, bud: 2.6...3.2, opening: 3.3...3.98, tilt: -0.15)
        let b2 = b.stem(lengths: [0, 0, 0, 46, 78], lean: 0.55, curve: -0.34, w0: 3.4, w1: 2.5, f: 1.9, n: 5, kink: 0.08,
                        kb: 1.3e8, colors: g, on: s0, at: 104)
        b.head(on: b2, kit: .coneflower, size: 0.76, bud: 2.8...3.4, opening: 3.45...4.0, tilt: 0.2)
        let b3 = b.stem(lengths: [0, 0, 0, 16, 32], lean: -0.6, curve: 0.2, w0: 2.6, w1: 2.2, f: 2.2, n: 3, kink: 0.08,
                        kb: 1.3e8, colors: g, on: s0, at: 138)
        b.leaf(on: b3, "ecBud", at: .tip, side: -1, a0: -0.1, size: b.size("ecBud", length: 26), on: 2.9...3.6, n: 2,
               curl: 0.03)
        b.sprouts(on: s0, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ length: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 0.85, size: b.size(part, length: length), on: on,
                   z: z, n: 3, curl: 0.3, f: 3.2)
        }
        lf(s0, "ecL1", 16, -1, 62, 1.05...2.0, z: -1)
        lf(s0, "ecL2", 28, 1, 60, 1.2...2.1, z: -1)
        lf(s0, "ecL1", 52, -1, 56, 1.6...2.5)
        lf(s0, "ecL2", 84, 1, 50, 1.9...2.8)
        lf(s0, "ecL3", 122, -1, 36, 2.3...3.1)
        lf(s0, "ecL3", 156, 1, 28, 2.6...3.3)
        lf(b1, "ecL3", 34, -1, 32, 2.8...3.4)
        lf(b1, "ecL3", 68, 1, 24, 3.0...3.6)
        lf(b2, "ecL3", 28, 1, 28, 3.0...3.6)
        return b
    }
}
