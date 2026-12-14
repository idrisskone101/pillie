import Foundation

// MARK: Finger

extension PlantRig {
    /// Something solid is in the way: bend the joints so this point moves out of it.
    private func shove(_ c: RigChain, _ d: Double, _ nx: Double, _ ny: Double, _ pen: Double, _ k0: Double) {
        let p = pointAt(c, d), n = min(c.n, rigIndex(d / c.seg, upper: c.n) + 1)
        var k = k0
        // A stalk hardly gives near the soil.
        if c.isStem { k *= clamp(d / 70, 0.12, 1) }
        let cap = c.isStem ? 0.02 : 0.05, maxP = c.isStem ? 0.3 : 1.1
        for i in 0..<n {
            let rx = p.x - c.px[i], ry = p.y - c.py[i], rr = rx * rx + ry * ry + (c.isStem ? 900 : 120)
            let dev = c.th[i] - c.rest[i]
            var dth = clamp((rx * ny - ry * nx) * pen / rr * k / Double(n) * 1.6, -cap, cap)
            // Past a point the stalk slips round the finger.
            if dth * dev > 0 { dth *= max(0, 1 - abs(dev) / maxP) }
            c.th[i] += dth
            c.om[i] += dth * (c.isStem ? 3 : 10)
        }
        if let parent = c.parent, k > 0.1 { shove(parent, c.at, nx, ny, pen, k * 0.3) }
    }

    /// The spot closest to a finger that lands on the plant, reached as `push` reaches it. Brushing when it landed in the air.
    func grab(_ finger: RigFinger) -> RigHold {
        let fr = finger.radius, f = finger.position
        var best: RigGrip?, bd = Double.infinity
        func consider(_ c: RigChain, _ d: Double, _ at: Vec2, _ reach: Double, slide: ClosedRange<Double>?) {
            let dist = hypot(at.x - f.x, at.y - f.y)
            guard dist < reach, dist < bd else { return }
            let p = pointAt(c, d)
            bd = dist
            best = RigGrip(chain: c.id, distance: d, slide: slide, offset: Vec2(x: p.x, y: p.y) - f, finger: f)
        }
        for c in chains where c.vis {
            let rad: Double
            if case .leaf(let l) = c.kind { rad = fr + l.part.half * c.sc * 0.38 } else { rad = fr + c.w0 * 0.5 }
            let shown = c.shown
            for k in stride(from: 1, through: c.n * 2, by: 1) {
                let d = Double(k) * c.seg * 0.5
                if d > shown { break }
                let p = pointAt(c, d)
                consider(c, d, Vec2(x: p.x, y: p.y), rad, slide: 0...shown)
            }
        }
        for h in heads where h.vis {
            consider(h.chain, h.chain.len, Vec2(x: h.x, y: h.y), fr + h.catchRadius * 0.45, slide: nil)
        }
        for f in fruits where f.vis { consider(f.branch, f.branch.len, Vec2(x: f.cx, y: f.cy), fr + f.hr, slide: nil) }
        return best.map(RigHold.holding) ?? .brushing
    }

    /// The finger holds the plant, or is close enough to brush it.
    func feels(_ finger: RigFinger) -> Bool {
        switch hold {
        case .holding: true
        case .letGo: false
        case .brushing, nil: if case .holding = grab(finger) { true } else { false }
        }
    }

    /// One substep of a held spot following the finger, `share` of the way through the frame. Along a leaf or stalk the
    /// spot slides under the finger; across it the joints between the spot and the root turn to put it under the finger,
    /// each by the inverse of its inertia, so a light leaf gives first and a heavy stem last. The finger damps what it
    /// holds, so a let-go plant swings back from where it was bent and is not thrown. Returns how far the spot still is
    /// from the finger once the joints have turned: more than a whisker means the plant cannot reach.
    func carry(_ grip: inout RigGrip, to finger: RigFinger, at share: Double) -> Double {
        fk()
        let held = chains[grip.chain]
        let target = grip.finger + (finger.position - grip.finger) * share + grip.offset
        if let slide = grip.slide {
            let q = pointAt(held, grip.distance), t = Vec2(x: sin(q.a), y: -cos(q.a))
            grip.distance = clamp(grip.distance + (target.x - q.x) * t.x + (target.y - q.y) * t.y, slide.lowerBound, slide.upperBound)
        }
        let p = pointAt(held, grip.distance), gap = target - Vec2(x: p.x, y: p.y)
        var joints: [(chain: RigChain, i: Int, j: Vec2)] = []
        var kxx = 0.0, kxy = 0.0, kyy = 0.0
        var cc: RigChain? = held, dd = grip.distance
        while let c = cc {
            for i in 0..<min(c.n, rigIndex(dd / c.seg, upper: c.n) + 1) {
                let j = Vec2(x: c.py[i] - p.y, y: p.x - c.px[i]), w = 1 / c.inertia[i]
                joints.append((c, i, j))
                kxx += j.x * j.x * w; kxy += j.x * j.y * w; kyy += j.y * j.y * w
            }
            dd = c.at
            cc = c.parent
        }
        // Just enough to keep the solve finite where no joint can move the spot; more holds the stem still.
        let eps = (kxx + kyy) * 0.002 + 1e-12
        let a = kxx + eps, b = kxy, d = kyy + eps, det = a * d - b * b
        // Most of the gap each substep: under the finger within a frame, without overshooting the linear guess.
        let gx = gap.x * 0.8, gy = gap.y * 0.8
        let lx = (d * gx - b * gy) / det, ly = (a * gy - b * gx) / det
        for (c, i, j) in joints {
            c.th[i] = clamp(c.th[i] + (j.x * lx + j.y * ly) / c.inertia[i], c.rest[i] - c.spring.lim, c.rest[i] + c.spring.lim)
            c.om[i] *= 0.5
        }
        fk()
        let now = pointAt(held, grip.distance)
        return hypot(target.x - now.x, target.y - now.y)
    }

    /// The fingertip is a solid ball, and whatever it meets has to bend out of its way.
    func push(_ finger: RigFinger) -> Bool {
        let fr = finger.radius, fx = finger.position.x, fy = finger.position.y
        var seen: Set<Int> = []
        var met = false
        for c in chains where c.vis {
            let rad: Double
            if case .leaf(let l) = c.kind { rad = fr + l.part.half * c.sc * 0.38 } else { rad = fr + c.w0 * 0.5 }
            let shown = c.shown
            for k in stride(from: 1, through: c.n * 2, by: 1) {
                let d = Double(k) * c.seg * 0.5
                if d > shown { break }
                let p = pointAt(c, d), dx = p.x - fx, dy = p.y - fy, dd = dx * dx + dy * dy
                if dd < rad * rad {
                    let l = dd > 0 ? dd.squareRoot() : 1
                    shove(c, d, dx / l, dy / l, (rad - l) * 0.5, 1)
                    seen.insert(c.id)
                    if !touching.contains(c.id) { met = true }
                }
            }
        }
        for (index, h) in heads.enumerated() where h.vis {
            let key = 10_000 + index
            let dx = h.x - fx, dy = h.y - fy, hl = (dx * dx + dy * dy).squareRoot(), l = hl > 0 ? hl : 1
            let rad = fr + h.catchRadius * 0.45
            if l < rad {
                shove(h.chain, h.chain.len, dx / l, dy / l, (rad - l) * 0.5, 1)
                seen.insert(key)
                if !touching.contains(key) { met = true }
            }
            guard l < fr + h.catchRadius * 1.1 else { continue }
            for j in h.petals.indices where !h.petals[j].gone {
                let ex = h.petals[j].tx - fx, ey = h.petals[j].ty - fy, e = (ex * ex + ey * ey).squareRoot()
                if e < fr + 3 {
                    let a = h.rot + h.petals[j].phi
                    h.petals[j].lv += (fr + 3 - e) * 0.5
                    h.petals[j].v += clamp((ex * cos(a) + ey * sin(a)) * 0.6, -3, 3)
                }
            }
        }
        for (index, f) in fruits.enumerated() where f.vis {
            let key = 20_000 + index
            let dx = f.cx - fx, dy = f.cy - fy, hl = (dx * dx + dy * dy).squareRoot(), l = hl > 0 ? hl : 1
            let rad = fr + f.hr
            if l < rad {
                f.pv += (dx > 0 ? -1 : 1) * (rad - l) * 0.35 + finger.velocity.x * 0.002
                shove(f.branch, f.branch.len, dx / l, dy / l, (rad - l) * 0.3, 1)
                seen.insert(key)
                if !touching.contains(key) { met = true }
            }
        }
        touching = seen
        return met
    }
}

// MARK: Water

extension PlantRig {
    /// What a falling drop did to the plant, in rig space, for `GardenWater` to splash.
    struct DropHit {
        var splashes: Int
        var normal: Vec2
    }

    /// Tests a live drop against the last display list. Leaves get knocked and may keep a bead, petals lift, fruit swing.
    func hit(position d: Vec2, velocity v: Vec2, radius: Double, random: inout RigRandom) -> DropHit? {
        for item in items {
            guard case let hit? = hit(item, position: d, velocity: v, radius: radius, random: &random) else { continue }
            return hit
        }
        return nil
    }

    private func hit(_ item: PoseItem, position d: Vec2, velocity v: Vec2, radius: Double,
                     random: inout RigRandom) -> DropHit? {
        switch item {
        case .leaf(let it):
            let c = chains[it.chain], half = it.part.half
            let near = nearSpine(it.spine, d)
            guard near.distance < half * it.scale * 0.6, near.u < it.u1, near.u > 0.08 else { return nil }
            let lm = c.mpl * c.len
            impulse(c, near.u * c.len, v.x * lm * 0.05, v.y * lm * 0.085 * (radius / 3))
            if c.beads.count < 3 && random.next() < 0.6 {
                let r = 1.5 + random.next() * 0.9, off = (random.next() - 0.5) * half * it.scale * 0.5
                c.beads.append(RigChain.Bead(u: near.u, v: 0, m: lm * 0.3, r: r, off: off, age: 0))
                return DropHit(splashes: 1, normal: Vec2(x: 0, y: -1))
            }
            let count = 2 + (random.next() < 0.4 ? 1 : 0)
            return DropHit(splashes: count, normal: Vec2(x: -cos(it.spine[2]), y: -abs(sin(it.spine[2])) - 0.3))
        case .rigid(let it):
            switch it.owner {
            case .petal(let index, _):
                let h = heads[index]
                guard h.open > 0.4 else { return nil }
                let dx = d.x - h.x, dy = d.y - h.y
                guard dx * dx + dy * dy < h.catchRadius * h.catchRadius * 0.85 else { return nil }
                var best = -1, bd = 1e9
                for (j, p) in h.petals.enumerated() where !p.gone {
                    let e = (p.tx - d.x) * (p.tx - d.x) + (p.ty - d.y) * (p.ty - d.y)
                    if e < bd { bd = e; best = j }
                }
                if best >= 0 {
                    h.petals[best].lv += 5.5
                    h.petals[best].v += (random.next() - 0.5) * 6
                    for j in h.petals.indices where j != best {
                        let p = h.petals[j], e = (p.tx - d.x) * (p.tx - d.x) + (p.ty - d.y) * (p.ty - d.y)
                        if e < bd + h.radius * h.radius * 0.5 { h.petals[j].lv += 2 }
                    }
                }
                let m = h.chain.payloadMass
                impulse(h.chain, h.chain.len, v.x * m * 0.03, v.y * m * 0.04)
                return DropHit(splashes: 2, normal: Vec2(x: dx > 0 ? 0.6 : -0.6, y: -0.8))
            case .fruitBody(let index):
                let f = fruits[index], dx = d.x - f.cx, dy = d.y - f.cy
                guard dx * dx + dy * dy < f.hr * f.hr else { return nil }
                f.pv += (dx > 0 ? 1 : -1) * 1.4
                impulse(f.branch, f.branch.len, 0, v.y * f.branch.payloadMass * 0.03)
                let hl = (dx * dx + dy * dy).squareRoot(), l = hl > 0 ? hl : 1
                return DropHit(splashes: 2, normal: Vec2(x: dx / l, y: dy / l - 0.4))
            case .plain, .head, .fruitCap:
                return nil
            }
        case .tube, .cup:
            return nil
        }
    }

    /// A drop soaked into this pot's soil, carrying `amount` of water. A drop from the can carries
    /// about 2, so half a second of the can's stream fills the pot.
    func soak(_ amount: Double) {
        wet = min(1, wet + 0.05)
        water += amount * 0.016
    }

    /// Beads that rolled off a leaf tip since the last call, in rig space.
    func takeShedDrops() -> [ShedDrop] {
        defer { shed.removeAll(keepingCapacity: true) }
        return shed
    }

    private func nearSpine(_ tab: [Double], _ p: Vec2) -> (distance: Double, u: Double) {
        nearest(tab, segments: 12, to: p)
    }

    /// The closest point on a polyline of (x, y, angle) triples: how far, and how far along as 0...1.
    private func nearest(_ samples: [Double], segments: Int, to p: Vec2) -> (distance: Double, u: Double) {
        var best = 1e9, bu = 0.0
        for i in 0..<segments {
            let ax = samples[i * 3], ay = samples[i * 3 + 1], vx = samples[i * 3 + 3] - ax, vy = samples[i * 3 + 4] - ay
            let ll = vx * vx + vy * vy, l = ll != 0 ? ll : 1
            let t = clamp(((p.x - ax) * vx + (p.y - ay) * vy) / l, 0, 1)
            let dx = p.x - ax - vx * t, dy = p.y - ay - vy * t, dist = (dx * dx + dy * dy).squareRoot()
            if dist < best {
                best = dist
                bu = (Double(i) + t) / Double(segments)
            }
        }
        return (best, bu)
    }
}

// MARK: Shears

extension PlantRig {
    /// Cuts the first leaf or stalk the blade crosses on its way from `a` to `b`. `swipe` is the blade's
    /// sideways speed, which the cut piece keeps a little of. Returns false when nothing was cut.
    @discardableResult
    func cut(from a: Vec2, to b: Vec2, swipe: Double = 0) -> Bool {
        guard sinceCut >= 0.11 else { return false }
        for item in items {
            switch item {
            case .leaf(let leaf):
                for i in 0..<12 {
                    guard let u = crossing(a, b, leaf.spine, i) else { continue }
                    return cutLeaf(leaf, at: (Double(i) + u) / 12, swipe: swipe)
                }
            case .tube(let tube):
                for k in 0..<(tube.count - 1) {
                    guard let u = crossing(a, b, tube.samples, k) else { continue }
                    return cutChain(chains[tube.chain], at: (Double(k) + u) / Double(tube.count - 1) * tube.visible, swipe: swipe)
                }
            case .rigid, .cup:
                continue
            }
        }
        return false
    }

    /// Cuts the leaf or stalk closest to `point`, within `reach`. Returns false when nothing was in reach.
    @discardableResult
    func cut(near point: Vec2, reach: Double = 12, swipe: Double = 0) -> Bool {
        var bestDistance = reach
        var best: (() -> Bool)?
        for item in items {
            switch item {
            case .leaf(let leaf):
                let near = nearest(leaf.spine, segments: 12, to: point)
                if near.distance < bestDistance {
                    bestDistance = near.distance
                    best = { self.cutLeaf(leaf, at: near.u, swipe: swipe) }
                }
            case .tube(let tube):
                let near = nearest(tube.samples, segments: tube.count - 1, to: point)
                if near.distance < bestDistance {
                    bestDistance = near.distance
                    best = { self.cutChain(self.chains[tube.chain], at: near.u * tube.visible, swipe: swipe) }
                }
            case .rigid, .cup:
                continue
            }
        }
        return best?() ?? false
    }

    /// What was cut starts growing back, as it does after a watering.
    func regrow() {
        for c in chains {
            if c.gone {
                c.gone = false
                c.re = 0.05
            }
            guard c.isCut else { continue }
            if c.isLeaf {
                c.cutAt = RigChain.uncut
                c.re = 0.3
            } else {
                c.growsBack = true
            }
        }
        for f in fruits where f.gone {
            f.gone = false
            f.branch.re = 0.05
        }
        for h in heads where h.gone && !h.chain.isCut {
            h.gone = false
            h.re = 0.05
        }
    }

    /// Something was cut or cut away and has not started growing back.
    var hasCuts: Bool {
        chains.contains { $0.gone || ($0.isCut && !$0.growsBack) } || fruits.contains(where: \.gone)
            || heads.contains { $0.gone && !$0.chain.growsBack }
    }

    @discardableResult
    func cutLeaf(_ leaf: PoseLeaf, at share: Double, swipe: Double = 0) -> Bool {
        let c = chains[leaf.chain], end = min(1, c.cutAt / c.len)
        guard share < end - 0.05 else { return false }
        let u = max(share, 0.07)
        var piece = leaf
        piece.u0 = u
        piece.u1 = end
        piece.bend = 1
        c.cutAt = u * c.len
        c.beads.removeAll { $0.u >= u }
        let kick = kick(swipe)
        drop([.leaf(piece)], velocity: Vec2(x: kick.vx, y: -10), spin: kick.spin, light: true)
        impulse(c, u * c.len, 0, -c.mpl * c.len * 60)
        sinceCut = 0
        return true
    }

    @discardableResult
    func cutChain(_ c: RigChain, at distance: Double, swipe: Double = 0) -> Bool {
        guard !c.isLeaf else { return false }
        let shown = c.shown, d = max(distance, c.isStem ? 5 : 3)
        guard d < shown - 2 else { return false }
        var gone: Set<Int> = []
        func walk(_ x: RigChain) {
            gone.insert(x.id)
            for k in x.children { walk(k) }
        }
        for k in c.children where k.at >= d { walk(k) }
        let m = max(3, Int(((shown - d) / shown * (c.isStem ? 22 : 8)).rounded()))
        let tube = PoseItem.tube(PoseTube(samples: smooth(c, d, shown, m), w0: lerp(c.w0, c.w1, d / c.len),
                                          w1: lerp(c.w0, c.w1, shown / c.len), dryness: dryness, seed: c.seed + 1,
                                          colors: c.colors, cutEnd: false, visible: shown - d, chain: c.id))
        let mine = items.filter { item in
            if item.chain != c.id { return gone.contains(item.chain) }
            switch item {
            case .rigid(let r): return r.owner != .plain
            case .cup: return true
            case .tube, .leaf: return false
            }
        }
        func isBackLeaf(_ item: PoseItem) -> Bool {
            if case .leaf(let l) = item { chains[l.chain].z < 0 } else { false }
        }
        let piece = mine.filter(isBackLeaf) + [tube] + mine.filter { !isBackLeaf($0) }
        let fruit = c.fruit.map { fruits[$0] }.flatMap { $0.vis ? $0 : nil }
        var om = 0.0
        for i in 0...min(c.n - 1, rigIndex(d / c.seg, upper: c.n)) { om += c.om[i] }
        if let fruit, fruit.kit.isBall {
            let spin = om + (random.next() - 0.5) * 2, kick = kick(swipe)
            drop(piece, centre: Vec2(x: fruit.cx, y: fruit.cy), velocity: Vec2(x: kick.vx, y: 0), spin: spin, ball: fruit.r)
        } else {
            let turn: Double = random.next() < 0.5 ? -1 : 1
            let spin = om * 0.6 + turn * (0.8 + random.next() * 1.2), kick = kick(swipe)
            drop(piece, velocity: Vec2(x: kick.vx, y: -30), spin: spin)
        }
        c.cutAt = d
        for id in gone {
            chains[id].gone = true
            if let f = chains[id].fruit { fruits[f].gone = true }
        }
        if let h = c.head { heads[h].gone = true }
        if let f = c.fruit { fruits[f].gone = true }
        sinceCut = 0
        return true
    }

    /// The sideways shove and spin a cut gives the piece.
    private func kick(_ swipe: Double) -> (vx: Double, spin: Double) {
        let vx = clamp(swipe * 0.12, -70, 70) + (random.next() - 0.5) * 30
        return (vx, (random.next() - 0.5) * 2.4)
    }

    /// Where the blade's path a→b crosses segment `i` of a polyline of (x, y, angle) triples, as 0...1 along it.
    private func crossing(_ a: Vec2, _ b: Vec2, _ samples: [Double], _ i: Int) -> Double? {
        let c = Vec2(x: samples[i * 3], y: samples[i * 3 + 1]), d = Vec2(x: samples[i * 3 + 3], y: samples[i * 3 + 4])
        let r = b - a, s = d - c, den = r.x * s.y - r.y * s.x
        guard abs(den) >= 1e-6 else { return nil }
        let t = ((c.x - a.x) * s.y - (c.y - a.y) * s.x) / den, u = ((c.x - a.x) * r.y - (c.y - a.y) * r.x) / den
        return t >= 0 && t <= 1 && u >= 0 && u <= 1 ? u : nil
    }
}
