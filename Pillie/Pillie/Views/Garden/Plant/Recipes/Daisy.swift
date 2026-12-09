import Foundation

extension PlantRecipe {
    @Sendable
    static func daisy(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 7, start: .seeds, sprout: .tiny, habit: .soft)
        let s0 = b.stem(lengths: [0, 26, 54, 150, 200], lean: -0.04, curve: 0.10, w0: 6.4, w1: 4.6, f: 1.45)
        b.head(on: s0, size: 1, bud: 2.2...3.0, opening: 3.12...3.95, tilt: 0.06)
        let s1 = b.stem(lengths: [0, 0, 0, 92, 150], lean: 0.40, curve: 0.22, w0: 5.4, w1: 4, f: 1.7, dx: 3)
        b.head(on: s1, size: 0.8, bud: 2.55...3.2, opening: 3.3...3.98, tilt: 0.2)
        let s2 = b.stem(lengths: [0, 0, 0, 64, 112], lean: -0.40, curve: -0.14, w0: 5.2, w1: 3.8, f: 1.85, dx: -3)
        b.head(on: s2, size: 0.72, bud: 2.75...3.3, opening: 3.4...4.0, tilt: -0.22)
        b.leaf(on: s0, "sprout", at: .tip, side: -1, a0: -0.80, size: 0.156, on: 0.3...1, off: 1.5...2.1)
        b.leaf(on: s0, "sprout", at: .tip, side: 1, a0: 0.80, size: 0.156, on: 0.4...1, off: 1.5...2.1)
        b.leaf(on: s0, "leafA", at: .distance(3), side: -1, a0: -1.02, size: 0.294, on: 1.05...2.0, z: -1)
        b.leaf(on: s0, "leafB", at: .distance(3), side: 1, a0: 0.84, size: 0.288, on: 1.15...2.0, z: -1)
        b.leaf(on: s0, "leafB", at: .distance(2), side: -1, a0: -1.34, size: 0.21, on: 1.7...2.7, z: -1)
        b.leaf(on: s0, "leafA", at: .distance(2), side: 1, a0: 1.30, size: 0.216, on: 1.8...2.8, z: -1)
        b.leaf(on: s0, "leafC", at: .distance(6), side: -1, a0: -0.42, size: 0.285, on: 1.4...2.3)
        b.leaf(on: s0, "leafC", at: .distance(6), side: 1, a0: 0.50, size: 0.264, on: 1.5...2.4)
        b.leaf(on: s0, "stemleaf", at: .distance(78), side: 1, a0: 0.62, size: 0.062, on: 2.5...3.2, n: 2, curl: 0.3)
        b.leaf(on: s0, "stemleaf", at: .distance(112), side: -1, a0: -0.58, size: 0.054, on: 2.8...3.5, n: 2, curl: 0.3)
        b.leaf(on: s1, "stemleaf", at: .distance(58), side: 1, a0: 0.6, size: 0.05, on: 3.0...3.6, n: 2, curl: 0.3)
        return b
    }
}
