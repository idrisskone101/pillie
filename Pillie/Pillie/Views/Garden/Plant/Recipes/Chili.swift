import Foundation

extension FruitKit {
    static let chili = FruitKit(
        body: "chBody", cap: "chCap", capWidth: 1.28, capK: 0.6, isBall: false,
        unripe: UnripeColor(id: "ch", lo: .init(r: 92, g: 138, b: 28), hi: .init(r: 212, g: 226, b: 150), mid: .init(r: 226, g: 150, b: 40))
    )
}

extension PlantRecipe {
    @Sendable
    static func chili(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 34, start: .seeds, sprout: .narrow, habit: .soft)
        let st = b.stem(lengths: [0, 24, 92, 156, 192], lean: -0.04, curve: 0.12, w0: 7.2, w1: 4.4, f: 1.3, n: 7, kink: 0.14)
        let b1 = b.stem(lengths: [0, 0, 10, 58, 88], lean: 0.7, curve: -0.25, w0: 4.6, w1: 3.4, f: 1.8, n: 5, kb: 5e7, on: st, at: 70)
        let b2 = b.stem(lengths: [0, 0, 0, 44, 70], lean: -0.72, curve: 0.3, w0: 4.2, w1: 3.2, f: 1.9, n: 5, kb: 5e7, on: st, at: 104)
        b.sprouts(on: st, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ at: RigChain.Anchor, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1, a0: Double? = nil) {
            b.leaf(on: s, part, at: at, side: side, a0: a0 ?? side * 1.02, size: b.size(part, length: len), on: on, z: z,
                   curl: 0.3, f: 3)
        }
        lf(st, "chL1", .distance(30), -1, 46, 1.1...2.0, z: -1)
        lf(st, "chL2", .distance(50), 1, 48, 1.3...2.2, z: -1)
        lf(st, "chL3", .distance(84), -1, 44, 1.7...2.6, z: -1)
        lf(st, "chL2", .distance(122), 1, 42, 2.1...3.0)
        lf(st, "chL1", .distance(150), -1, 38, 2.5...3.3)
        lf(st, "chL4", .distance(174), 1, 30, 2.8...3.5)
        lf(st, "chL4", .tip, -1, 26, 1.6...2.5, a0: -0.3)
        lf(b1, "chL3", .distance(26), 1, 38, 2.5...3.2)
        lf(b1, "chL1", .distance(50), -1, 34, 2.8...3.4)
        lf(b1, "chL4", .tip, 1, 26, 2.9...3.5, a0: 0.2)
        lf(b2, "chL2", .distance(22), -1, 34, 2.7...3.3)
        lf(b2, "chL4", .tip, -1, 24, 3.0...3.6, a0: -0.2)
        b.leaf(on: st, "chFlower", at: .distance(164), side: 1, a0: 0.9, size: b.size("chFlower", length: 14), on: 2.4...3.0,
               off: 3.5...3.9, n: 2, curl: 0.2)
        b.leaf(on: b1, "chFlower", at: .distance(70), side: -1, a0: -0.8, size: b.size("chFlower", length: 13), on: 2.7...3.2,
               n: 2, curl: 0.2)
        func fr(_ s: RigChain, _ d: Double, _ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>,
                _ ripe: ClosedRange<Double>) {
            b.fruit(on: s, kit: .chili, at: d, side: side, out: out, length: length, green: green, ripe: ripe)
        }
        fr(st, 96, 1, 14, 46, 2.5...3.3, 3.3...3.85)
        fr(st, 134, -1, 13, 42, 2.7...3.4, 3.4...3.92)
        fr(b1, 40, 1, 12, 38, 2.9...3.6, 3.55...4.0)
        fr(b2, 36, -1, 11, 34, 3.0...3.65, 3.6...4.05)
        fr(st, 74, -1, 13, 42, 2.6...3.3, 3.35...3.9)
        fr(st, 116, 1, 12, 40, 2.8...3.45, 3.45...3.95)
        fr(st, 158, 1, 11, 34, 3.05...3.65, 3.65...4.03)
        fr(b1, 64, -1, 11, 34, 3.0...3.6, 3.6...4.02)
        fr(b2, 56, 1, 10, 30, 3.1...3.7, 3.7...4.05)
        return b
    }
}
