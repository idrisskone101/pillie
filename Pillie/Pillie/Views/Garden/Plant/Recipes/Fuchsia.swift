import Foundation

extension FruitKit {
    static let fuchsia = FruitKit(
        body: "fuB1", cap: nil, isBall: false, w0: 1.5, w1: 1.2, a0: 1.25, a1: 0.55,
        unripe: UnripeColor(id: "fu", lo: .init(r: 196, g: 70, b: 110), hi: .init(r: 250, g: 180, b: 200), mid: nil)
    )
}

extension PlantRecipe {
    static func fuchsia(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 169, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#a0745a", light: "#c8a088", shade: "#724c38")
        func s(_ lengths: [Double], _ lean: Double, _ curve: Double, _ h: Double, _ n: Int, _ late: Double, _ early: Bool,
               dx: Double = 0, arch: Double = 0) -> RigChain {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: 4.2, w1: 2.4, f: 1.7, dx: dx, kink: 0.1,
                            arch: arch, kb: 2.2e8, colors: g)
            for index in 0..<n {
                let j = Double(index)
                let on = early && index < 2 ? (0.4 + 0.2 * j)...(1.3 + 0.2 * j) : (1.05 + late + 0.22 * j)...(1.9 + late + 0.22 * j)
                b.pair(on: st, at: h * (0.14 + 0.78 * j / Double(n)), index % 2 == 1 ? "fuL2" : "fuL1",
                       index % 2 == 1 ? "fuL1" : "fuL2", length: 36 - 10 * j / Double(n), on: on, angle: 1.0, curl: 0.3,
                       z: index % 2 == 1 ? -1 : 1)
            }
            b.leaf(on: st, "fuL4", at: .tip, side: 1, a0: 0.1, size: b.size("fuL4", length: 18),
                   on: ((early ? 0.4 : 1.3) + late)...((early ? 1.2 : 2.2) + late), n: 2, curl: 0.1)
            return st
        }
        let s0 = s([0, 30, 80, 124, 150], 0.03, 0.05, 150, 7, 0, true)
        let s1 = s([0, 0, 44, 98, 128], -0.46, -0.12, 128, 6, 0.6, false, dx: -4, arch: -0.5)
        let s2 = s([0, 0, 40, 92, 122], 0.5, 0.14, 122, 6, 0.7, false, dx: 4, arch: 0.5)
        func fl(_ st: RigChain, _ d: Double, _ side: Double, _ body: String, _ length: Double, _ late: Double) {
            b.fruit(on: st, kit: .fuchsia, body: body, at: d, side: side, out: 9, length: length,
                    green: (2.4 + late)...(3.05 + late), ripe: (3.0 + late)...(3.6 + late))
        }
        fl(s0, 146, 1, "fuB1", 38, 0)
        fl(s0, 128, -1, "fuB2", 36, 0.08)
        fl(s0, 108, 1, "fuB3", 28, 0.2)
        fl(s1, 124, -1, "fuB2", 36, 0.05)
        fl(s1, 104, -1, "fuB1", 34, 0.14)
        fl(s1, 84, 1, "fuB3", 26, 0.26)
        fl(s2, 118, 1, "fuB1", 36, 0.1)
        fl(s2, 98, 1, "fuB2", 34, 0.18)
        fl(s2, 78, -1, "fuB3", 26, 0.3)
        b.fruit(on: s0, kit: .fuchsia, body: "fuBud", at: 88, side: -1, out: 8, length: 19, green: 3.0...3.6, ripe: 3.9...4.5)
        b.fruit(on: s1, kit: .fuchsia, body: "fuBud", at: 64, side: -1, out: 8, length: 18, green: 3.1...3.7, ripe: 4.0...4.6)
        return b
    }
}
