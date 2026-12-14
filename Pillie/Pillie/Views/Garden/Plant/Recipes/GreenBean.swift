import Foundation

extension Leaflet {
    static let bean = [
        Leaflet(part: "gbL3", frac: 1, side: -1, a0: -1.2, length: 26), Leaflet(part: "gbL2", frac: 1, side: 1, a0: 1.2, length: 27),
        Leaflet(part: "gbL1", frac: 1, side: 0, a0: 0.04, length: 34),
    ]
}

extension FruitKit {
    static let bean = FruitKit(body: "gbPod", cap: nil, isBall: false, w0: 1.6, w1: 1.3, a0: 1.2, a1: 0.5)
}

extension PlantRecipe {
    static func greenbean(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 199, start: .pea, sprout: .oval, habit: .soft)
        b.cane = RigCane(height: 230, dx: -6, lean: 0.012, on: 1.15...1.8)
        let g = TubeColors(body: "#86ad5a", light: "#b9d18c", shade: "#62863c")
        let st = b.stem(lengths: [0, 10, 96, 170, 214], lean: -0.03, curve: 0.06, w0: 3.8, w1: 2.6, f: 1.5, n: 8,
                        kink: 0.22, kb: 5e8, colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        func cl(_ d: Double, _ side: Double, _ length: Double, _ on: ClosedRange<Double>, z: Double, size: Double) {
            b.compound(on: st, at: .distance(d), side: side, a0: side * 1.05, length: length, on: on, z: z, size: size,
                       kit: Leaflet.bean, w0: 1.9, w1: 1.4, f: 3, colors: g)
        }
        let leaves: [(d: Double, side: Double, length: Double)] = [
            (26, -1, 24), (54, 1, 26), (84, -1, 28), (114, 1, 28), (144, -1, 26), (170, 1, 22), (192, -1, 18), (206, 1, 14),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index)
            cl(leaf.d, leaf.side, leaf.length, (1.1 + 0.28 * i)...(1.9 + 0.28 * i), z: index < 3 ? -1 : 1,
               size: 1 - 0.05 * i)
        }
        b.leaf(on: st, "gbTip", at: .tip, side: 1, a0: 0.1, size: b.size("gbTip", length: 30), on: 1.5...2.4, n: 2,
               curl: 0.05)
        func fl(_ d: Double, _ side: Double, _ late: Double, stay: Bool = false) {
            b.leaf(on: st, "gbBud", at: .distance(d), side: side, a0: side * 0.9, size: b.size("gbBud", length: 16),
                   on: (2.3 + late)...(2.9 + late), off: (3.0 + late)...(3.3 + late), n: 2, curl: 0.1)
            b.leaf(on: st, "gbFlower", at: .distance(d), side: side, a0: side * 0.95, size: b.size("gbFlower", length: 24),
                   on: (2.95 + late)...(3.4 + late), off: stay ? nil : (3.5 + late)...(3.85 + late), n: 2, curl: 0.1,
                   flip: side)
        }
        fl(120, -1, -0.5)
        fl(148, 1, -0.4)
        fl(190, -1, 0.1, stay: true)
        fl(208, 1, 0.4, stay: true)
        fl(164, -1, 0.2, stay: true)
        func fr(_ d: Double, _ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>,
                _ ripe: ClosedRange<Double>, body: String? = nil) {
            b.fruit(on: st, kit: .bean, body: body, at: d, side: side, out: out, length: length, green: green, ripe: ripe)
        }
        fr(96, 1, 11, 56, 2.6...3.3, 3.3...3.85)
        fr(124, -1, 11, 54, 2.8...3.4, 3.4...3.9)
        fr(152, 1, 10, 46, 3.0...3.6, 3.55...4.0)
        fr(70, -1, 11, 54, 2.7...3.35, 3.35...3.9)
        fr(110, 1, 11, 40, 2.75...3.4, 3.4...3.92, body: "gbPod2")
        fr(138, -1, 11, 52, 2.9...3.5, 3.5...3.96)
        fr(84, 1, 11, 50, 2.65...3.3, 3.3...3.88)
        fr(176, -1, 9, 34, 3.1...3.7, 3.7...4.05, body: "gbPod2")
        return b
    }
}
