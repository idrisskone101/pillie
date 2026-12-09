import Foundation

extension PlantRecipe {
    static func sage(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 145, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#9fb08a", light: "#c6d2b4", shade: "#77896a")
        let pairs: [(left: String, right: String, length: Double)] = [
            ("sgL1", "sgL2", 44), ("sgL2", "sgL1", 46), ("sgL3", "sgL4", 38), ("sgL4", "sgL3", 32), ("sgL5", "sgL6", 24),
        ]
        @discardableResult
        func stalk(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double, _ count: Int, early: Bool = false) -> RigChain {
            let st = b.stem(lengths: late != 0 ? [0, 0, h * 0.3, h * 0.75, h] : [0, 22, h * 0.5, h * 0.82, h], lean: lean,
                            curve: -lean * 0.3, w0: 4.6, w1: 3.2, f: 1.6, dx: dx, kink: 0.06, kb: 1.2e8, colors: g)
            for index in 0..<count {
                let k = Double(index), pair = pairs[index]
                b.pair(on: st, at: h * (0.16 + 0.17 * k), pair.left, pair.right, length: pair.length * (late != 0 ? 0.9 : 1),
                       on: early && index == 0 ? 0.5...1.4 : (1.05 + late + 0.3 * k)...(1.9 + late + 0.3 * k), angle: 1.05,
                       curl: 0.3, z: index < 2 ? -1 : 1)
            }
            b.leaf(on: st, "sgTip", at: .tip, side: 1, a0: 0, size: b.size("sgTip", length: 19),
                   on: early ? 0.4...1.2 : (1.3 + late)...(2.2 + late), n: 2, curl: 0)
            return st
        }
        let s0 = stalk(0.02, 136, 0, 0, 5, early: true)
        let s1 = stalk(-0.36, 112, -6, 0.5, 5)
        stalk(0.38, 106, 6, 0.7, 4)
        stalk(-0.74, 78, -10, 1.2, 3)
        stalk(0.76, 74, 10, 1.3, 3)
        b.leaf(on: s0, "sgSpike", at: .tip, side: 1, a0: 0.03, size: b.size("sgSpike", length: 36), on: 3.4...3.95, n: 3,
               curl: 0.1)
        b.leaf(on: s1, "sgSpike", at: .tip, side: -1, a0: -0.05, size: b.size("sgSpike", length: 28), on: 3.55...4.05, n: 3,
               curl: 0.1)
        return b
    }
}
