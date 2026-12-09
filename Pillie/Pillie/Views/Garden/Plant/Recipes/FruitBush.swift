import Foundation

extension PlantRecipe {
    /// A fruit on a branching bush. The prototype grows eggplant and bell pepper from the same shape.
    struct FruitBush {
        /// Which stalk it hangs from (0 is the main stem), how far up as a share of the height, and its first green and ripe days.
        struct Fruit {
            var stalk: Int
            var at: Double
            var side: Double
            var out: Double
            var length: Double
            var green: Double
            var ripe: Double
        }

        var prefix: String
        var height: Double
        var lean: Double
        var leaf: Double
        var flower: Double
        var colors: TubeColors
        var kit: FruitKit
        var fruit: [Fruit]
    }

    static func fruitBush(parts: PlantParts, seed: Int64, _ o: FruitBush) -> RigBody {
        var b = RigBody(parts: parts, seed: seed, start: .seeds, sprout: .narrow, habit: .soft)
        let h = o.height, k = o.leaf, g = o.colors
        func part(_ n: Int) -> String { o.prefix + "L" + String(n) }
        let st = b.stem(lengths: [0, 24, h * 0.48, h * 0.82, h], lean: o.lean, curve: -o.lean * 3, w0: 7.4, w1: 4.6, f: 1.3,
                        n: 7, kink: 0.12, colors: g)
        let b1 = b.stem(lengths: [0, 0, 10, h * 0.3, h * 0.46], lean: 0.72, curve: -0.26, w0: 4.8, w1: 3.6, f: 1.8, n: 5,
                        kb: 5e7, colors: g, on: st, at: h * 0.36)
        let b2 = b.stem(lengths: [0, 0, 0, h * 0.23, h * 0.37], lean: -0.74, curve: 0.3, w0: 4.4, w1: 3.4, f: 1.9, n: 5,
                        kb: 5e7, colors: g, on: st, at: h * 0.54)
        b.sprouts(on: st, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ at: RigChain.Anchor, _ side: Double, _ len: Double,
                _ on: ClosedRange<Double>, z: Double = 1, a0: Double? = nil) {
            b.leaf(on: s, part, at: at, side: side, a0: a0 ?? side * 1.02, size: b.size(part, length: len), on: on, z: z,
                   curl: 0.3, f: 3)
        }
        lf(st, part(1), .distance(h * 0.16), -1, k, 1.1...2.0, z: -1)
        lf(st, part(2), .distance(h * 0.27), 1, k * 1.04, 1.3...2.2, z: -1)
        lf(st, part(3), .distance(h * 0.44), -1, k * 0.96, 1.7...2.6, z: -1)
        lf(st, part(2), .distance(h * 0.63), 1, k * 0.9, 2.1...3.0)
        lf(st, part(1), .distance(h * 0.78), -1, k * 0.82, 2.5...3.3)
        lf(st, part(4), .distance(h * 0.9), 1, k * 0.62, 2.8...3.5)
        lf(st, part(4), .tip, -1, k * 0.55, 1.6...2.5, a0: -0.3)
        lf(b1, part(3), .distance(h * 0.14), 1, k * 0.8, 2.5...3.2)
        lf(b1, part(1), .distance(h * 0.27), -1, k * 0.72, 2.8...3.4)
        lf(b1, part(4), .tip, 1, k * 0.55, 2.9...3.5, a0: 0.2)
        lf(b2, part(2), .distance(h * 0.12), -1, k * 0.74, 2.7...3.3)
        lf(b2, part(4), .tip, -1, k * 0.5, 3.0...3.6, a0: -0.2)
        let flower = o.prefix + "Flower", bud = o.prefix + "Bud"
        b.leaf(on: st, flower, at: .distance(h * 0.85), side: 1, a0: 0.9, size: b.size(flower, length: o.flower), on: 2.4...3.0,
               off: 3.5...3.9, n: 2, curl: 0.2)
        b.leaf(on: b1, flower, at: .distance(h * 0.36), side: -1, a0: -0.8, size: b.size(flower, length: o.flower * 0.92),
               on: 2.7...3.2, n: 2, curl: 0.2)
        b.leaf(on: b2, bud, at: .distance(h * 0.3), side: 1, a0: 0.8, size: b.size(bud, length: o.flower * 0.72), on: 2.9...3.5,
               n: 2, curl: 0.1)
        let stalks = [st, b1, b2]
        for f in o.fruit {
            b.fruit(on: stalks[f.stalk], kit: o.kit, at: h * f.at, side: f.side, out: f.out, length: f.length,
                    green: f.green...(f.green + 0.7), ripe: f.ripe...(f.ripe + 0.55))
        }
        return b
    }
}
