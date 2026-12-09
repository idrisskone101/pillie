import Foundation

extension FruitKit {
    /// A bell that hangs like a fruit and opens as it "ripens".
    static let foxglove = FruitKit(
        body: "fxB1", cap: nil, isBall: false, w0: 1.8, w1: 1.5, a0: 1.2, a1: 0.5,
        unripe: UnripeColor(id: "fx", lo: .init(r: 150, g: 176, b: 96), hi: .init(r: 226, g: 224, b: 190), mid: nil)
    )
}

extension PlantRecipe {
    static func foxglove(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 97, start: .seeds, sprout: .tiny, habit: .soft)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a"), h = 212.0
        let st = b.stem(lengths: [0, 14, 22, 150, h], lean: 0.03, curve: -0.05, w0: 6.4, w1: 3.6, f: 1.3, n: 7, kink: 0.04,
                        kb: 1e8, colors: g)
        b.sprouts(on: st, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, z: Double = -1) {
            b.leaf(on: st, part, at: .distance(d), side: a0 < 0 ? -1 : 1, a0: a0, size: b.size(part, length: len), on: on, z: z,
                   n: 3, curl: 0.3, f: 3)
        }
        lf("fxL1", 4, -0.9, 72, 1.1...2.1)
        lf("fxL2", 5, 0.95, 70, 1.2...2.2)
        lf("fxL2", 4, -0.4, 64, 1.5...2.5)
        lf("fxL1", 5, 0.42, 66, 1.6...2.6)
        lf("fxL1", 4, -1.3, 56, 1.9...2.8)
        lf("fxL2", 5, 1.32, 54, 2.0...2.9)
        lf("fxL3", 40, -1.0, 38, 2.3...3.0, z: 1)
        lf("fxL3", 60, 1.0, 34, 2.5...3.2, z: 1)
        lf("fxL3", 80, -1.0, 28, 2.7...3.4, z: 1)
        for index in 0..<11 {
            let j = Double(index), side: Double = index % 2 == 1 ? 1 : -1
            let body = index < 5 ? "fxB1" : index < 8 ? "fxB2" : "fxB3"
            b.fruit(on: st, kit: .foxglove, body: body, at: h * (0.44 + 0.048 * j), side: side, out: 12 - 0.5 * j,
                    length: 37 - 1.7 * j, green: (2.55 + 0.06 * j)...(3.1 + 0.06 * j), ripe: (3.0 + 0.09 * j)...(3.5 + 0.09 * j))
        }
        b.fruit(on: st, kit: .foxglove, body: "fxBud", at: h * 0.965, side: -1, out: 5, length: 14, green: 2.9...3.5,
                ripe: 3.7...4.3)
        b.fruit(on: st, kit: .foxglove, body: "fxBud", at: h * 0.985, side: 1, out: 4, length: 12, green: 3.0...3.6,
                ripe: 3.8...4.4)
        b.leaf(on: st, "fxTip", at: .tip, side: 1, a0: 0, size: b.size("fxTip", length: 26), on: 2.3...3.1, n: 2, curl: 0,
               f: 4.5)
        return b
    }
}
