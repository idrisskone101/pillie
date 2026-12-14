import Foundation

extension FruitKit {
    static let blueberry = FruitKit(
        body: "blBody", cap: nil, isBall: true, w0: 1.4, w1: 1.1, a0: 1.1, a1: 0.6,
        unripe: UnripeColor(id: "bl", lo: .init(r: 120, g: 170, b: 90), hi: .init(r: 224, g: 236, b: 190), mid: .init(r: 214, g: 130, b: 170))
    )
}

extension PlantRecipe {
    static func blueberry(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 136, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#a07e54", light: "#c8aa80", shade: "#725636")
        let leaves = ["blL1", "blL2", "blL3"]
        func stalk(_ lengths: [Double], lean: Double, curve: Double, dx: Double = 0, on parent: RigChain? = nil,
                   at: Double = 0, w0: Double = 4.4, w1: Double = 2.6, n: Int = 6, _ h: Double, _ count: Int, _ late: Double,
                   early: Bool = false) -> RigChain {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: w0, w1: w1, f: 1.7, dx: dx, n: n, kink: 0.12,
                            kb: 2.4e8, colors: g, on: parent, at: at)
            let total = Double(count)
            for index in 0..<count {
                let j = Double(index), side: Double = index % 2 == 1 ? 1 : -1, part = leaves[index % 3]
                b.leaf(on: st, part, at: .distance(h * (0.14 + 0.8 * j / total)), side: side, a0: side * (0.95 - 0.03 * j),
                       size: b.size(part, length: 28 - 8 * j / total),
                       on: early && index < 3 ? (0.4 + 0.2 * j)...(1.3 + 0.2 * j) : (1.05 + late + 0.2 * j)...(1.9 + late + 0.2 * j),
                       z: index % 2 == 1 ? -1 : 1, n: 2, curl: 0.25, f: 3.6)
            }
            b.leaf(on: st, "blL4", at: .tip, side: 1, a0: 0.1, size: b.size("blL4", length: 18),
                   on: ((early ? 0.4 : 1.3) + late)...((early ? 1.2 : 2.2) + late), n: 2, curl: 0.1)
            return st
        }
        let s0 = stalk([0, 30, 84, 130, 160], lean: 0.03, curve: 0.05, 160, 9, 0, early: true)
        let s1 = stalk([0, 0, 44, 100, 128], lean: -0.36, curve: -0.08, dx: -4, 128, 8, 0.7)
        let s2 = stalk([0, 0, 38, 92, 120], lean: 0.4, curve: 0.1, dx: 4, 120, 8, 0.8)
        let b1 = stalk([0, 0, 0, 46, 74], lean: 0.6, curve: -0.3, on: s0, at: 62, w0: 3, w1: 2.1, n: 4, 74, 5, 1.5)
        let b2 = stalk([0, 0, 0, 34, 56], lean: -0.6, curve: 0.3, on: s0, at: 94, w0: 2.8, w1: 2, n: 4, 56, 4, 1.7)
        func fl(_ st: RigChain, _ d: Double, _ side: Double, _ late: Double) {
            b.leaf(on: st, "blBud", at: .distance(d), side: side, a0: side * 1.3, size: b.size("blBud", length: 15),
                   on: (2.3 + late)...(2.8 + late), off: (2.9 + late)...(3.2 + late), n: 2, curl: 0.1)
            b.leaf(on: st, "blFlower", at: .distance(d), side: side, a0: side * 1.5, size: b.size("blFlower", length: 21),
                   on: (2.9 + late)...(3.3 + late), off: (3.45 + late)...(3.8 + late), n: 2, curl: 0.1)
        }
        fl(s0, 120, 1, 0)
        fl(s0, 146, -1, 0.1)
        fl(s1, 104, -1, 0.14)
        fl(s2, 96, 1, 0.2)
        fl(b1, 56, 1, 0.24)
        func fr(_ st: RigChain, _ d: Double, _ side: Double, _ out: Double, _ length: Double, _ late: Double,
                body: String = "blBody") {
            b.fruit(on: st, kit: .blueberry, body: body, at: d, side: side, out: out, length: length,
                    green: (2.9 + late)...(3.5 + late), ripe: (3.4 + late)...(3.9 + late))
        }
        fr(s0, 118, 1, 9, 13, 0)
        fr(s0, 123, 1, 15, 12, 0.06, body: "blBody2")
        fr(s0, 112, 1, 6, 11, 0.14)
        fr(s0, 144, -1, 9, 13, 0.04, body: "blBody2")
        fr(s0, 150, -1, 14, 11, 0.12)
        fr(s0, 138, -1, 6, 11, 0.2)
        fr(s1, 102, -1, 9, 13, 0.05)
        fr(s1, 108, -1, 14, 12, 0.12, body: "blBody2")
        fr(s1, 84, 1, 8, 11, 0.18)
        fr(s2, 94, 1, 9, 13, 0.08, body: "blBody2")
        fr(s2, 100, 1, 14, 12, 0.14)
        fr(s2, 78, -1, 8, 11, 0.2)
        fr(b1, 54, 1, 8, 12, 0.1)
        fr(b1, 60, 1, 13, 11, 0.18, body: "blBody2")
        fr(b2, 40, -1, 8, 12, 0.16)
        fr(b2, 46, -1, 12, 11, 0.22, body: "blBody2")
        return b
    }
}
