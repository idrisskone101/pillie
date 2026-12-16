import Foundation

extension FruitKit {
    static let cucumber = FruitKit(body: "cuBody", cap: nil, isBall: false, w0: 2, w1: 1.7, a0: 1.2, a1: 0.5)
}

extension PlantRecipe {
    static func cucumber(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 115, start: .flat, sprout: .oval, habit: .tender)
        let g = TubeColors(body: "#7fae50", light: "#b2d084", shade: "#5a8636")
        b.cane = RigCane(height: 226, dx: -6, lean: 0.012, on: 1.15...1.8)
        let st = b.stem(lengths: [0, 12, 92, 168, 210], lean: -0.03, curve: 0.06, w0: 4.6, w1: 3, f: 1.5, n: 8, kink: 0.2,
                        kb: 5e8, colors: g)
        b.sprouts(on: st, off: 1.4...2.0)
        let leaves: [(d: Double, side: Double, part: String, length: Double)] = [
            (26, -1, "cuL1", 46), (54, 1, "cuL2", 50), (84, -1, "cuL1", 52), (114, 1, "cuL2", 50), (144, -1, "cuL1", 44),
            (170, 1, "cuL3", 36), (192, -1, "cuL3", 28), (206, 1, "cuL3", 22),
        ]
        for (index, leaf) in leaves.enumerated() {
            let i = Double(index), on = (1.1 + 0.28 * i)...(1.9 + 0.28 * i)
            b.leaf(on: st, leaf.part, at: .distance(leaf.d), side: leaf.side, a0: leaf.side * 1.05,
                   size: b.size(leaf.part, length: leaf.length), on: on, z: index < 3 ? -1 : 1, n: 3, curl: 0.3, f: 2.9)
            if index % 2 == 1 {
                b.leaf(on: st, "cuTendril", at: .distance(leaf.d + 4), side: -leaf.side, a0: -leaf.side * 0.8,
                       size: b.size("cuTendril", length: 26), on: (on.lowerBound + 0.2)...(on.upperBound + 0.2), z: -1, n: 2,
                       curl: 0.1)
            }
        }
        func fl(_ d: Double, _ side: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil) {
            b.leaf(on: st, "cuFlower", at: .distance(d), side: side, a0: side * 0.9, size: b.size("cuFlower", length: 20),
                   on: on, off: off, n: 2, curl: 0.1)
        }
        fl(120, -1, 2.4...3.0, off: 3.3...3.7)
        fl(150, 1, 2.5...3.1, off: 3.5...3.9)
        fl(184, -1, 2.9...3.5)
        fl(202, 1, 3.3...3.9)
        b.leaf(on: st, "cuBud", at: .distance(210), side: -1, a0: -0.5, size: b.size("cuBud", length: 15), on: 3.2...3.8, n: 2,
               curl: 0.1)
        func fr(_ d: Double, _ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>,
                _ ripe: ClosedRange<Double>, body: String = "cuBody") {
            b.fruit(on: st, kit: .cucumber, body: body, at: d, side: side, out: out, length: length, green: green, ripe: ripe)
        }
        fr(70, 1, 11, 54, 2.6...3.4, 3.3...3.85)
        fr(98, -1, 11, 50, 2.7...3.5, 3.4...3.9)
        fr(128, 1, 10, 46, 2.9...3.6, 3.5...3.95)
        fr(158, -1, 10, 34, 3.1...3.75, 3.7...4.05, body: "cuBody2")
        fr(180, 1, 9, 28, 3.3...3.9, 3.8...4.1, body: "cuBody2")
        return b
    }
}
