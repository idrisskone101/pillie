import Foundation

extension PlantRecipe {
    static func oregano(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 214, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#a08c60", light: "#c6b68c", shade: "#72643e")
        let pairs: [(left: String, right: String, length: Double)] = [
            ("orL1", "orL2", 24), ("orL2", "orL1", 26), ("orL4", "orL1", 24), ("orL1", "orL4", 21),
            ("orL3", "orL3", 17), ("orL3", "orL3", 14),
        ]
        @discardableResult
        func stage(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double, _ n: Int, early: Bool = false,
                   flower: Double? = nil) -> RigChain {
            let lengths = late != 0 ? [0, 0, h * 0.3, h * 0.75, h] : [0, 22, h * 0.5, h * 0.82, h]
            let st = b.stem(lengths: lengths, lean: lean, curve: -lean * 0.3, w0: 3.4, w1: 2.2, f: 1.7, dx: dx,
                            kink: 0.08, kb: 1.6e8, colors: g)
            for k in 0..<n {
                let kd = Double(k), pair = pairs[k]
                let on = early && k < 2 ? (0.5 + 0.2 * kd)...(1.4 + 0.2 * kd)
                                        : (1.05 + late + 0.26 * kd)...(1.9 + late + 0.26 * kd)
                b.pair(on: st, at: h * (0.14 + 0.14 * kd), pair.left, pair.right,
                       length: pair.length * (late != 0 ? 0.92 : 1), on: on, angle: 1.05, curl: 0.3, z: k < 2 ? -1 : 1)
            }
            b.leaf(on: st, "orTip", at: .tip, side: 1, a0: 0, size: b.size("orTip", length: 15),
                   on: early ? 0.4...1.2 : (1.3 + late)...(2.2 + late), off: flower.map { (3.0 + $0)...(3.4 + $0) },
                   n: 2, curl: 0)
            if let flower {
                b.leaf(on: st, "orBud", at: .tip, side: 1, a0: 0, size: b.size("orBud", length: 16),
                       on: (2.9 + flower)...(3.4 + flower), off: (3.5 + flower)...(3.8 + flower), n: 2, curl: 0, f: 4.5)
                let part = flower > 0.25 ? "orF2" : "orF1"
                b.leaf(on: st, part, at: .tip, side: 1, a0: 0.03, size: b.size(part, length: flower > 0.25 ? 22 : 27),
                       on: (3.5 + flower)...(3.98 + flower), n: 2, curl: 0.05, f: 4.2)
            }
            return st
        }
        stage(0.02, 138, 0, 0, 6, early: true, flower: 0.01)
        stage(-0.3, 118, -5, 0.4, 6, flower: 0.1)
        stage(0.34, 112, 5, 0.5, 5, flower: 0.2)
        stage(-0.62, 92, -9, 0.9, 4, flower: 0.3)
        stage(0.66, 88, 9, 1.0, 4)
        stage(-0.96, 64, -13, 1.3, 3)
        stage(0.98, 60, 13, 1.4, 3)
        return b
    }
}
