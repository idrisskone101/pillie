import Foundation

extension PlantRecipe {
    static func morningglory(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 172, start: .pea, sprout: .oval, habit: .soft)
        let g = TubeColors(body: "#7fae50", light: "#b2d084", shade: "#5a8636")
        b.cane = RigCane(height: 230, dx: -6, lean: 0.012, on: 1.15...1.8)
        let st = b.stem(lengths: [0, 12, 94, 170, 214], lean: -0.03, curve: 0.06, w0: 3.8, w1: 2.6, f: 1.5, n: 8,
                        kink: 0.22, kb: 5e8, colors: g)
        b.sprouts(on: st, off: 1.4...2.0)
        let leaves: [(d: Double, side: Double, part: String, length: Double)] = [
            (26, -1, "glL1", 44), (54, 1, "glL2", 46), (84, -1, "glL1", 46), (114, 1, "glL2", 44), (144, -1, "glL1", 40),
            (170, 1, "glL3", 34), (192, -1, "glL3", 28), (206, 1, "glL3", 22),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index), on = (1.1 + 0.28 * i)...(1.9 + 0.28 * i)
            let r = b.rachis(on: st, at: .distance(leaf.d), side: leaf.side, a0: leaf.side * 1.0, length: 14, on: on,
                             z: index < 3 ? -1 : 1, w0: 1.9, w1: 1.5, f: 3, colors: g)
            b.leaf(on: r, leaf.part, at: .tip, side: leaf.side, a0: leaf.side * 0.35, size: b.size(leaf.part, length: leaf.length),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: index < 3 ? -1 : 1, n: 2, curl: 0.2, f: 3)
        }
        b.leaf(on: st, "glTip", at: .tip, side: 1, a0: 0.1, size: b.size("glTip", length: 30), on: 1.5...2.4, n: 2, curl: 0.05)
        func fl(_ d: Double, _ side: Double, _ part: String, _ length: Double, _ late: Double) {
            b.leaf(on: st, "glBud", at: .distance(d), side: side, a0: side * 0.8, size: b.size("glBud", length: 24),
                   on: (2.3 + late)...(2.9 + late), off: (3.0 + late)...(3.35 + late), n: 2, curl: 0.08)
            b.leaf(on: st, part, at: .distance(d), side: side, a0: side * 0.85, size: b.size(part, length: length),
                   on: (3.0 + late)...(3.6 + late), n: 2, curl: 0.08, f: 3.6, flip: side)
        }
        fl(100, 1, "glF1", 34, 0)
        fl(128, -1, "glF2", 32, 0.06)
        fl(156, 1, "glF3", 30, 0.12)
        fl(70, -1, "glF1", 32, 0.04)
        fl(180, -1, "glF1", 30, 0.2)
        fl(200, 1, "glF2", 28, 0.3)
        fl(40, 1, "glF3", 28, 0.1)
        return b
    }
}
