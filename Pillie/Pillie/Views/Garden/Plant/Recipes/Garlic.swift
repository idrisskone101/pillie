import Foundation

extension PlantRecipe {
    static func garlic(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 130, start: .clove, sprout: .none, habit: .bulb)
        let g = TubeColors(body: "#86b05a", light: "#b6d08c", shade: "#5e883a")
        let cr = b.stem(lengths: [0, 8, 10, 10, 10], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.8, n: 3, kink: 0, colors: g)
        b.root = RigRoot(part: b.part("gaBulb"), length: 62, up: 34, on: 2.5...3.9)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, z: Double = -1, flops: Bool = true) {
            let side: Double = a0 < 0 ? -1 : 1
            b.leaf(on: cr, part, at: .distance(6), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: 4,
                   curl: 0.3, f: 3.4, flip: side * 0.9, flop: flops ? .init(over: 3.6...4.0, lean: 0.35, curl: 0.7) : nil)
        }
        lf("gaL5", 0.05, 70, 0.45...1.6, flops: false)
        lf("gaL1", -0.2, 128, 1.2...2.5)
        lf("gaL2", 0.32, 120, 1.4...2.7)
        lf("gaL4", 0.1, 134, 1.9...3.0, z: 1, flops: false)
        lf("gaL2", -0.46, 108, 2.1...3.1)
        lf("gaL3", 0.6, 90, 2.4...3.3)
        lf("gaL3", -0.7, 80, 2.7...3.5, z: 1)
        let sc = b.stem(lengths: [0, 0, 0, 84, 138], lean: -0.1, curve: 0.1, w0: 3, w1: 2.3, f: 1.8, n: 7, kink: 0.02, arch: 3.4,
                        lim: 1.2, kb: 3e8, colors: g)
        b.leaf(on: sc, "gaScape", at: .tip, side: 1, a0: 0, size: b.size("gaScape", length: 30), on: 2.6...3.4, n: 2, curl: 0,
               f: 4.5)
        return b
    }
}
