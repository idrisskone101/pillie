import Foundation

extension PlantRecipe {
    static func allium(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 160, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#86ac54", light: "#b6d088", shade: "#5e8636")
        func ball(_ st: RigChain, _ late: Double, _ sz: Double) {
            b.leaf(on: st, "alBud", at: .tip, side: 1, a0: 0, size: b.size("alBud", length: 30 * sz),
                   on: (2.3 + late)...(3.0 + late), off: (3.05 + late)...(3.4 + late), n: 2, curl: 0, f: 4.5)
            b.leaf(on: st, "alGlobe2", at: .tip, side: 1, a0: 0, size: b.size("alGlobe2", length: 42 * sz),
                   on: (3.05 + late)...(3.45 + late), off: (3.5 + late)...(3.85 + late), n: 2, curl: 0, f: 4.2)
            b.leaf(on: st, "alGlobe", at: .tip, side: 1, a0: 0, size: b.size("alGlobe", length: 60 * sz),
                   on: (3.5 + late)...(3.98 + late), n: 2, curl: 0, f: 4)
        }
        let s0 = b.stem(lengths: [0, 8, 30, 150, 194], lean: 0.02, curve: -0.04, w0: 5.4, w1: 3.8, f: 1.3, n: 7, kink: 0.03,
                        kb: 2e8, colors: g)
        ball(s0, 0, 1)
        let s1 = b.stem(lengths: [0, 0, 16, 112, 150], lean: -0.24, curve: 0.05, w0: 4.6, w1: 3.2, f: 1.5, dx: -4, n: 6,
                        kink: 0.03, kb: 2e8, colors: g)
        ball(s1, 0.1, 0.8)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ length: Double, _ on: ClosedRange<Double>,
                z: Double = -1) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: length), on: on, z: z,
                   n: 4, curl: 0.45, f: 3.4, flip: side * 0.55)
        }
        lf("alL1", 3, -1, -0.42, 104, 1.2...2.6)
        lf("alL2", 4, 1, 0.46, 98, 1.3...2.7)
        lf("alL3", 5, -1, -0.82, 70, 1.5...2.5)
        lf("alL3", 5, 1, 0.86, 66, 1.7...2.7)
        lf("alL1", 3, 1, 0.16, 90, 1.9...2.9, z: 1)
        lf("alL4", 4, -1, -0.1, 40, 2.2...3.0, z: 1)
        return b
    }
}
