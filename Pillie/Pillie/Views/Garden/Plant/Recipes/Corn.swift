import Foundation

extension PlantRecipe {
    static func corn(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 133, start: .kernel, sprout: .spear, habit: .soft)
        let g = TubeColors(body: "#86b04a", light: "#b8d27e", shade: "#5e8830"), h = 226.0
        let st = b.stem(lengths: [0, 10, 92, 182, h], lean: 0.02, curve: -0.04, w0: 9, w1: 5, f: 1.15, n: 7, kink: 0.04,
                        colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        let leaves: [(d: Double, side: Double, part: String, length: Double)] = [
            (20, -1, "mzL1", 78), (42, 1, "mzL2", 92), (70, -1, "mzL3", 100), (100, 1, "mzL2", 104), (130, -1, "mzL1", 98),
            (158, 1, "mzL3", 86), (184, -1, "mzL4", 68), (206, 1, "mzL4", 50),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index)
            b.leaf(on: st, leaf.part, at: .distance(leaf.d), side: leaf.side, a0: leaf.side * (0.62 + 0.03 * i),
                   size: b.size(leaf.part, length: leaf.length), on: (1.1 + 0.26 * i)...(2.0 + 0.26 * i),
                   z: index % 3 != 0 ? -1 : 1, n: 4, curl: 0.95, f: 2.6, flip: leaf.side)
        }
        b.leaf(on: st, "mzTassel", at: .tip, side: 1, a0: 0, size: b.size("mzTassel", length: 42), on: 2.8...3.5, n: 2, curl: 0,
               f: 3.6)
        func ear(_ d: Double, _ side: Double, _ late: Double, _ len: Double) {
            b.leaf(on: st, "mzEar2", at: .distance(d), side: side, a0: side * 0.5, size: b.size("mzEar2", length: len * 0.8),
                   on: (2.6 + late)...(3.2 + late), off: (3.4 + late)...(3.75 + late), z: 1, n: 2, curl: 0, f: 3.4)
            b.leaf(on: st, "mzEar", at: .distance(d), side: side, a0: side * 0.56, size: b.size("mzEar", length: len),
                   on: (3.4 + late)...(3.95 + late), z: 1, n: 2, curl: 0, f: 3)
        }
        ear(98, 1, 0, 60)
        ear(130, -1, 0.1, 52)
        return b
    }
}
