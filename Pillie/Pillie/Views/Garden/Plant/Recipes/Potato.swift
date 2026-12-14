import Foundation

extension PlantRecipe {
    static func potato(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 196, start: .spud, sprout: .none, habit: .soft)
        b.root = RigRoot(part: b.part("ttRoot"), length: 60, up: 24, on: 2.9...3.95)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a")
        func S(lengths: [Double], lean: Double, curve: Double, dx: Double = 0, h: Double, n: Int, late: Double) -> RigChain {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: 5.2, w1: 3.4, f: 1.6, dx: dx, kink: 0.1,
                            kb: 8e7, colors: g)
            for j in 0..<n {
                let jd = Double(j), side = j % 2 == 1 ? 1.0 : -1.0
                let part = ["ttL1", "ttL2", "ttL3"][j % 3]
                b.leaf(on: st, part, at: .distance(h * (0.14 + 0.74 * jd / Double(n))), side: side,
                       a0: side * (0.95 - 0.03 * jd),
                       size: b.size(part, length: (54 - 16 * jd / Double(n)) * (late != 0 ? 0.9 : 1.0)),
                       on: (1.05 + late + 0.24 * jd)...(1.9 + late + 0.24 * jd), z: j < 2 ? -1 : 1, n: 3, curl: 0.3, f: 3)
            }
            b.leaf(on: st, "ttL4", at: .tip, side: 1, a0: 0.1, size: b.size("ttL4", length: 26),
                   on: (1.3 + late)...(2.2 + late), n: 2, curl: 0.1)
            return st
        }
        let s0 = S(lengths: [0, 16, 64, 112, 136], lean: 0.03, curve: -0.05, h: 136, n: 6, late: 0)
        let s1 = S(lengths: [0, 0, 36, 86, 112], lean: -0.46, curve: -0.06, dx: -5, h: 112, n: 5, late: 0.5)
        _ = S(lengths: [0, 0, 30, 78, 104], lean: 0.5, curve: 0.06, dx: 5, h: 104, n: 5, late: 0.6)
        func fl(_ st: RigChain, _ late: Double) {
            b.leaf(on: st, "ttBud", at: .tip, side: 1, a0: 0.2, size: b.size("ttBud", length: 22),
                   on: (2.4 + late)...(3.0 + late), off: (3.4 + late)...(3.8 + late), n: 2, curl: 0.05)
            b.leaf(on: st, "ttFlower", at: .tip, side: -1, a0: -0.5, size: b.size("ttFlower", length: 22),
                   on: (3.0 + late)...(3.5 + late), n: 2, curl: 0.05)
            b.leaf(on: st, "ttFlower", at: .tip, side: 1, a0: 0.6, size: b.size("ttFlower", length: 20),
                   on: (3.2 + late)...(3.7 + late), n: 2, curl: 0.05)
        }
        fl(s0, 0)
        fl(s1, 0.15)
        return b
    }
}
