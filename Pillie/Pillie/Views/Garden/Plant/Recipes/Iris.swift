import Foundation

extension PlantRecipe {
    static func iris(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 151, start: .rhizome, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a")
        func flower(_ st: RigChain, _ late: Double, _ sz: Double) {
            func p(_ part: String, _ a0: Double, _ len: Double, _ z: Double, _ side: Double? = nil) {
                b.leaf(on: st, part, at: .tip, side: side ?? (a0 < 0 ? -1 : 1), a0: a0, size: b.size(part, length: len * sz),
                       on: (3.05 + late)...(3.75 + late), z: z, n: 2, curl: 0.04, f: 4.5)
            }
            b.leaf(on: st, "irBud", at: .tip, side: 1, a0: 0, size: b.size("irBud", length: 36 * sz),
                   on: (2.2 + late)...(2.9 + late), off: (3.0 + late)...(3.35 + late), n: 2, curl: 0, f: 4.5)
            p("irStd1", -0.44, 34, -1)
            p("irStd2", 0.44, 34, -1)
            p("irStd1", 0, 38, -1, 1)
            p("irFall1", -1.9, 34, 1)
            p("irFall2", 1.9, 34, 1)
            p("irFall1", 3.05, 23, 1, 1)
        }
        let s0 = b.stem(lengths: [0, 8, 40, 128, 160], lean: 0.02, curve: 0.04, w0: 5.6, w1: 4.2, f: 1.5, n: 6, kink: 0.03,
                        kb: 1e8, colors: g)
        flower(s0, 0, 1.12)
        let s1 = b.stem(lengths: [0, 0, 20, 92, 124], lean: -0.3, curve: 0.07, w0: 4.8, w1: 3.6, f: 1.7, dx: -4, n: 5,
                        kink: 0.03, kb: 1e8, colors: g)
        flower(s1, 0.2, 0.9)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ length: Double, _ on: ClosedRange<Double>,
                z: Double = -1) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: length), on: on, z: z,
                   n: 4, curl: 0.22, f: 3.6, flip: side * 0.6)
        }
        lf("irL1", 3, -1, -0.3, 130, 1.2...2.6)
        lf("irL2", 4, 1, 0.34, 122, 1.3...2.7)
        lf("irL1", 3, 1, 0.1, 114, 1.6...2.8, z: 1)
        lf("irL3", 4, -1, -0.64, 84, 1.5...2.5)
        lf("irL3", 4, 1, 0.68, 80, 1.7...2.7)
        lf("irL2", 3, -1, -0.12, 104, 1.9...2.9, z: 1)
        return b
    }
}
