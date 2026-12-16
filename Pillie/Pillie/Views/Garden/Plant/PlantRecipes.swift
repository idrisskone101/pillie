import Foundation

/// How each plant is built. A plant is one file in `Recipes/`, and its batch's table names it.
enum PlantRecipe {
    typealias Build = (PlantParts) -> RigBody

    /// Every plant the rig can draw. Each batch keeps its own table in its own file, so two batches
    /// can be written at the same time without touching the same lines.
    static let all: [PlantKind: Build] = [firstBatch, secondBatch, thirdBatch].reduce(into: [:]) { all, batch in
        all.merge(batch) { first, _ in first }
    }

    /// The plants the rig can draw, in the plant table's order.
    static let drawn = PlantKind.allCases.filter { all[$0] != nil }

    /// The plant table has this plant, and no batch has drawn it yet.
    struct NotDrawn: Error, Equatable {
        let kind: PlantKind
    }
}

/// A plant under construction, then the plant: its chains in parent-before-child order, heads and fruit.
///
/// The builder draws from the prototype's seeded generator in the prototype's order, so the same recipe
/// always grows the same plant, petal for petal.
struct RigBody {
    let parts: PlantParts
    let start: RigStart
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

    init(parts: PlantParts, seed: Int64, start: RigStart, sprout: PlantSprout = .round, habit: PlantHabit) {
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
                            spring: .init(n: n, f: f, lim: lim, kb: kb), tube: .init(w0: w0, w1: w1, colors: colors)))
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
                            spring: .init(n: n, f: f, zeta: 0.6, lim: 1.7), z: z))
    }

    /// A thin bare stalk off a stem, for a leaf of leaflets or a flower held out on its own.
    @discardableResult
    mutating func rachis(on stem: RigChain, at anchor: RigChain.Anchor, side: Double, a0: Double, length: Double,
                         on: ClosedRange<Double>, z: Double = 1, w0: Double = 3.1, w1: Double = 2.1, f: Double = 2.2,
                         colors: TubeColors = .green) -> RigChain {
        let spec = RigChain.Rachis(length: length, anchor: anchor, side: side, a0: a0, on: on)
        return add(RigChain(kind: .rachis(spec), id: chains.count, parent: stem,
                            spring: .init(n: 3, f: f, zeta: 0.55, lim: 1.6), tube: .init(w0: w0, w1: w1, colors: colors), z: z))
    }

    /// A leaf made of leaflets: a thin stalk carrying each one on its own spring.
    @discardableResult
    mutating func compound(on stem: RigChain, at anchor: RigChain.Anchor, side: Double, a0: Double, length: Double,
                           on: ClosedRange<Double>, z: Double = 1, size: Double = 1, kit: [Leaflet] = Leaflet.tomato,
                           w0: Double = 3.1, w1: Double = 2.1, f: Double = 2.2, colors: TubeColors = .green) -> RigChain {
        let rachis = rachis(on: stem, at: anchor, side: side, a0: a0, length: length, on: on, z: z, w0: w0, w1: w1, f: f,
                            colors: colors)
        for leaflet in kit {
            let ends = leaflet.side == 0
            leaf(on: rachis, leaflet.part, at: .fraction(leaflet.frac), side: ends ? side : leaflet.side,
                 a0: ends ? leaflet.a0 * side : leaflet.a0, size: self.size(leaflet.part, length: leaflet.length) * size,
                 on: (on.lowerBound + 0.15 * leaflet.frac)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.1, f: 3.4)
        }
        return rachis
    }

    /// A leaf each side of a stalk at the same height, the right one a moment later.
    mutating func pair(on stem: RigChain, at distance: Double, _ left: String, _ right: String, length: Double,
                       on: ClosedRange<Double>, angle: Double, curl: Double, z: Double = 1) {
        for side in [-1.0, 1.0] {
            let name = side < 0 ? left : right
            leaf(on: stem, name, at: .distance(distance), side: side, a0: side * angle, size: size(name, length: length),
                 on: (on.lowerBound + (side > 0 ? 0.08 : 0))...on.upperBound, z: z, curl: curl, f: 3)
        }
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
        let parts = RigHead.Parts(petals: petals, sepals: sepals, centre: kit.centre.map { part($0) },
                                  pod: kit.pod.map { part($0) })
        heads.append(RigHead(chain: stem, kit: kit, size: size, bud: bud, opening: opening, tilt: tilt, parts: parts))
    }

    /// A fruit on its own short stalk. Give `size`, or `length` in points for a body that is not a ball.
    mutating func fruit(on stem: RigChain, kit: FruitKit = .tomato, body: String? = nil, at distance: Double, side: Double,
                        out: Double, size: Double = 0, length: Double? = nil, green: ClosedRange<Double>,
                        ripe: ClosedRange<Double>, a0: Double? = nil, a1: Double? = nil) {
        let spec = RigChain.Branch(distance: distance, side: side, out: out, green: green, a0: a0 ?? kit.a0, a1: a1 ?? kit.a1)
        let branch = add(RigChain(kind: .branch(spec), id: chains.count, parent: stem,
                                  spring: .init(n: 2, f: 2.4, zeta: 0.55, lim: 1.4, soft: 0.6),
                                  tube: .init(w0: kit.w0, w1: kit.w1, colors: stem.colors)))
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
