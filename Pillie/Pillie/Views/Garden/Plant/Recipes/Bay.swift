import Foundation

extension FruitKit {
    static let bay = FruitKit(
        body: "byBerry", cap: nil, isBall: false, w0: 1.3, w1: 1.1, a0: 1.1, a1: 0.6,
        unripe: UnripeColor(id: "by", lo: .init(r: 110, g: 160, b: 70), hi: .init(r: 210, g: 230, b: 170), mid: nil)
    )
}

extension PlantRecipe {
    static func bay(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 220, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#9a8458", light: "#c4b086", shade: "#6c5a38")
        let partNames = ["byL1", "byL2", "byL3"]
        func stage(_ lengths: [Double], _ lean: Double, _ curve: Double, _ h: Double, _ leafCount: Int, _ late: Double,
                   early: Bool = false, w0: Double = 5, w1: Double = 2.8, jointN: Int = 6,
                   on parent: RigChain? = nil, at: Double = 0) -> RigChain {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: w0, w1: w1, f: 1.6, n: jointN, kink: 0.08,
                            kb: 2.6e8, colors: g, on: parent, at: at)
            for j in 0..<leafCount {
                let jd = Double(j), side = j % 2 == 1 ? 1.0 : -1.0, part = partNames[j % 3]
                let on = early && j < 3 ? (0.4 + 0.2 * jd)...(1.3 + 0.2 * jd)
                                        : (1.05 + late + 0.18 * jd)...(1.9 + late + 0.18 * jd)
                b.leaf(on: st, part, at: .distance(h * (0.16 + 0.78 * jd / Double(leafCount))), side: side,
                       a0: side * (0.8 - 0.02 * jd), size: b.size(part, length: 40 - 10 * jd / Double(leafCount)),
                       on: on, z: j % 2 == 1 ? -1 : 1, n: 2, curl: 0.16, f: 3.6)
            }
            b.leaf(on: st, "byTip", at: .tip, side: 1, a0: 0.05, size: b.size("byTip", length: 28),
                   on: ((early ? 0.4 : 1.3) + late)...((early ? 1.2 : 2.2) + late), n: 2, curl: 0.08)
            return st
        }
        let s0 = stage([0, 34, 96, 146, 178], 0.02, 0.03, 178, 11, 0, early: true)
        let b1 = stage([0, 0, 20, 58, 84], 0.62, -0.34, 84, 6, 0.8, w0: 3.4, w1: 2.3, jointN: 4, on: s0, at: 70)
        let b2 = stage([0, 0, 12, 50, 76], -0.64, 0.36, 76, 6, 1.0, w0: 3.2, w1: 2.2, jointN: 4, on: s0, at: 92)
        _ = stage([0, 0, 0, 36, 58], 0.56, -0.3, 58, 5, 1.4, w0: 2.8, w1: 2, jointN: 4, on: s0, at: 120)
        _ = stage([0, 0, 0, 28, 48], -0.58, 0.3, 48, 4, 1.6, w0: 2.6, w1: 2, jointN: 4, on: s0, at: 136)
        func leaf4(_ st: RigChain, _ d: Double, _ side: Double, _ on: ClosedRange<Double>) {
            b.leaf(on: st, "byL4", at: .distance(d), side: side, a0: side * 0.9, size: b.size("byL4", length: 24),
                   on: on, n: 2, curl: 0.16, f: 3.6)
        }
        leaf4(s0, 160, 1, 2.7...3.4)
        leaf4(s0, 170, -1, 2.9...3.6)
        leaf4(b1, 78, 1, 3.0...3.6)
        leaf4(b2, 70, -1, 3.1...3.7)
        func fl(_ st: RigChain, _ d: Double, _ side: Double, _ late: Double) {
            b.leaf(on: st, "byBud", at: .distance(d), side: side, a0: side * 1.2, size: b.size("byBud", length: 16),
                   on: (2.5 + late)...(3.0 + late), off: (3.1 + late)...(3.4 + late), n: 2, curl: 0.1)
            b.leaf(on: st, "byFlower", at: .distance(d), side: side, a0: side * 1.25,
                   size: b.size("byFlower", length: 20), on: (3.1 + late)...(3.5 + late),
                   off: (3.75 + late)...(4.1 + late), n: 2, curl: 0.1)
        }
        fl(s0, 150, 1, 0)
        fl(b1, 60, 1, 0.1)
        fl(b2, 54, -1, 0.16)
        fl(s0, 112, -1, 0.2)
        func fr(_ st: RigChain, _ d: Double, _ side: Double, _ out: Double, _ len: Double, _ late: Double) {
            b.fruit(on: st, kit: .bay, at: d, side: side, out: out, length: len, green: (3.2 + late)...(3.7 + late),
                    ripe: (3.6 + late)...(3.98 + late))
        }
        fr(s0, 148, 1, 8, 13, 0)
        fr(s0, 110, -1, 8, 13, 0.06)
        fr(b1, 58, 1, 8, 12, 0.04)
        fr(b2, 52, -1, 8, 12, 0.08)
        return b
    }
}
