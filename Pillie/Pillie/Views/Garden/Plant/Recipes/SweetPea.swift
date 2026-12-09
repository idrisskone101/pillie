import Foundation

extension Leaflet {
    static let sweetpea = [
        Leaflet(part: "swL1", frac: 0.52, side: -1, a0: -1.1, length: 25), Leaflet(part: "swL2", frac: 0.52, side: 1, a0: 1.08, length: 24),
        Leaflet(part: "swTendril", frac: 1, side: 0, a0: 0.12, length: 26),
    ]
}

extension PlantRecipe {
    static func sweetpea(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 109, start: .pea, sprout: .pea, habit: .soft)
        let g = TubeColors(body: "#86ad5a", light: "#b9d18c", shade: "#62863c")
        b.cane = RigCane(height: 230, dx: -6, lean: 0.012, on: 1.15...1.8)
        let st = b.stem(lengths: [0, 10, 96, 170, 214], lean: -0.03, curve: 0.06, w0: 3.6, w1: 2.6, f: 1.5, n: 8, kink: 0.22,
                        kb: 5e8, colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        let leaves: [(d: Double, side: Double, length: Double)] = [
            (26, -1, 28), (52, 1, 32), (80, -1, 34), (108, 1, 34), (136, -1, 32), (162, 1, 28), (186, -1, 24), (204, 1, 18),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index), on = (1.1 + 0.28 * i)...(1.9 + 0.28 * i)
            b.compound(on: st, at: .distance(leaf.d), side: leaf.side, a0: leaf.side * 1.05, length: leaf.length, on: on,
                       z: index < 3 ? -1 : 1, kit: Leaflet.sweetpea, w0: 1.8, w1: 1.3, f: 3, colors: g)
            b.leaf(on: st, "swL3", at: .distance(leaf.d), side: -leaf.side, a0: -leaf.side * 0.9,
                   size: b.size("swL3", length: 15), on: on, z: -1, n: 2, curl: 0.3)
        }
        func fl(_ d: Double, _ side: Double, _ part: String, _ len: Double, _ late: Double) {
            b.leaf(on: st, "swBud", at: .distance(d), side: side, a0: side * 0.9, size: b.size("swBud", length: 14),
                   on: (2.3 + late)...(2.9 + late), off: (3.0 + late)...(3.35 + late), n: 2, curl: 0.1)
            b.leaf(on: st, part, at: .distance(d), side: side, a0: side * 0.95, size: b.size(part, length: len),
                   on: (3.0 + late)...(3.6 + late), n: 2, curl: 0.1, f: 3.6)
        }
        fl(96, 1, "swF1", 32, 0)
        fl(122, -1, "swF2", 31, 0.06)
        fl(150, 1, "swF3", 28, 0.12)
        fl(70, -1, "swF2", 30, 0.04)
        fl(110, 1, "swF2", 29, 0.1)
        fl(138, -1, "swF1", 30, 0.16)
        fl(166, 1, "swF1", 28, 0.22)
        fl(190, -1, "swF3", 26, 0.3)
        fl(208, 1, "swF2", 24, 0.36)
        return b
    }
}
