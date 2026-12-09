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
        var b = RigBody(parts: parts, seed: 7, start: .seeds, habit: .soft)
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

    static func tomato(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 10, start: .seeds, habit: .soft)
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

/// A plant under construction, then the plant: its chains in parent-before-child order, heads and fruit.
///
/// The builder draws from the prototype's seeded generator in the prototype's order, so the same recipe
/// always grows the same plant, petal for petal.
struct RigBody {
    let parts: PlantParts
    let start: PlantStart
    let sprout: PlantSprout
    let habit: PlantHabit
    var root: RigRoot?
    var cane: RigCane?
    private(set) var chains: [RigChain] = []
    private(set) var heads: [RigHead] = []
    private(set) var fruits: [RigFruit] = []
    /// Part names a recipe asked for that the parts file does not have.
    private(set) var missing: [String] = []
    private(set) var random: RigRandom

    init(parts: PlantParts, seed: Int64, start: PlantStart, sprout: PlantSprout = .round, habit: PlantHabit) {
        self.parts = parts
        self.start = start
        self.sprout = sprout
        self.habit = habit
        random = RigRandom(seed: seed)
    }

    mutating func part(_ name: String) -> PlantPart {
        if let part = try? parts.part(named: name) { return part }
        missing.append(name)
        return PlantPart(id: -1, name: name, length: 1, minX: -1, minY: -1, maxX: 1, maxY: 0)
    }

    /// The size that draws `part` at `length` points.
    mutating func size(_ name: String, length: Double) -> Double { length / part(name).length }

    @discardableResult
    mutating func stem(lengths: [Double], lean: Double, curve: Double, w0: Double, w1: Double, f: Double,
                       dx: Double = 0, n: Int = 6, kink: Double = 0.07, hook: Double? = nil, arch: Double = 0,
                       lim: Double = 0.55, kb: Double = 2.5e7, colors: TubeColors = .green,
                       on parent: RigChain? = nil, at: Double = 0) -> RigChain {
        let spec = RigChain.Stem(lengths: lengths, lean: lean, curve: curve, hook: hook, kink: kink, dx: dx, arch: arch, at: at)
        return add(RigChain(kind: .stem(spec), id: chains.count, parent: parent,
                            spring: .init(n: n, f: f, lim: lim, kb: kb), w0: w0, w1: w1, colors: colors))
    }

    @discardableResult
    mutating func leaf(on parent: RigChain, _ name: String, at anchor: RigChain.Anchor, side: Double, a0: Double,
                       size: Double, on: ClosedRange<Double>, off: ClosedRange<Double>? = nil, z: Double = 1,
                       n: Int = 3, curl: Double = 0.16, f: Double = 3.3, flip: Double? = nil,
                       flop: RigChain.Flop? = nil) -> RigChain {
        let spec = RigChain.Leaf(part: part(name), anchor: anchor, side: side, a0: a0, size: size, on: on, off: off,
                                 curl: curl, flip: flip ?? side, flop: flop)
        // The prototype draws an unused leaf phase here; skipping it would reshuffle every petal after it.
        _ = random.next()
        return add(RigChain(kind: .leaf(spec), id: chains.count, parent: parent,
                            spring: .init(n: n, f: f, zeta: 0.24, lim: 1.7), z: z))
    }

    /// A leaf made of leaflets: a thin stalk carrying each one on its own spring.
    @discardableResult
    mutating func compound(on stem: RigChain, at anchor: RigChain.Anchor, side: Double, a0: Double, length: Double,
                           on: ClosedRange<Double>, z: Double = 1, size: Double = 1, kit: [Leaflet] = Leaflet.tomato,
                           w0: Double = 3.1, w1: Double = 2.1, f: Double = 2.2, colors: TubeColors = .green) -> RigChain {
        let spec = RigChain.Rachis(length: length, anchor: anchor, side: side, a0: a0, on: on)
        let rachis = add(RigChain(kind: .rachis(spec), id: chains.count, parent: stem,
                                  spring: .init(n: 3, f: f, zeta: 0.22, lim: 1.6), w0: w0, w1: w1, z: z, colors: colors))
        for leaflet in kit {
            let ends = leaflet.side == 0
            leaf(on: rachis, leaflet.part, at: .fraction(leaflet.frac), side: ends ? side : leaflet.side,
                 a0: ends ? leaflet.a0 * side : leaflet.a0, size: self.size(leaflet.part, length: leaflet.length) * size,
                 on: (on.lowerBound + 0.15 * leaflet.frac)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.1, f: 3.4)
        }
        return rachis
    }

    mutating func head(on stem: RigChain, kit: HeadKit = .daisy, size: Double, bud: ClosedRange<Double>,
                       opening: ClosedRange<Double>, tilt: Double) {
        var petals: [RigHead.Petal] = []
        for k in 0..<kit.count {
            let jitter = (random.next() - 0.5) * 0.16
            var phi: Double, front = k % 2 == 1
            if let placed = kit.placed?[k] {
                phi = placed.phi + jitter * 0.4
                front = placed.front
            } else {
                phi = Double(k) / Double(kit.count) * rigTau + jitter
                if phi > Double.pi { phi -= rigTau }
            }
            let coin: Double = random.next() < 0.5 ? -1 : 1
            let len = 0.9 + random.next() * 0.2
            let wd = (0.88 + random.next() * 0.24) * (kit.placed?[k].width ?? 1)
            let st = random.next()
            let dropAt = 2.05 + random.next() * 0.9 + kit.keep
            petals.append(RigHead.Petal(phi: phi, part: part(kit.petals[k % kit.petals.count]),
                                        flip: kit.placed?[k].flip ?? coin, front: front, len: len, wd: wd, st: st,
                                        dropAt: dropAt))
        }
        var sepals: [RigHead.Sepal] = []
        for (i, a) in kit.sepalAngles.enumerated() {
            let draw = random.next()
            sepals.append(RigHead.Sepal(a: a, part: part(kit.sepals[i % kit.sepals.count]),
                                        out: kit.sepalsStay ? a : (a < 0 ? -1 : 1) * (1.9 + draw * 0.7)))
        }
        stem.head = heads.count
        heads.append(RigHead(chain: stem, kit: kit, size: size, bud: bud, opening: opening, tilt: tilt, petals: petals,
                             sepals: sepals, centre: kit.centre.map { part($0) }, pod: kit.pod.map { part($0) }))
    }

    /// A fruit on its own short stalk. Give `size`, or `length` in points for a body that is not a ball.
    mutating func fruit(on stem: RigChain, kit: FruitKit = .tomato, body: String? = nil, at distance: Double, side: Double,
                        out: Double, size: Double = 0, length: Double? = nil, green: ClosedRange<Double>,
                        ripe: ClosedRange<Double>, a0: Double? = nil, a1: Double? = nil) {
        let spec = RigChain.Branch(distance: distance, side: side, out: out, green: green, a0: a0 ?? kit.a0, a1: a1 ?? kit.a1)
        let branch = add(RigChain(kind: .branch(spec), id: chains.count, parent: stem,
                                  spring: .init(n: 2, f: 2.4, zeta: 0.22, lim: 1.4, soft: 0.6), w0: kit.w0, w1: kit.w1,
                                  colors: stem.colors))
        let bodyPart = part(body ?? kit.body)
        branch.fruit = fruits.count
        fruits.append(RigFruit(branch: branch, kit: kit, body: bodyPart, cap: kit.cap.map { part($0) },
                               bodyScale: length.map { $0 / bodyPart.length } ?? size * 0.27, ripening: ripe))
    }

    /// The plant's first leaves, which go as the true leaves come.
    mutating func sprouts(on stem: RigChain, off: ClosedRange<Double>) {
        switch sprout {
        case .none:
            return
        case .shoot(let name, let length):
            leaf(on: stem, name, at: .distance(1), side: 1, a0: 0, size: size(name, length: length), on: 0.3...1, off: off,
                 n: 2, curl: 0, f: 4.5)
        case .pair(let left, let right, let angle, let fixed, let length):
            for side in [-1.0, 1.0] {
                let name = side < 0 ? left : right
                leaf(on: stem, name, at: .tip, side: side, a0: side * angle, size: fixed ?? size(name, length: length ?? 0),
                     on: (side < 0 ? 0.3 : 0.4)...1, off: off)
            }
        }
    }

    /// The oldest leaves yellow and fall first, so every lasting leaf gets an age and the dryness it drops at.
    mutating func finish() {
        var lasting: [(chain: RigChain, on: Double)] = []
        for c in chains {
            if case .leaf(let l) = c.kind, l.off == nil { lasting.append((c, l.on.lowerBound)) }
        }
        var lo = 9.0, hi = 0.0
        for leaf in lasting {
            lo = min(lo, leaf.on)
            hi = max(hi, leaf.on)
        }
        for leaf in lasting {
            let age = hi > lo ? 1 - (leaf.on - lo) / (hi - lo) : 0
            leaf.chain.age = age
            leaf.chain.dropAt = habit.dropBase - age * habit.dropSpan + (hash01(leaf.chain.seed * 1.3) - 0.5) * 0.2
        }
    }

    private mutating func add(_ chain: RigChain) -> RigChain {
        chain.parent?.children.append(chain)
        chains.append(chain)
        return chain
    }
}
