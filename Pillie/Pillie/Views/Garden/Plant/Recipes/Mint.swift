import Foundation

extension PlantRecipe {
    @Sendable
    static func mint(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 70, start: .plug, sprout: .none, habit: .tender)
        let g = TubeColors(body: "#7fae4a", light: "#b4d07c", shade: "#5b8832")
        let pairs: [(left: String, right: String, length: Double)] = [
            ("miL1", "miL2", 36), ("miL2", "miL1", 40), ("miL3", "miL4", 34), ("miL4", "miL3", 30), ("miL5", "miL6", 22),
        ]
        @discardableResult
        func stalk(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double, _ count: Int, early: Bool = false) -> RigChain {
            let st = b.stem(lengths: late != 0 ? [0, 0, h * 0.3, h * 0.75, h] : [0, 22, h * 0.5, h * 0.82, h], lean: lean,
                            curve: -lean * 0.3, w0: 4.6, w1: 3.2, f: 1.6, dx: dx, kink: 0.06, colors: g)
            for index in 0..<count {
                let k = Double(index), pair = pairs[index]
                b.pair(on: st, at: h * (0.16 + 0.17 * k), pair.left, pair.right, length: pair.length * (late != 0 ? 0.9 : 1),
                       on: early && index == 0 ? 0.5...1.4 : (1.05 + late + 0.3 * k)...(1.9 + late + 0.3 * k), angle: 1.12,
                       curl: 0.36, z: index < 2 ? -1 : 1)
            }
            b.leaf(on: st, "miTip", at: .tip, side: 1, a0: 0, size: b.size("miTip", length: 17),
                   on: early ? 0.4...1.2 : (1.3 + late)...(2.2 + late), n: 2, curl: 0)
            return st
        }
        let s0 = stalk(0.02, 150, 0, 0, 5, early: true)
        stalk(-0.34, 122, -6, 0.5, 5)
        stalk(0.36, 116, 6, 0.7, 4)
        stalk(-0.7, 84, -10, 1.2, 3)
        b.leaf(on: s0, "miSpike", at: .tip, side: 1, a0: 0.03, size: b.size("miSpike", length: 28), on: 3.5...4.0, n: 3,
               curl: 0.1)
        return b
    }
}
