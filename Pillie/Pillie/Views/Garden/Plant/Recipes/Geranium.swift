import Foundation

extension PlantRecipe {
    static func geranium(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 100, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#88a84c", light: "#b8cd82", shade: "#648436")
        func pad(_ s: RigChain, _ at: RigChain.Anchor, _ side: Double, _ a0: Double, _ length: Double, _ part: String,
                 _ len: Double, _ on: ClosedRange<Double>, z: Double = 1) {
            let r = b.rachis(on: s, at: at, side: side, a0: a0, length: length, on: on, z: z, w0: 2.2, w1: 1.7, f: 2.8,
                             colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.3, size: b.size(part, length: len),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.12, f: 3.4)
        }
        let st = b.stem(lengths: [0, 26, 54, 74, 88], lean: 0.03, curve: -0.05, w0: 7, w1: 5.4, f: 1.7, n: 5, kink: 0.1, kb: 8e7,
                        colors: g)
        let b1 = b.stem(lengths: [0, 0, 16, 44, 60], lean: 0.8, curve: -0.5, w0: 5, w1: 4, f: 1.9, n: 4, kb: 8e7, colors: g,
                        on: st, at: 30)
        let b2 = b.stem(lengths: [0, 0, 10, 38, 52], lean: -0.85, curve: 0.5, w0: 4.8, w1: 3.8, f: 2, n: 4, kb: 8e7, colors: g,
                        on: st, at: 44)
        pad(st, .distance(14), -1, -1.0, 26, "gnL1", 40, 0.4...1.3, z: -1)
        pad(st, .distance(22), 1, 1.0, 28, "gnL2", 40, 0.5...1.4, z: -1)
        pad(st, .distance(40), -1, -0.8, 26, "gnL3", 36, 1.3...2.2, z: -1)
        pad(st, .distance(58), 1, 0.8, 24, "gnL1", 38, 1.7...2.6)
        pad(st, .distance(74), -1, -0.7, 22, "gnL2", 34, 2.1...3.0)
        pad(st, .tip, 1, 0.3, 16, "gnL4", 24, 1.2...2.1)
        pad(b1, .distance(18), 1, 0.9, 24, "gnL2", 36, 2.0...2.9)
        pad(b1, .distance(38), -1, -0.7, 20, "gnL3", 34, 2.4...3.2)
        pad(b1, .tip, 1, 0.4, 14, "gnL4", 24, 2.6...3.3)
        pad(b2, .distance(16), -1, -0.9, 24, "gnL1", 36, 2.1...3.0)
        pad(b2, .distance(34), 1, 0.7, 20, "gnL3", 32, 2.5...3.3)
        pad(b2, .tip, -1, -0.4, 14, "gnL4", 22, 2.7...3.4)
        func umbel(_ s: RigChain, _ at: Double, _ lean: Double, _ h: Double, _ late: Double) {
            let fs = b.stem(lengths: [0, 0, 0, h * 0.6, h], lean: lean, curve: -lean * 0.5, w0: 2.8, w1: 2.3, f: 1.8, n: 5,
                            kink: 0.05, kb: 2.4e8, colors: g, on: s, at: at)
            b.leaf(on: fs, "gnBuds", at: .tip, side: 1, a0: 0, size: b.size("gnBuds", length: 24),
                   on: (2.3 + late)...(2.9 + late), off: (3.2 + late)...(3.6 + late), n: 2, curl: 0, f: 4.5)
            for (index, a) in [-1.35, -0.9, -0.45, 0, 0.45, 0.9, 1.35].enumerated() {
                let k = Double(index), odd = index % 2 == 1, part = odd ? "gnF2" : "gnF1"
                b.leaf(on: fs, part, at: .tip, side: a < 0 ? -1 : 1, a0: a, size: b.size(part, length: odd ? 23 : 25),
                       on: (3.15 + late + 0.05 * k)...(3.7 + late + 0.05 * k), z: odd ? -1 : 1, n: 2, curl: 0.04, f: 4.5)
            }
            for a in [-0.65, 0.7] {
                b.leaf(on: fs, "gnBud", at: .tip, side: a < 0 ? -1 : 1, a0: a, size: b.size("gnBud", length: 18),
                       on: (3.0 + late)...(3.5 + late), z: -1, n: 2, curl: 0.04, f: 4.5)
            }
        }
        umbel(st, 80, 0.12, 84, 0)
        umbel(b1, 52, 0.34, 70, 0.12)
        umbel(b2, 46, -0.36, 64, 0.2)
        return b
    }
}
