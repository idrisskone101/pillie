import Foundation

extension FruitKit {
    static let zucchini = FruitKit(body: "zuBody", cap: nil, isBall: false, w0: 2.6, w1: 2.2, a0: 1.0, a1: 0.75)
}

extension PlantRecipe {
    static func zucchini(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 187, start: .flat, sprout: .oval, habit: .soft)
        let g = TubeColors(body: "#88ae4c", light: "#b8d082", shade: "#628634")
        let cr = b.stem(lengths: [0, 24, 16, 14, 14], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.6, n: 3, kink: 0, colors: g)
        b.sprouts(on: cr, off: 1.4...2.0)
        func pad(_ a0: Double, _ length: Double, _ part: String, _ len: Double, _ on: ClosedRange<Double>, z: Double = 1) {
            let side = a0 < 0 ? -1.0 : 1.0
            let r = b.rachis(on: cr, at: .distance(7), side: side, a0: a0, length: length, on: on, z: z, w0: 5, w1: 3.6,
                             f: 2.4, colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.35, size: b.size(part, length: len * 1.14),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.12, f: 3)
        }
        pad(-0.3, 70, "zuL1", 60, 1.1...2.0, z: -1)
        pad(0.34, 76, "zuL2", 60, 1.2...2.1, z: -1)
        pad(-0.8, 58, "zuL2", 56, 1.5...2.4, z: -1)
        pad(0.82, 62, "zuL1", 56, 1.6...2.5, z: -1)
        pad(0.02, 96, "zuL1", 58, 1.9...2.8, z: -1)
        pad(-1.22, 42, "zuL3", 42, 2.2...3.0)
        pad(1.2, 44, "zuL3", 42, 2.3...3.1)
        pad(0.56, 50, "zuL4", 34, 2.5...3.3)
        pad(-0.6, 46, "zuL4", 32, 2.6...3.4)
        func fl(_ a0: Double, _ length: Double, _ part: String, _ len: Double, _ on: ClosedRange<Double>,
                off: ClosedRange<Double>? = nil) {
            let r = b.rachis(on: cr, at: .distance(8), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, w0: 3.2,
                             w1: 2.4, f: 3, colors: g)
            b.leaf(on: r, part, at: .tip, side: 1, a0: 0.1, size: b.size(part, length: len * 1.15),
                   on: (on.lowerBound + 0.2)...(on.upperBound + 0.2), off: off, n: 2, curl: 0.05)
        }
        fl(-0.16, 108, "zuFlower", 32, 2.3...3.0, off: 3.5...3.95)
        fl(0.48, 84, "zuFlower", 30, 2.5...3.2)
        fl(-0.5, 70, "zuBud", 26, 2.9...3.6)
        func fr(_ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>, _ ripe: ClosedRange<Double>,
                body: String? = nil, a0: Double = 1.0, a1: Double = 0.75) {
            b.fruit(on: cr, kit: .zucchini, body: body, at: 8, side: side, out: out, length: length, green: green,
                   ripe: ripe, a0: a0, a1: a1)
        }
        fr(1, 46, 70, 2.6...3.4, 3.3...3.9, a0: 1.25, a1: 1.1)
        fr(-1, 48, 60, 2.8...3.5, 3.45...3.98, a0: 1.25, a1: 1.1)
        fr(1, 22, 40, 3.0...3.7, 3.6...4.05, body: "zuBody2", a0: 0.6, a1: 1.0)
        return b
    }
}
