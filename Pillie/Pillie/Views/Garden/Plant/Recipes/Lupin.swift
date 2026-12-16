import Foundation

extension PlantRecipe {
    static func lupin(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 163, start: .pea, sprout: .oval, habit: .soft)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a")
        func pad(_ s: RigChain, _ d: Double, _ side: Double, _ a0: Double, _ length: Double, _ part: String, _ len: Double,
                 _ on: ClosedRange<Double>, _ z: Double = 1) {
            let r = b.rachis(on: s, at: .distance(d), side: side, a0: a0, length: length, on: on, z: z, w0: 2.2, w1: 1.6,
                             f: 2.8, colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.3, size: b.size(part, length: len),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.1, f: 3.4)
        }
        func spike(_ st: RigChain, _ h: Double, _ late: Double, _ n: Int, _ sz: Double) {
            for j in 0..<n {
                for side in [-1.0, 1.0] {
                    let oddPart = (j + (side > 0 ? 1 : 0)) % 2 == 1
                    let part = oddPart ? "luF1" : "luF2"
                    let d = h * (0.5 + 0.42 * Double(j) / Double(n)) + (side > 0 ? 4 : 0)
                    let t = late + 0.07 * Double(j)
                    b.leaf(on: st, "luBud", at: .distance(d), side: side, a0: side * (1.0 - 0.04 * Double(j)),
                           size: b.size("luBud", length: 13 * sz), on: (2.3 + t)...(2.9 + t), off: (3.0 + t)...(3.35 + t),
                           n: 2, curl: 0.05, f: 4.5)
                    b.leaf(on: st, part, at: .distance(d), side: side, a0: side * (1.25 - 0.05 * Double(j)),
                           size: b.size(part, length: (22 - 0.7 * Double(j)) * sz), on: (3.05 + t)...(3.6 + t), n: 2,
                           curl: 0.05, f: 4.5)
                }
            }
            for j in 0..<n {
                let side = j % 2 == 1 ? 1.0 : -1.0
                let on = (3.1 + late + 0.07 * Double(j))...(3.7 + late + 0.07 * Double(j))
                b.leaf(on: st, "luF3", at: .distance(h * (0.53 + 0.42 * Double(j) / Double(n))), side: side, a0: side * 0.3,
                       size: b.size("luF3", length: (20 - 0.7 * Double(j)) * sz), on: on, z: 1, n: 2, curl: 0.03, f: 4.5)
            }
            b.leaf(on: st, "luTip", at: .tip, side: 1, a0: 0, size: b.size("luTip", length: 30 * sz),
                   on: (2.2 + late)...(3.0 + late), n: 2, curl: 0, f: 4.5)
        }
        let h = 196.0
        let st = b.stem(lengths: [0, 14, 48, 150, h], lean: 0.03, curve: -0.05, w0: 6.2, w1: 3.6, f: 1.3, n: 7, kink: 0.04,
                        kb: 1e8, colors: g)
        spike(st, h, 0, 9, 1)
        let s1 = b.stem(lengths: [0, 0, 24, 104, 146], lean: -0.34, curve: 0.08, w0: 5, w1: 3.2, f: 1.5, dx: -5, n: 6,
                        kink: 0.04, kb: 1e8, colors: g)
        spike(s1, 146, 0.2, 7, 0.86)
        b.sprouts(on: st, off: 1.3...1.9)
        pad(st, 8, -1, -1.0, 34, "luL1", 50, 1.1...2.0, -1)
        pad(st, 14, 1, 1.0, 36, "luL1", 52, 1.2...2.1, -1)
        pad(st, 30, -1, -0.8, 32, "luL2", 44, 1.5...2.4, -1)
        pad(st, 46, 1, 0.8, 30, "luL1", 46, 1.8...2.7)
        pad(st, 62, -1, -0.75, 26, "luL2", 40, 2.1...3.0)
        pad(st, 78, 1, 0.7, 22, "luL2", 34, 2.4...3.2)
        pad(st, 90, -1, -0.6, 16, "luL3", 26, 2.6...3.3)
        pad(s1, 16, -1, -1.1, 30, "luL1", 44, 1.8...2.7, -1)
        pad(s1, 36, 1, 0.7, 24, "luL2", 36, 2.3...3.1)
        pad(s1, 56, -1, -0.8, 20, "luL3", 26, 2.7...3.4)
        return b
    }
}
