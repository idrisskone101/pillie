import Foundation

extension PlantRecipe {
    static func broccoli(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 190, start: .seeds, sprout: .round, habit: .soft)
        let g = TubeColors(body: "#b4d088", light: "#d8e8b4", shade: "#8aac5c")
        let st = b.stem(lengths: [0, 18, 46, 78, 98], lean: 0.02, curve: -0.03, w0: 9.5, w1: 7.5, f: 1.6, n: 5, kink: 0.03,
                        kb: 6e7, colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, z: Double = -1) {
            b.leaf(on: st, part, at: .distance(d), side: a0 < 0 ? -1 : 1, a0: a0, size: b.size(part, length: len), on: on,
                   z: z, n: 3, curl: 0.3, f: 2.8)
        }
        lf("brL1", 6, -0.9, 74, 1.1...2.1)
        lf("brL2", 8, 0.95, 76, 1.2...2.2)
        lf("brL3", 14, -0.45, 80, 1.5...2.5)
        lf("brL1", 20, 0.5, 82, 1.6...2.6)
        lf("brL2", 30, -1.22, 72, 1.9...2.8)
        lf("brL3", 40, 1.2, 72, 2.0...2.9)
        lf("brL4", 56, -0.82, 58, 2.3...3.1, z: 1)
        lf("brL4", 70, 0.84, 54, 2.5...3.2, z: 1)
        lf("brL5", 84, -0.6, 36, 2.7...3.4, z: 1)
        lf("brL5", 90, 0.62, 34, 2.8...3.5, z: 1)
        b.leaf(on: st, "brHead2", at: .tip, side: 1, a0: 0, size: b.size("brHead2", length: 34), on: 2.5...3.1,
               off: 3.3...3.7, z: 1, n: 2, curl: 0, f: 4.5)
        b.leaf(on: st, "brHead", at: .tip, side: 1, a0: 0, size: b.size("brHead", length: 66), on: 3.3...3.95, z: 1,
               n: 2, curl: 0, f: 4)
        b.leaf(on: st, "brSide", at: .distance(62), side: -1, a0: -0.7, size: b.size("brSide", length: 24), on: 3.5...4.0,
               z: 1, n: 2, curl: 0.03)
        b.leaf(on: st, "brSide", at: .distance(74), side: 1, a0: 0.7, size: b.size("brSide", length: 22), on: 3.6...4.1,
               z: 1, n: 2, curl: 0.03)
        return b
    }
}
