import Foundation

extension PlantRecipe {
    static func snapdragon(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 166, start: .seeds, sprout: .tiny, habit: .soft)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a")
        func dpair(_ s: RigChain, _ d: Double, _ left: String, _ right: String, _ len: Double, _ on: ClosedRange<Double>,
                   z: Double = 1) {
            b.pair(on: s, at: d, left, right, length: len, on: on, angle: 0.95, curl: 0.3, z: z)
        }
        @discardableResult
        func spikeStem(_ lean: Double, _ curve: Double, _ dx: Double, _ h: Double, _ late: Double, _ n: Int, _ sz: Double,
                       first: Bool = false) -> RigChain {
            let lengths = late != 0 ? [0, 0, h * 0.3, h * 0.8, h] : [0, 18, h * 0.42, h * 0.82, h]
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: 4.8, w1: 3, f: 1.5, dx: dx, kink: 0.05,
                            kb: 1.2e8, colors: g)
            for k in 0..<5 {
                let kk = Double(k)
                let (left, right) = k % 2 == 1 ? ("drL2", "drL1") : ("drL1", "drL2")
                dpair(st, h * (0.1 + 0.09 * kk), left, right, (42 - 4 * kk) * sz,
                      (1.05 + late + 0.26 * kk)...(1.9 + late + 0.26 * kk), z: k < 2 ? -1 : 1)
            }
            dpair(st, h * 0.56, "drL3", "drL3", 22 * sz, (2.3 + late)...(3.0 + late))
            for j in 0..<n {
                for side in [-1.0, 1.0] {
                    let part = (j + (side > 0 ? 1 : 0)) % 3 == 0 ? "drF3" : "drF1"
                    let d = h * (0.6 + 0.34 * Double(j) / Double(n)) + (side > 0 ? 4 : 0)
                    let t = late + 0.08 * Double(j)
                    b.leaf(on: st, "drBud", at: .distance(d), side: side, a0: side * (1.0 - 0.05 * Double(j)),
                           size: b.size("drBud", length: 15 * sz), on: (2.3 + t)...(2.9 + t), off: (3.0 + t)...(3.35 + t),
                           n: 2, curl: 0.05, f: 4.5)
                    b.leaf(on: st, part, at: .distance(d), side: side, a0: side * (1.2 - 0.06 * Double(j)),
                           size: b.size(part, length: (26 - 1.1 * Double(j)) * sz), on: (3.05 + t)...(3.6 + t), n: 2,
                           curl: 0.05, f: 4.5, flip: side)
                }
            }
            for j in 0..<n {
                let side = j % 2 == 1 ? 1.0 : -1.0
                let on = (3.1 + late + 0.08 * Double(j))...(3.7 + late + 0.08 * Double(j))
                b.leaf(on: st, "drF2", at: .distance(h * (0.63 + 0.34 * Double(j) / Double(n))), side: side, a0: side * 0.28,
                       size: b.size("drF2", length: (24 - 1.1 * Double(j)) * sz), on: on, z: 1, n: 2, curl: 0.03, f: 4.5)
            }
            b.leaf(on: st, "drTip", at: .tip, side: 1, a0: 0, size: b.size("drTip", length: 26 * sz),
                   on: (2.2 + late)...(3.0 + late), n: 2, curl: 0, f: 4.5)
            if first { b.sprouts(on: st, off: 1.3...1.9) }
            return st
        }
        spikeStem(0.02, -0.04, 0, 176, 0, 6, 1, first: true)
        spikeStem(-0.32, 0.06, -5, 142, 0.2, 5, 0.88)
        spikeStem(0.36, -0.06, 5, 124, 0.3, 4, 0.8)
        return b
    }
}
