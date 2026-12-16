import Foundation

extension FruitKit {
    /// A flower that hangs like a fruit and opens as it "ripens".
    static let snowdrop = FruitKit(
        body: "snB1", cap: nil, isBall: false, w0: 1.6, w1: 1.3, a0: 1.25, a1: 0.55,
        unripe: UnripeColor(id: "sn", lo: .init(r: 150, g: 180, b: 110), hi: .init(r: 236, g: 240, b: 226), mid: nil)
    )
}

extension PlantRecipe {
    static func snowdrop(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 85, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#7fa650", light: "#afc983", shade: "#5c8236")
        @discardableResult
        func stalk(lean: Double, curve: Double, dx: Double = 0, _ h: Double, _ side: Double, _ body: String, _ late: Double,
                   _ length: Double) -> RigChain {
            let st = b.stem(lengths: late != 0 ? [0, 0, h * 0.3, h * 0.8, h] : [0, 8, h * 0.45, h * 0.85, h], lean: lean,
                            curve: curve, w0: 3.6, w1: 2.4, f: 1.6, dx: dx, n: 6, arch: side * 1.05, kb: 3.2e8, colors: g)
            b.fruit(on: st, kit: .snowdrop, body: body, at: h - 3, side: side, out: 9, length: length,
                    green: (2.4 + late)...(3.05 + late), ripe: (3.0 + late)...(3.6 + late))
            b.leaf(on: st, "snBract", at: .distance(h - 9), side: -side, a0: -side * 0.25, size: b.size("snBract", length: 13),
                   on: (2.3 + late)...(3.0 + late), n: 2, curl: 0.1)
            return st
        }
        let s0 = stalk(lean: -0.1, curve: 0.05, 118, 1, "snB1", 0, 31)
        stalk(lean: 0.16, curve: -0.05, dx: -3, 100, -1, "snB2", 0.12, 29)
        stalk(lean: -0.34, curve: 0.04, dx: 4, 86, 1, "snB3", 0.2, 25)
        stalk(lean: 0.42, curve: -0.04, dx: -5, 74, -1, "snB1", 0.28, 26)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = -1, n: Int = 4, curl: Double = 0.6) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: n,
                   curl: curl, f: 3.3, flip: side * 0.5)
        }
        lf("snL1", 3, -1, -0.4, 96, 1.1...2.5)
        lf("snL2", 4, 1, 0.46, 88, 1.25...2.6)
        lf("snL1", 3, 1, 0.14, 82, 1.6...2.8, z: 1, curl: 0.4)
        lf("snL3", 5, -1, -0.78, 64, 1.5...2.5, n: 3)
        lf("snL3", 5, 1, 0.82, 60, 1.7...2.7, n: 3)
        lf("snL2", 4, -1, -0.14, 76, 1.9...2.9, z: 1, curl: 0.4)
        return b
    }
}
