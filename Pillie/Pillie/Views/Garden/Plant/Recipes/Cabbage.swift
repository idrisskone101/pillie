import Foundation

extension PlantRecipe {
    static func cabbage(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 193, start: .seeds, sprout: .round, habit: .tender)
        let cr = b.stem(lengths: [0, 18, 8, 8, 9], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.6, n: 3, kink: 0,
                        colors: TubeColors(body: "#c4dc98", light: "#e0eec0", shade: "#9aba68"))
        b.sprouts(on: cr, off: 1.3...1.9)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil,
                z: Double = -1, curl: Double = 0.28, n: Int = 3) {
            b.leaf(on: cr, part, at: .distance(4), side: a0 < 0 ? -1 : 1, a0: a0, size: b.size(part, length: len), on: on,
                   off: off, z: z, n: n, curl: curl, f: 4.4)
        }
        lf("cbYoung", -0.5, 28, 1.05...1.7, off: 2.2...2.8)
        lf("cbYoung", 0.5, 28, 1.1...1.8, off: 2.2...2.8)
        lf("cbL1", -1.12, 62, 2.5...3.4)
        lf("cbL2", 1.1, 62, 2.6...3.5)
        lf("cbL3", -0.82, 74, 1.6...2.6)
        lf("cbL1", 0.8, 76, 1.7...2.7)
        lf("cbL2", -0.5, 80, 1.9...2.9)
        lf("cbL3", 0.5, 78, 2.0...3.0)
        lf("cbL4", -0.2, 74, 2.2...3.1)
        lf("cbL4", 0.22, 72, 2.3...3.2)
        lf("cbHead2", 0, 40, 2.5...3.1, off: 3.25...3.6, z: 1, curl: 0, n: 2)
        lf("cbHead", 0, 62, 3.25...3.95, z: 1, curl: 0, n: 2)
        lf("cbL5", -1.0, 44, 3.0...3.7, z: 1)
        lf("cbL5", 1.0, 42, 3.1...3.8, z: 1)
        return b
    }
}
