import Foundation

extension FruitKit {
    static let pumpkin = FruitKit(
        body: "puBody", cap: "puCap", capWidth: 0.44, capK: 0.7, isBall: true,
        unripe: UnripeColor(id: "pu", lo: .init(r: 90, g: 150, b: 60), hi: .init(r: 214, g: 228, b: 150), mid: .init(r: 240, g: 200, b: 90))
    )
}

extension PlantRecipe {
    static func pumpkin(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 124, start: .flat, sprout: .oval, habit: .soft)
        let g = TubeColors(body: "#88ae4c", light: "#b8d082", shade: "#628634")
        let cr = b.stem(lengths: [0, 24, 16, 14, 14], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.6, n: 3, kink: 0, colors: g)
        b.sprouts(on: cr, off: 1.4...2.0)
        func pad(_ a0: Double, _ length: Double, _ part: String, _ len: Double, _ on: ClosedRange<Double>, z: Double = 1) {
            let side: Double = a0 < 0 ? -1 : 1
            let r = b.rachis(on: cr, at: .distance(7), side: side, a0: a0, length: length, on: on, z: z, w0: 3, w1: 2.2, f: 2.4,
                             colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.35, size: b.size(part, length: len),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.12, f: 3)
        }
        pad(-0.34, 62, "puL1", 56, 1.1...2.0, z: -1)
        pad(0.3, 70, "puL2", 58, 1.2...2.1, z: -1)
        pad(-0.86, 52, "puL2", 52, 1.5...2.4, z: -1)
        pad(0.84, 56, "puL1", 52, 1.6...2.5, z: -1)
        pad(-0.02, 86, "puL1", 58, 1.9...2.8, z: -1)
        pad(-1.24, 40, "puL3", 36, 2.2...3.0)
        pad(1.2, 42, "puL3", 38, 2.3...3.1)
        pad(0.56, 50, "puL2", 44, 2.5...3.3)
        pad(-0.6, 46, "puL1", 42, 2.6...3.4)
        func fl(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil) {
            let r = b.rachis(on: cr, at: .distance(8), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, w0: 2.2, w1: 1.7,
                             f: 3, colors: g)
            b.leaf(on: r, "puFlower", at: .tip, side: 1, a0: 0.1, size: b.size("puFlower", length: 27),
                   on: (on.lowerBound + 0.2)...(on.upperBound + 0.2), off: off, n: 2, curl: 0.05)
        }
        fl(-0.18, 100, 2.3...3.0, off: 3.5...3.95)
        fl(0.5, 78, 2.5...3.2)
        func fr(_ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>, _ ripe: ClosedRange<Double>,
                body: String = "puBody", a0: Double = 1.0, a1: Double = 0.75) {
            b.fruit(on: cr, kit: .pumpkin, body: body, at: 8, side: side, out: out, length: length, green: green, ripe: ripe,
                    a0: a0, a1: a1)
        }
        fr(1, 62, 46, 2.6...3.4, 3.3...3.9)
        fr(-1, 66, 34, 2.8...3.5, 3.45...3.98)
        fr(1, 30, 24, 3.0...3.7, 3.6...4.05, body: "puBody2", a0: 0.6, a1: 1.0)
        return b
    }
}
