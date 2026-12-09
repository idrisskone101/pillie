import Foundation

extension FruitKit {
    static let pea = FruitKit(
        body: "pePod1", cap: nil, isBall: false, w0: 1.8, w1: 1.5, a0: 1.2, a1: 0.5,
        unripe: UnripeColor(id: "pe", lo: .init(r: 168, g: 196, b: 110), hi: .init(r: 224, g: 236, b: 170), mid: nil)
    )
}

extension Leaflet {
    static let pea = [
        Leaflet(part: "peL1", frac: 0.42, side: -1, a0: -1.12, length: 23), Leaflet(part: "peL2", frac: 0.42, side: 1, a0: 1.1, length: 23),
        Leaflet(part: "peL2", frac: 0.76, side: -1, a0: -1.0, length: 19), Leaflet(part: "peL1", frac: 0.76, side: 1, a0: 1.0, length: 19),
        Leaflet(part: "peTendril", frac: 1, side: 0, a0: 0.12, length: 26),
    ]
}

extension PlantRecipe {
    @Sendable
    static func pea(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 67, start: .pea, sprout: .pea, habit: .soft)
        let g = TubeColors(body: "#86ad5a", light: "#b9d18c", shade: "#62863c")
        b.cane = RigCane(height: 230, dx: -6, lean: 0.012, on: 1.15...1.8)
        let st = b.stem(lengths: [0, 10, 96, 170, 214], lean: -0.03, curve: 0.06, w0: 3.6, w1: 2.6, f: 1.5, n: 8, kink: 0.22,
                        kb: 5e8, colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        let leaves: [(d: Double, side: Double, length: Double)] = [
            (26, -1, 30), (52, 1, 34), (80, -1, 36), (108, 1, 36), (136, -1, 34), (162, 1, 30), (186, -1, 26), (204, 1, 20),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index), on = (1.1 + 0.28 * i)...(1.9 + 0.28 * i)
            b.compound(on: st, at: .distance(leaf.d), side: leaf.side, a0: leaf.side * 1.05, length: leaf.length, on: on,
                       z: index < 3 ? -1 : 1, kit: Leaflet.pea, w0: 1.8, w1: 1.3, f: 3, colors: g)
            for side in [-1.0, 1.0] {
                b.leaf(on: st, "peStip", at: .distance(leaf.d), side: side, a0: side * 0.95, size: b.size("peStip", length: 16),
                       on: on, z: -1, n: 2, curl: 0.3)
            }
        }
        func fl(_ d: Double, _ side: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil) {
            b.leaf(on: st, "peFlower", at: .distance(d), side: side, a0: side * 0.95, size: b.size("peFlower", length: 19),
                   on: on, off: off, n: 2, curl: 0.1)
        }
        fl(122, -1, 2.4...3.0, off: 3.3...3.7)
        fl(150, 1, 2.5...3.1, off: 3.5...3.9)
        fl(192, -1, 2.9...3.5)
        fl(208, 1, 3.3...3.9)
        func fr(_ d: Double, _ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>,
                _ ripe: ClosedRange<Double>, body: String = "pePod1") {
            b.fruit(on: st, kit: .pea, body: body, at: d, side: side, out: out, length: length, green: green, ripe: ripe)
        }
        fr(96, 1, 12, 48, 2.6...3.3, 3.3...3.85)
        fr(124, -1, 12, 46, 2.8...3.4, 3.4...3.9)
        fr(152, 1, 11, 41, 3.0...3.6, 3.55...4.0)
        fr(70, -1, 12, 48, 2.7...3.35, 3.35...3.9, body: "pePod2")
        fr(110, 1, 12, 50, 2.75...3.4, 3.4...3.92, body: "pePod2")
        fr(138, -1, 12, 48, 2.9...3.5, 3.5...3.96)
        fr(166, 1, 11, 43, 3.05...3.65, 3.65...4.02, body: "pePod2")
        fr(84, 1, 12, 50, 2.65...3.3, 3.3...3.88)
        fr(180, -1, 10, 38, 3.1...3.7, 3.7...4.05)
        return b
    }
}
