import Foundation

extension PlantRecipe {
    @Sendable
    static func lavender(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 22, start: .plug, sprout: .lavender, habit: .woody)
        let g = TubeColors(body: "#9aab7c", light: "#c2cdaa", shade: "#75895c")
        let stalks: [(lean: Double, height: Double, dx: Double, f: Double)] = [
            (0, 190, 0, 1.5), (-0.26, 172, -4, 1.65), (0.25, 176, 4, 1.6), (-0.52, 144, -7, 1.8), (0.5, 150, 7, 1.75),
        ]
        let leaves: [(d: Double, side: Double)] = [(10, 1), (22, -1), (36, 1), (50, -1), (64, 1)]
        for (i, stalk) in stalks.enumerated() {
            let h = stalk.height, late = i > 0 ? 0.2 + 0.08 * Double(i) : 0
            let st = b.stem(lengths: i > 0 ? [0, 0, h * 0.2, h * 0.72, h] : [0, 24, h * 0.36, h * 0.78, h], lean: stalk.lean,
                            curve: stalk.lean * 0.25, w0: 3.3, w1: 2.3, f: stalk.f, dx: stalk.dx, kink: 0.05, kb: 2.4e8, colors: g)
            if i == 0 { b.sprouts(on: st, off: 1.3...1.9) }
            for (index, leaf) in leaves.enumerated() {
                let k = Double(index), part = ["lvL1", "lvL2", "lvL3"][(index + i) % 3]
                b.leaf(on: st, part, at: .distance(leaf.d * (h / 190)), side: leaf.side,
                       a0: leaf.side * (0.62 + 0.1 * Double(index % 2)), size: b.size(part, length: 40 - 4 * k),
                       on: (1.1 + 0.12 * k + late * 0.5)...(2.0 + 0.15 * k + late * 0.5), n: 2, curl: 0.25)
            }
            for index in 0..<6 {
                for side in [-1.0, 1.0] {
                    let j = Double(index), part = ["lvF1", "lvF2", "lvF3"][(index + i + (side > 0 ? 1 : 0)) % 3]
                    b.leaf(on: st, part, at: .distance(h * (0.58 + 0.068 * j) + (side > 0 ? 3 : 0)), side: side,
                           a0: side * (0.9 - 0.07 * j), size: b.size(part, length: 12.5 - 0.5 * j),
                           on: (2.3 + 0.1 * j + late * 0.3)...(3.1 + 0.14 * j), n: 2, curl: 0.05, f: 4.5)
                }
            }
            b.leaf(on: st, "lvTip", at: .tip, side: 1, a0: 0, size: b.size("lvTip", length: 15), on: 2.5...3.5, n: 2, curl: 0,
                   f: 4.5)
        }
        return b
    }
}
