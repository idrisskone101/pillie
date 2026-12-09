import Foundation

extension PlantRecipe {
    static func dill(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 148, start: .seeds, sprout: .grass, habit: .soft)
        let g = TubeColors(body: "#8fb552", light: "#bfd68a", shade: "#688a38")
        func head(_ st: RigChain, _ late: Double, _ sz: Double) {
            b.leaf(on: st, "diF3", at: .tip, side: 1, a0: 0, size: b.size("diF3", length: 17 * sz),
                   on: (2.3 + late)...(2.9 + late), off: (3.0 + late)...(3.35 + late), n: 2, curl: 0, f: 4.5)
            for (index, a) in [-1.05, -0.7, -0.35, 0, 0.35, 0.7, 1.05].enumerated() {
                let k = Double(index), odd = index % 2 == 1, up: Double = a < 0 ? 1 : -1, part = odd ? "diF2" : "diF1"
                let length = 21 / pow(cos(a), 0.75) * sz, t = late + 0.025 * k
                let r = b.rachis(on: st, at: .tip, side: a != 0 ? up : 1, a0: a, length: length, on: (3.0 + t)...(3.6 + t),
                                 z: odd ? -1 : 1, w0: 1.9, w1: 1.4, f: 4.4, colors: g)
                b.leaf(on: r, part, at: .tip, side: a < 0 ? -1 : 1, a0: -a * 0.45, size: b.size(part, length: (odd ? 16 : 18) * sz),
                       on: (3.1 + t)...(3.8 + t), z: odd ? -1 : 1, n: 2, curl: 0, f: 5)
            }
        }
        let s0 = b.stem(lengths: [0, 22, 84, 150, 186], lean: 0.03, curve: -0.07, w0: 5.6, w1: 3.2, f: 1.5, n: 7, kink: 0.08,
                        kb: 1.3e8, colors: g)
        head(s0, 0, 1.12)
        let b1 = b.stem(lengths: [0, 0, 0, 62, 96], lean: 0.52, curve: -0.32, w0: 3.6, w1: 2.6, f: 1.8, n: 5, kink: 0.08,
                        kb: 1.3e8, colors: g, on: s0, at: 92)
        head(b1, 0.06, 0.86)
        let b2 = b.stem(lengths: [0, 0, 0, 40, 68], lean: -0.58, curve: 0.34, w0: 3.3, w1: 2.5, f: 1.9, n: 5, kink: 0.08,
                        kb: 1.3e8, colors: g, on: s0, at: 120)
        head(b2, 0.12, 0.76)
        b.sprouts(on: s0, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 0.78, size: b.size(part, length: len), on: on, z: z,
                   n: 3, curl: 0.2, f: 3)
        }
        lf(s0, "diFr2", 16, -1, 84, 1.05...2.0, z: -1)
        lf(s0, "diFr1", 26, 1, 88, 1.15...2.1, z: -1)
        lf(s0, "diFr3", 46, -1, 82, 1.5...2.4)
        lf(s0, "diFr1", 66, 1, 76, 1.8...2.7, z: -1)
        lf(s0, "diFr3", 88, -1, 68, 2.1...2.9)
        lf(s0, "diFr4", 110, 1, 58, 2.3...3.1)
        lf(s0, "diFr4", 134, -1, 48, 2.5...3.2)
        lf(s0, "diFr5", 156, 1, 36, 2.7...3.3)
        lf(b1, "diFr5", 34, 1, 40, 2.8...3.4)
        lf(b1, "diFr5", 66, -1, 30, 3.0...3.6)
        lf(b2, "diFr5", 28, -1, 34, 3.0...3.6)
        return b
    }
}
