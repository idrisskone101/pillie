import Foundation

/// The plants, as tables of chains, heads and fruit. A new plant is a new recipe here.
enum PlantRecipe {
    static func body(_ species: PlantSpecies, parts: PlantParts) -> RigBody {
        switch species {
        case .daisy: daisy(parts: parts)
        case .tomato: tomato(parts: parts)
        }
    }

    static func daisy(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 7)
        let s0 = b.stem(lengths: [0, 26, 54, 150, 200], lean: -0.04, curve: 0.10, w0: 6.4, w1: 4.6, f: 1.45)
        b.head(on: s0, size: 1, bud: 2.2...3.0, opening: 3.12...3.95, tilt: 0.06)
        let s1 = b.stem(lengths: [0, 0, 0, 92, 150], lean: 0.40, curve: 0.22, w0: 5.4, w1: 4, f: 1.7, dx: 3)
        b.head(on: s1, size: 0.8, bud: 2.55...3.2, opening: 3.3...3.98, tilt: 0.2)
        let s2 = b.stem(lengths: [0, 0, 0, 64, 112], lean: -0.40, curve: -0.14, w0: 5.2, w1: 3.8, f: 1.85, dx: -3)
        b.head(on: s2, size: 0.72, bud: 2.75...3.3, opening: 3.4...4.0, tilt: -0.22)
        b.leaf(on: s0, .sprout, at: .tip, side: -1, a0: -0.80, size: 0.156, on: 0.3...1, off: 1.5...2.1)
        b.leaf(on: s0, .sprout, at: .tip, side: 1, a0: 0.80, size: 0.156, on: 0.4...1, off: 1.5...2.1)
        b.leaf(on: s0, .leafA, at: .distance(3), side: -1, a0: -1.02, size: 0.294, on: 1.05...2.0, z: -1)
        b.leaf(on: s0, .leafB, at: .distance(3), side: 1, a0: 0.84, size: 0.288, on: 1.15...2.0, z: -1)
        b.leaf(on: s0, .leafB, at: .distance(2), side: -1, a0: -1.34, size: 0.21, on: 1.7...2.7, z: -1)
        b.leaf(on: s0, .leafA, at: .distance(2), side: 1, a0: 1.30, size: 0.216, on: 1.8...2.8, z: -1)
        b.leaf(on: s0, .leafC, at: .distance(6), side: -1, a0: -0.42, size: 0.285, on: 1.4...2.3)
        b.leaf(on: s0, .leafC, at: .distance(6), side: 1, a0: 0.50, size: 0.264, on: 1.5...2.4)
        b.leaf(on: s0, .stemleaf, at: .distance(78), side: 1, a0: 0.62, size: 0.062, on: 2.5...3.2, n: 2, curl: 0.3)
        b.leaf(on: s0, .stemleaf, at: .distance(112), side: -1, a0: -0.58, size: 0.054, on: 2.8...3.5, n: 2, curl: 0.3)
        b.leaf(on: s1, .stemleaf, at: .distance(58), side: 1, a0: 0.6, size: 0.05, on: 3.0...3.6, n: 2, curl: 0.3)
        return b
    }

    static func tomato(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 10)
        let st = b.stem(lengths: [0, 24, 104, 172, 208], lean: 0.03, curve: -0.10, w0: 8.4, w1: 5, f: 1.25,
                        n: 7, kink: 0.16, hook: 0.6)
        b.leaf(on: st, .sprout, at: .tip, side: -1, a0: -0.8, size: 0.15, on: 0.3...1, off: 1.4...2.0)
        b.leaf(on: st, .sprout, at: .tip, side: 1, a0: 0.8, size: 0.15, on: 0.4...1, off: 1.4...2.0)
        b.compound(on: st, at: .distance(34), side: -1, a0: -1.12, length: 44, on: 1.2...2.0, z: -1, size: 1.05)
        b.compound(on: st, at: .distance(60), side: 1, a0: 1.05, length: 46, on: 1.4...2.2, z: -1, size: 1.08)
        b.compound(on: st, at: .distance(98), side: -1, a0: -0.98, length: 40, on: 1.9...2.8, z: -1)
        b.compound(on: st, at: .distance(130), side: 1, a0: 0.95, length: 38, on: 2.3...3.1, z: -1, size: 0.95)
        b.compound(on: st, at: .distance(164), side: -1, a0: -0.85, length: 32, on: 2.8...3.5, z: 1, size: 0.85)
        b.compound(on: st, at: .tip, side: 1, a0: 0.14, length: 34, on: 1.6...2.5, z: 1, size: 0.9)
        b.leaf(on: st, .tflower, at: .distance(186), side: -1, a0: -0.75, size: 0.058, on: 2.4...3.0, off: 3.6...4.0, n: 2, curl: 0.2)
        b.leaf(on: st, .tflower, at: .distance(196), side: 1, a0: 0.62, size: 0.052, on: 2.6...3.1, n: 2, curl: 0.2)
        b.fruit(on: st, at: 84, side: 1, out: 42, size: 0.48, green: 2.5...3.3, ripe: 3.3...3.85)
        b.fruit(on: st, at: 116, side: -1, out: 40, size: 0.52, green: 2.7...3.4, ripe: 3.4...3.92)
        b.fruit(on: st, at: 148, side: 1, out: 30, size: 0.4, green: 2.9...3.6, ripe: 3.55...4.0)
        return b
    }
}

/// A plant under construction, then the plant: its chains in parent-before-child order, heads and fruit.
struct RigBody {
    let parts: PlantParts
    private(set) var chains: [RigChain] = []
    private(set) var heads: [RigHead] = []
    private(set) var fruits: [RigFruit] = []
    private var random: RigRandom

    init(parts: PlantParts, seed: Int64) {
        self.parts = parts
        random = RigRandom(seed: seed)
    }

    @discardableResult
    mutating func stem(lengths: [Double], lean: Double, curve: Double, w0: Double, w1: Double, f: Double,
                       dx: Double = 0, n: Int = 6, kink: Double = 0.07, hook: Double? = nil) -> RigChain {
        let spec = RigChain.Stem(lengths: lengths, lean: lean, curve: curve, hook: hook, kink: kink, dx: dx)
        return add(RigChain(kind: .stem(spec), id: chains.count, parent: nil, n: n, frequency: f, zeta: 0.2,
                            lim: 0.55, w0: w0, w1: w1))
    }

    @discardableResult
    mutating func leaf(on parent: RigChain, _ part: PartName, at anchor: RigChain.Anchor, side: Double, a0: Double,
                       size: Double, on: ClosedRange<Double>, off: ClosedRange<Double>? = nil, z: Double = 1,
                       n: Int = 3, curl: Double = 0.16, f: Double = 3.3) -> RigChain {
        let shape = parts[part]
        let spec = RigChain.Leaf(part: part, partLength: shape.length, partHalf: shape.half, anchor: anchor, side: side,
                                 a0: a0, size: size, on: on, off: off, curl: curl)
        // The prototype draws an unused leaf phase here; skipping it would reshuffle every petal after it.
        _ = random.next()
        return add(RigChain(kind: .leaf(spec), id: chains.count, parent: parent, n: n, frequency: f, zeta: 0.24,
                            lim: 1.7, z: z))
    }

    /// A tomato leaf: a thin stalk carrying five leaflets, each on its own spring.
    @discardableResult
    mutating func compound(on stem: RigChain, at anchor: RigChain.Anchor, side: Double, a0: Double, length: Double,
                           on: ClosedRange<Double>, z: Double, size: Double = 1) -> RigChain {
        let spec = RigChain.Rachis(length: length, anchor: anchor, side: side, a0: a0, on: on)
        let rachis = add(RigChain(kind: .rachis(spec), id: chains.count, parent: stem, n: 3, frequency: 2.2,
                                  zeta: 0.22, lim: 1.6, w0: 3.1, w1: 2.1, z: z))
        let leaflets: [(PartName, Double, Double, Double, Double)] = [
            (.tl2, 0.42, -1, -1.15, 0.060), (.tl4, 0.42, 1, 1.1, 0.074), (.tl3, 0.74, -1, -0.95, 0.052),
            (.tl2, 0.74, 1, 0.98, 0.056), (.tl1, 1, side, 0.05 * side, 0.066),
        ]
        for (part, frac, leafSide, leafA0, leafSize) in leaflets {
            leaf(on: rachis, part, at: .fraction(frac), side: leafSide, a0: leafA0, size: leafSize * size,
                 on: (on.lowerBound + 0.15 * frac)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.1, f: 3.4)
        }
        return rachis
    }

    mutating func head(on stem: RigChain, size: Double, bud: ClosedRange<Double>, opening: ClosedRange<Double>,
                       tilt: Double) {
        let count = 15
        let kinds: [PartName] = [.petalA, .petalB, .petalA, .petalC, .petalD, .petalA, .petalB]
        var petals: [RigHead.Petal] = []
        for k in 0..<count {
            var phi = Double(k) / Double(count) * rigTau + (random.next() - 0.5) * 0.16
            if phi > Double.pi { phi -= rigTau }
            let flip: Double = random.next() < 0.5 ? -1 : 1
            let len = 0.9 + random.next() * 0.2
            let wd = 0.88 + random.next() * 0.24
            let st = random.next()
            let dropAt = 2.05 + random.next() * 0.9
            petals.append(RigHead.Petal(phi: phi, part: kinds[k % kinds.count], flip: flip, front: k % 2 == 1,
                                        len: len, wd: wd, st: st, dropAt: dropAt))
        }
        let sepals = [-1.05, -0.62, -0.2, 0.2, 0.62, 1.05].enumerated().map { i, a in
            RigHead.Sepal(a: a, part: i % 2 == 1 ? .sepalA : .sepalB, out: (a < 0 ? -1 : 1) * (1.9 + random.next() * 0.7))
        }
        heads.append(RigHead(chain: stem, size: size, bud: bud, opening: opening, tilt: tilt, petals: petals,
                             sepals: sepals))
    }

    mutating func fruit(on stem: RigChain, at distance: Double, side: Double, out: Double, size: Double,
                        green: ClosedRange<Double>, ripe: ClosedRange<Double>) {
        let spec = RigChain.Branch(distance: distance, side: side, out: out, green: green)
        let branch = add(RigChain(kind: .branch(spec), id: chains.count, parent: stem, n: 2, frequency: 2.4,
                                  zeta: 0.22, lim: 1.4, soft: 0.6, w0: 3, w1: 2.5))
        fruits.append(RigFruit(branch: branch, size: size, ripening: ripe))
    }

    private mutating func add(_ chain: RigChain) -> RigChain {
        chain.parent?.children.append(chain)
        chains.append(chain)
        return chain
    }
}
