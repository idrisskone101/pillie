import Foundation

extension PlantRecipe {
    static func chamomile(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 217, start: .seeds, sprout: .tiny, habit: .soft)
        let g = TubeColors(body: "#8fb552", light: "#bfd68a", shade: "#688a38")
        func fl(_ st: RigChain, _ late: Double, _ sz: Double, sideView: Bool = false) {
            b.leaf(on: st, "kmBud", at: .tip, side: 1, a0: 0, size: b.size("kmBud", length: 14 * sz),
                   on: (2.2 + late)...(2.8 + late), off: (2.9 + late)...(3.2 + late), n: 2, curl: 0, f: 4.5)
            b.leaf(on: st, "kmF3", at: .tip, side: 1, a0: 0, size: b.size("kmF3", length: 21 * sz),
                   on: (2.9 + late)...(3.25 + late), off: (3.3 + late)...(3.6 + late), n: 2, curl: 0, f: 4.5)
            let part = sideView ? "kmF1" : "kmF2"
            b.leaf(on: st, part, at: .tip, side: 1, a0: 0, size: b.size(part, length: 27 * sz),
                   on: (3.3 + late)...(3.85 + late), n: 2, curl: 0, f: 4.2)
        }
        let s0 = b.stem(lengths: [0, 18, 66, 122, 152], lean: 0.03, curve: -0.06, w0: 3.8, w1: 2.4, f: 1.5, n: 7,
                        kink: 0.1, kb: 1.5e8, colors: g)
        fl(s0, 0, 1.1, sideView: true)
        let b1 = b.stem(lengths: [0, 0, 0, 60, 92], lean: -0.55, curve: 0.34, w0: 2.8, w1: 2, f: 1.8, n: 5, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 58)
        fl(b1, 0.1, 1)
        let b2 = b.stem(lengths: [0, 0, 0, 46, 74], lean: 0.58, curve: -0.36, w0: 2.7, w1: 2, f: 1.9, n: 5, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 80)
        fl(b2, 0.16, 0.95)
        let b3 = b.stem(lengths: [0, 0, 0, 26, 46], lean: -0.5, curve: 0.3, w0: 2.4, w1: 1.9, f: 2, n: 4, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 108)
        fl(b3, 0.28, 0.86)
        let s1 = b.stem(lengths: [0, 0, 34, 88, 118], lean: -0.4, curve: -0.05, w0: 3.2, w1: 2.2, f: 1.7, dx: -5, n: 6,
                        kink: 0.1, kb: 1.5e8, colors: g)
        fl(s1, 0.2, 1, sideView: true)
        let s2 = b.stem(lengths: [0, 0, 28, 80, 106], lean: 0.44, curve: 0.05, w0: 3.2, w1: 2.2, f: 1.7, dx: 5, n: 6,
                        kink: 0.1, kb: 1.5e8, colors: g)
        fl(s2, 0.26, 0.95)
        let b4 = b.stem(lengths: [0, 0, 0, 24, 42], lean: 0.5, curve: -0.3, w0: 2.3, w1: 1.8, f: 2, n: 4, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s1, at: 66)
        fl(b4, 0.36, 0.84)
        b.sprouts(on: s0, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 0.85, size: b.size(part, length: len), on: on,
                   z: z, n: 3, curl: 0.2, f: 3.2)
        }
        lf(s0, "kmL1", 12, -1, 46, 1.05...2.0, z: -1)
        lf(s0, "kmL2", 22, 1, 46, 1.15...2.1, z: -1)
        lf(s0, "kmL1", 40, -1, 42, 1.5...2.4)
        lf(s0, "kmL2", 62, 1, 38, 1.8...2.7)
        lf(s0, "kmL3", 92, -1, 30, 2.2...3.0)
        lf(s0, "kmL3", 120, 1, 24, 2.5...3.2)
        lf(s0, "kmL4", 138, -1, 16, 2.8...3.4)
        lf(s1, "kmL1", 16, -1, 40, 1.6...2.5, z: -1)
        lf(s1, "kmL2", 40, 1, 34, 2.0...2.9)
        lf(s1, "kmL3", 84, -1, 24, 2.6...3.3)
        lf(s2, "kmL2", 14, 1, 40, 1.7...2.6, z: -1)
        lf(s2, "kmL1", 38, -1, 34, 2.1...3.0)
        lf(s2, "kmL3", 70, 1, 24, 2.6...3.3)
        lf(b1, "kmL3", 30, -1, 24, 2.8...3.4)
        lf(b2, "kmL3", 26, 1, 22, 2.9...3.5)
        lf(b1, "kmL4", 58, 1, 16, 3.0...3.6)
        return b
    }
}
