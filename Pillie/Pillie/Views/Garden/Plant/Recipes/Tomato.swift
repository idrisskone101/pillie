import Foundation

extension PlantRecipe {
    @Sendable
    static func tomato(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 10, start: .seeds, sprout: .narrow, habit: .soft)
        let st = b.stem(lengths: [0, 24, 104, 172, 208], lean: 0.03, curve: -0.10, w0: 8.4, w1: 5, f: 1.25,
                        n: 7, kink: 0.16, hook: 0.6)
        b.leaf(on: st, "sprout", at: .tip, side: -1, a0: -0.8, size: 0.15, on: 0.3...1, off: 1.4...2.0)
        b.leaf(on: st, "sprout", at: .tip, side: 1, a0: 0.8, size: 0.15, on: 0.4...1, off: 1.4...2.0)
        b.compound(on: st, at: .distance(34), side: -1, a0: -1.12, length: 44, on: 1.2...2.0, z: -1, size: 1.05)
        b.compound(on: st, at: .distance(60), side: 1, a0: 1.05, length: 46, on: 1.4...2.2, z: -1, size: 1.08)
        b.compound(on: st, at: .distance(98), side: -1, a0: -0.98, length: 40, on: 1.9...2.8, z: -1)
        b.compound(on: st, at: .distance(130), side: 1, a0: 0.95, length: 38, on: 2.3...3.1, z: -1, size: 0.95)
        b.compound(on: st, at: .distance(164), side: -1, a0: -0.85, length: 32, on: 2.8...3.5, z: 1, size: 0.85)
        b.compound(on: st, at: .tip, side: 1, a0: 0.14, length: 34, on: 1.6...2.5, z: 1, size: 0.9)
        b.leaf(on: st, "tflower", at: .distance(186), side: -1, a0: -0.75, size: 0.058, on: 2.4...3.0, off: 3.6...4.0, n: 2, curl: 0.2)
        b.leaf(on: st, "tflower", at: .distance(196), side: 1, a0: 0.62, size: 0.052, on: 2.6...3.1, n: 2, curl: 0.2)
        b.fruit(on: st, at: 84, side: 1, out: 42, size: 0.48, green: 2.5...3.3, ripe: 3.3...3.85)
        b.fruit(on: st, at: 116, side: -1, out: 40, size: 0.52, green: 2.7...3.4, ripe: 3.4...3.92)
        b.fruit(on: st, at: 148, side: 1, out: 30, size: 0.4, green: 2.9...3.6, ripe: 3.55...4.0)
        b.fruit(on: st, at: 66, side: -1, out: 36, size: 0.46, green: 2.6...3.3, ripe: 3.35...3.9)
        b.fruit(on: st, at: 102, side: 1, out: 26, size: 0.4, green: 2.8...3.45, ripe: 3.45...3.95)
        b.fruit(on: st, at: 136, side: -1, out: 28, size: 0.42, green: 2.95...3.6, ripe: 3.6...4.0)
        b.fruit(on: st, at: 172, side: 1, out: 22, size: 0.33, green: 3.1...3.7, ripe: 3.7...4.05)
        return b
    }
}
