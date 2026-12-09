import Foundation

extension PlantRecipe {
    static func hyacinth(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 82, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#8fb04c", light: "#bdd184", shade: "#6a8a32"), h = 112.0
        let st = b.stem(lengths: [0, 8, 34, 96, h], lean: 0.02, curve: 0.03, w0: 8, w1: 6.2, f: 1.5, n: 5, kb: 8e7, colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>) {
            b.leaf(on: st, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: -1, n: 4,
                   curl: 0.4, f: 3.4, flip: side * 0.55)
        }
        lf("hyL1", 3, -1, -0.34, 112, 1.2...2.6)
        lf("hyL2", 4, 1, 0.38, 104, 1.3...2.7)
        lf("hyL3", 5, -1, -0.72, 78, 1.5...2.5)
        lf("hyL3", 5, 1, 0.76, 74, 1.7...2.7)
        lf("hyL1", 3, 1, 0.12, 92, 1.9...2.9)
        lf("hyL2", 4, -1, -0.14, 86, 2.0...3.0)
        for index in 0..<8 {
            for side in [-1.0, 1.0] {
                let j = Double(index), part = (index + (side > 0 ? 1 : 0)) % 2 == 1 ? "hyF1" : "hyF2"
                let d = h * (0.36 + 0.078 * j) + (side > 0 ? 4 : 0)
                b.leaf(on: st, "hyF3", at: .distance(d), side: side, a0: side * (1.0 - 0.06 * j),
                       size: b.size("hyF3", length: 11), on: (2.2 + 0.07 * j)...(2.8 + 0.07 * j),
                       off: (3.0 + 0.09 * j)...(3.4 + 0.09 * j), n: 2, curl: 0.05, f: 4.5)
                b.leaf(on: st, part, at: .distance(d), side: side, a0: side * (1.3 - 0.07 * j),
                       size: b.size(part, length: 25 - 0.8 * j), on: (3.05 + 0.09 * j)...(3.6 + 0.09 * j), n: 2, curl: 0.05,
                       f: 4.5)
            }
        }
        for index in 0..<8 {
            let j = Double(index), side: Double = index % 2 == 1 ? 1 : -1
            b.leaf(on: st, "hyF2", at: .distance(h * (0.4 + 0.075 * j)), side: side, a0: side * 0.35,
                   size: b.size("hyF2", length: 23 - 0.7 * j), on: (3.1 + 0.09 * j)...(3.7 + 0.09 * j), z: 1, n: 2, curl: 0.03,
                   f: 4.5)
        }
        b.leaf(on: st, "hyTip", at: .tip, side: 1, a0: 0, size: b.size("hyTip", length: 24), on: 2.1...2.9, off: 3.5...3.95,
               n: 2, curl: 0, f: 4.5)
        b.leaf(on: st, "hyF1", at: .tip, side: 1, a0: 0.12, size: b.size("hyF1", length: 18), on: 3.55...4.0, n: 2, curl: 0,
               f: 4.5)
        return b
    }
}
