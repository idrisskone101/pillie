import Foundation

/// One living plant: a tree of jointed chains under gravity, springs and damping, carrying heads, fruit and water beads.
/// It simulates in its own space (soil point at the origin, y down, unit scale); `RigPlacement` puts it in the scene.
final class PlantRig {
    let species: PlantSpecies
    let parts: PlantParts
    /// 0 seed ... 4 bloom or ripe.
    var growthTarget: Double
    /// 0 fresh ... 3 dried. Dryness weakens the springs, so wilting is the plant losing the strength to hold its weight.
    var drynessTarget: Double
    private(set) var growth: Double
    private(set) var dryness: Double
    /// Soil water collected from drops and beads. The scene reads and resets it.
    var water = 0.0
    /// 0...1 dark wet soil; decays on its own.
    private(set) var wet = 0.0
    /// The display list from the last `pose()`, back to front.
    private(set) var items: [PoseItem] = []

    let chains: [RigChain]
    let heads: [RigHead]
    let fruits: [RigFruit]
    private var touching: Set<Int> = []
    private var shed: [ShedDrop] = []

    struct ShedDrop {
        var position: Vec2
        var velocity: Vec2
        var radius: Double
    }

    /// Builds the plant from its recipe and settles it at rest. The same species always grows the same plant.
    init(species: PlantSpecies, parts: PlantParts, growth: Double, dryness: Double) {
        let body = PlantRecipe.body(species, parts: parts)
        self.species = species
        self.parts = parts
        chains = body.chains
        heads = body.heads
        fruits = body.fruits
        self.growth = growth
        growthTarget = growth
        self.dryness = dryness
        drynessTarget = dryness
        settle(growth: growth, dryness: dryness)
    }

    /// Jumps to a resting pose with no animation.
    func settle(growth: Double, dryness: Double) {
        self.growth = growth
        growthTarget = growth
        self.dryness = dryness
        drynessTarget = dryness
        for c in chains {
            for i in 0..<c.n { c.om[i] = 0 }
            c.first = true
        }
        update()
        for c in chains { c.th = c.rest }
        for _ in 0..<240 { physics(dt: 1.0 / 120, time: 0, wind: 0, quiet: true) }
        fk()
        _ = pose()
    }

    /// One frame: ease growth and dryness, then four physics substeps. `wind` scales the prototype's breeze
    /// (0 is still air). Returns true when the finger met something it was not already touching.
    @discardableResult
    func step(dt: Double, time: Double, wind: Double, finger: RigFinger? = nil) -> Bool {
        growth += (growthTarget - growth) * (1 - exp(-dt * 2.2))
        dryness += (drynessTarget - dryness) * (1 - exp(-dt * 1.6))
        wet = max(0, wet - dt * 0.12)
        update()
        var met = false
        for _ in 0..<4 {
            physics(dt: dt / 4, time: time, wind: wind, quiet: false)
            if let finger, push(finger) { met = true }
        }
        if finger == nil { touching.removeAll() }
        fk()
        return met
    }

    /// Every joint, petal and fruit has stopped moving, no bead is rolling, and growth and dryness reached their targets.
    var isCalm: Bool {
        guard abs(growthTarget - growth) < 1e-3, abs(drynessTarget - dryness) < 1e-3 else { return false }
        for c in chains where c.vis {
            if !c.beads.isEmpty { return false }
            for i in 0..<c.n where abs(c.om[i]) > 0.01 { return false }
        }
        for h in heads where h.vis {
            for p in h.petals where abs(p.v) > 0.01 || abs(p.lv) > 0.01 || abs(p.o) > 1e-3 || abs(p.lift) > 1e-3 {
                return false
            }
        }
        for f in fruits where f.vis && abs(f.pv) > 0.01 { return false }
        return true
    }

    var beadMarks: [BeadMark] {
        var marks: [BeadMark] = []
        for c in chains where c.vis {
            for b in c.beads {
                let p = pointAt(c, b.u * c.len)
                marks.append(BeadMark(center: Vec2(x: p.x + cos(p.a) * b.off, y: p.y + sin(p.a) * b.off),
                                      radius: b.r, angle: p.a + 1.57))
            }
        }
        return marks
    }

    var soilCrumbs: [SoilCrumb] {
        guard growth >= 0.25 else { return [] }
        let k = ramp(growth, 0.25, 1.4)
        let seed = species == .daisy ? 117.0 : 290.0
        return (0..<7).map { i in
            let n = Double(i)
            let r = (2.2 + hash01(n * 5.1) * 2.6) * k
            return SoilCrumb(center: Vec2(x: (hash01(n + seed) - 0.5) * 30 * k, y: 1 + hash01(n * 2.3) * 4),
                             radius: r, dark: i % 3 != 0)
        }
    }

    // MARK: Sizes from growth

    private func update() {
        let g = growth, dry = dryness
        for c in chains {
            let ok: Bool
            switch c.kind {
            case .stem(let s):
                let i = rigIndex(g, upper: 3), t = g - Double(i)
                c.len = lerp(s.lengths[i], s.lengths[i + 1], t * t * (3 - 2 * t)) * (1 - 0.04 * dry)
                c.rest[0] = s.lean
                let hk = interp4([0, 0.3, 0.95, 1.75], dry) * (s.hook ?? ((s.lean + s.curve) < 0 ? -1 : 1))
                var ws = 0.0
                for k in 1..<c.n { ws += Double(k * k) }
                for k in 1..<c.n {
                    let kk = Double(k)
                    c.rest[k] = s.curve / Double(c.n - 1) + hk * kk * kk / ws + (hash01(kk * 3.7 + c.seed) - 0.5) * s.kink
                }
                c.mpl = 0.05 * c.w0 * c.w0
                ok = c.len > 1.5
            case .leaf(let l):
                var amt = ramp(g, l.on.lowerBound, l.on.upperBound)
                if let off = l.off { amt *= 1 - ramp(g, off.lowerBound, off.upperBound) }
                c.at = anchor(l.anchor, on: c.parent)
                c.sc = l.size * (0.25 + 0.75 * amt)
                c.len = l.partLength * c.sc
                c.mpl = 0.016 * l.partHalf * c.sc + 0.02
                c.rest[0] = l.a0 * (0.55 + 0.45 * amt)
                let cu = (l.side * l.curl + l.side * (1 - amt) * 1.5) / Double(c.n - 1)
                for k in 1..<c.n { c.rest[k] = cu }
                ok = amt > 0.03
            case .rachis(let r):
                let amt = ramp(g, r.on.lowerBound, r.on.upperBound)
                c.at = anchor(r.anchor, on: c.parent)
                c.len = r.length * (0.2 + 0.8 * amt)
                c.mpl = 0.05 * c.w0 * c.w0
                c.rest[0] = r.a0 * (0.55 + 0.45 * amt)
                let cu = r.side * (0.22 + (1 - amt) * 1.2) / Double(c.n - 1)
                for k in 1..<c.n { c.rest[k] = cu }
                ok = amt > 0.03
            case .branch(let b):
                c.gA = ramp(g, b.green.lowerBound, b.green.upperBound)
                c.at = b.distance
                c.len = b.out * (0.4 + 0.6 * c.gA)
                c.mpl = 0.05 * c.w0 * c.w0
                c.rest[0] = b.side * 1.2
                c.rest[1] = b.side * 0.32
                ok = c.gA > 0.03
            }
            if let p = c.parent {
                c.vis = ok && p.vis && c.at <= p.len + 0.5
            } else {
                c.vis = ok
            }
            c.seg = c.len / Double(c.n)
        }
        for h in heads {
            h.budAmount = ramp(g, h.bud.lowerBound, h.bud.upperBound)
            h.open = ramp(g, h.opening.lowerBound, h.opening.upperBound)
            h.radius = 46 * h.size * (0.5 + 0.5 * h.budAmount) * (1 - 0.05 * dry)
            h.vis = h.chain.vis && h.budAmount > 0.03
            h.chain.payloadMass = h.vis ? (26 + 70 * h.open) * h.size * h.size * h.budAmount : 0
        }
        let bodyHalf = parts[.tbody].half
        for f in fruits {
            let c = f.branch
            f.ripeness = ramp(g, f.ripening.lowerBound, f.ripening.upperBound)
            f.vis = c.vis
            f.r = bodyHalf * f.size * 0.27 * c.gA * (0.62 + 0.38 * f.ripeness) * (1 - 0.07 * dry)
            c.payloadMass = f.vis ? 0.2 * f.r * f.r : 0
        }
    }

    private func anchor(_ anchor: RigChain.Anchor, on parent: RigChain?) -> Double {
        switch anchor {
        case .tip: parent?.len ?? 0
        case .distance(let d): d
        case .fraction(let f): f * (parent?.len ?? 0)
        }
    }

    // MARK: Where everything is

    private func fk() {
        for c in chains where c.vis {
            var x: Double, y: Double, a: Double
            if let p = c.parent {
                let f = clamp(c.at / p.seg, 0, Double(p.n) - 1e-4), i = rigIndex(f, upper: p.n - 1), u = f - Double(i)
                x = lerp(p.px[i], p.px[i + 1], u)
                y = lerp(p.py[i], p.py[i + 1], u)
                a = p.ang[i]
            } else {
                if case .stem(let s) = c.kind { x = s.dx } else { x = 0 }
                y = 2
                a = 0
            }
            c.px[0] = x
            c.py[0] = y
            let s = c.seg
            for i in 0..<c.n {
                a += c.th[i]
                c.ang[i] = a
                x += sin(a) * s
                y -= cos(a) * s
                c.px[i + 1] = x
                c.py[i + 1] = y
            }
        }
    }

    private func pointAt(_ c: RigChain, _ d: Double) -> (x: Double, y: Double, a: Double) {
        let f = clamp(d / c.seg, 0, Double(c.n) - 1e-4), i = rigIndex(f, upper: c.n - 1), u = f - Double(i)
        return (lerp(c.px[i], c.px[i + 1], u), lerp(c.py[i], c.py[i + 1], u), c.ang[i])
    }

    /// For every joint, the mass it carries and its first and second moments about the origin.
    private func masses() {
        for c in chains.reversed() where c.vis {
            var m = 0.0, sx = 0.0, sy = 0.0, s2 = 0.0
            let s = c.seg
            for i in stride(from: c.n - 1, through: 0, by: -1) {
                let d0 = Double(i) * s, d1 = min(d0 + s, c.len), last = i == c.n - 1
                if d1 > d0 {
                    let mm = c.mpl * (d1 - d0), u = (d1 - d0) / (2 * s)
                    let x = lerp(c.px[i], c.px[i + 1], u), y = lerp(c.py[i], c.py[i + 1], u)
                    m += mm; sx += mm * x; sy += mm * y; s2 += mm * (x * x + y * y)
                }
                let pd = c.len
                if c.payloadMass > 0 && pd >= d0 && (pd < d0 + s || last) && pd <= c.len + 0.5 {
                    let p = pointAt(c, pd), pm = c.payloadMass
                    m += pm; sx += pm * p.x; sy += pm * p.y; s2 += pm * (p.x * p.x + p.y * p.y)
                }
                for b in c.beads {
                    let d = b.u * c.len
                    if d >= d0 && (d < d0 + s || last) {
                        let p = pointAt(c, d)
                        m += b.m; sx += b.m * p.x; sy += b.m * p.y; s2 += b.m * (p.x * p.x + p.y * p.y)
                    }
                }
                for k in c.children where k.vis && k.at >= d0 && (k.at < d0 + s || last) {
                    m += k.aM[0]; sx += k.aSx[0]; sy += k.aSy[0]; s2 += k.aS2[0]
                }
                c.aM[i] = m; c.aSx[i] = sx; c.aSy[i] = sy; c.aS2[i] = s2
            }
        }
    }

    private func physics(dt: Double, time: Double, wind windScale: Double, quiet: Bool) {
        fk()
        masses()
        let tmin = interp4([1, 0.42, 0.15, 0.05], dryness)
        let stemT = interp4([1, 0.6, 0.3, 0.15], dryness)
        let breeze = sin(time * 0.9) + 0.6 * sin(time * 2.3 + 1.7) + 0.4 * sin(time * 4.1 + 0.4)
        let wind = quiet ? 0 : windScale * breeze * 26
        for c in chains {
            guard c.vis else { c.first = true; continue }
            // How the point this chain grows from is being thrown about.
            let bx = c.px[0], by = c.py[0]
            if c.first || quiet {
                c.bx0 = bx; c.by0 = by; c.bvx = 0; c.bvy = 0; c.bax = 0; c.bay = 0; c.first = false
            } else {
                let vx = (bx - c.bx0) / dt, vy = (by - c.by0) / dt
                let ax = clamp((vx - c.bvx) / dt, -9000, 9000), ay = clamp((vy - c.bvy) / dt, -9000, 9000)
                c.bax += (ax - c.bax) * 0.35; c.bay += (ay - c.bay) * 0.35
                c.bvx = vx; c.bvy = vy; c.bx0 = bx; c.by0 = by
            }
            var carried = 0.0
            if let p = c.parent { carried = p.acc[rigIndex(c.at / p.seg, upper: p.n - 1)] }
            var iRef = 0.0
            let wmax = 0.8 / dt
            for i in 0..<c.n {
                let x = c.px[i], y = c.py[i], m = c.aM[i], r2 = x * x + y * y
                let iMin = c.mpl * c.seg * c.seg * c.seg * 0.33 + 0.5
                let inertia = max(iMin, c.aS2[i] - 2 * (x * c.aSx[i] + y * c.aSy[i]) + r2 * m)
                if i == 0 { iRef = c.isLeaf ? max(iMin, c.mpl * c.len * c.len * c.len / 3) : inertia }
                let rx = c.aSx[i] - x * m, ry = c.aSy[i] - y * m, t = (Double(i) + 0.5) / Double(c.n)
                var k: Double
                if c.isStem {
                    let wd = lerp(c.w0, c.w1, t)
                    k = c.kb * wd * wd * wd * wd / max(8, c.seg) * lerp(1, stemT, t.squareRoot())
                } else {
                    k = c.w * c.w * iRef * (1 - 0.5 * t) * lerp(1, tmin, c.soft)
                }
                k = min(k, inertia * wmax * wmax)
                let tau = rigGravity * rx - (rx * c.bay - ry * c.bax) - ry * wind * (c.isStem ? 0.5 : 1.6)
                let damping = 2 * c.zeta * (k * inertia).squareRoot() + c.drag * inertia
                let al = (tau - k * (c.th[i] - c.rest[i]) - damping * c.om[i]) / inertia - 0.55 * carried
                c.om[i] = clamp(c.om[i] + al * dt, -40, 40)
                c.th[i] += c.om[i] * dt
                let lo = c.rest[i] - c.lim, hi = c.rest[i] + c.lim
                if c.th[i] < lo {
                    c.th[i] = lo
                    if c.om[i] < 0 { c.om[i] *= -0.2 }
                } else if c.th[i] > hi {
                    c.th[i] = hi
                    if c.om[i] > 0 { c.om[i] *= -0.2 }
                }
                carried += al
                c.acc[i] = clamp(carried, -400, 400)
                c.inertia[i] = inertia
            }
            rollBeads(on: c, dt: dt)
        }
        for h in heads where h.vis {
            let a = h.chain.acc[h.chain.n - 1]
            for j in h.petals.indices {
                var p = h.petals[j]
                p.v += (-260 * p.o - 9 * p.v - a * 0.04 * (1 + p.st)) * dt
                p.o = clamp(p.o + p.v * dt, -0.6, 0.6)
                p.lv += (-300 * p.lift - 12 * p.lv) * dt
                p.lift = clamp(p.lift + p.lv * dt, -0.25, 0.5)
                h.petals[j] = p
            }
        }
        for f in fruits where f.vis {
            let c = f.branch, l = max(6, f.r * 1.1)
            let throwAcc = c.bax + c.acc[c.n - 1] * c.len * cos(c.ang[c.n - 1])
            f.pv += (-(rigGravity / l) * sin(f.psi) * 0.5 - 3.2 * f.pv - throwAcc * cos(f.psi) / l * 0.22) * dt
            f.pv = clamp(f.pv, -8, 8)
            f.psi = clamp(f.psi + f.pv * dt, -1.05, 1.05)
        }
    }

    /// Drops of water resting on a leaf roll downhill, off the tip or back into the soil.
    private func rollBeads(on c: RigChain, dt: Double) {
        guard !c.beads.isEmpty else { return }
        for j in c.beads.indices {
            let p = pointAt(c, c.beads[j].u * c.len)
            c.beads[j].v += (-rigGravity * cos(p.a) * 0.5 - c.beads[j].v * 5) * dt
            c.beads[j].u += c.beads[j].v * dt / max(8, c.len)
            c.beads[j].age += dt
        }
        c.beads.removeAll { b in
            if b.u >= 1 {
                let p = pointAt(c, c.len)
                shed.append(ShedDrop(position: Vec2(x: p.x, y: p.y), velocity: Vec2(x: sin(p.a) * 30, y: 20), radius: b.r))
                return true
            }
            if b.u <= 0.03 {
                water += 0.01
                return true
            }
            return b.age >= 9
        }
    }

    /// A knock at one point turns every joint between it and the root.
    func impulse(_ chain: RigChain, _ d: Double, _ jx: Double, _ jy: Double) {
        let p = pointAt(chain, d)
        var cc: RigChain? = chain, dd = d, k = 1.0
        while let c = cc {
            let n = min(c.n, rigIndex(dd / c.seg, upper: c.n) + 1)
            for i in 0..<n {
                let rx = p.x - c.px[i], ry = p.y - c.py[i]
                c.om[i] += k * (rx * jy - ry * jx) / c.inertia[i]
            }
            dd = c.at
            cc = c.parent
            k *= 0.8
        }
    }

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

    /// The fingertip is a solid ball, and whatever it meets has to bend out of its way.
    private func push(_ finger: RigFinger) -> Bool {
        let fr = finger.radius, fx = finger.position.x, fy = finger.position.y
        var seen: Set<Int> = []
        var met = false
        for c in chains where c.vis {
            let rad: Double
            if case .leaf(let l) = c.kind { rad = fr + l.partHalf * c.sc * 0.38 } else { rad = fr + c.w0 * 0.5 }
            for k in stride(from: 1, through: c.n * 2, by: 1) {
                let d = Double(k) * c.seg * 0.5
                if d > c.len { break }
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
            let key = 1000 + index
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
            let key = 2000 + index
            let dx = f.cx - fx, dy = f.cy - fy, hl = (dx * dx + dy * dy).squareRoot(), l = hl > 0 ? hl : 1
            let rad = fr + f.r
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

    // MARK: Display list

    /// `count` samples of x, y, angle along a chain, with the corners rounded off.
    private func smooth(_ c: RigChain, _ d0: Double, _ d1: Double, _ count: Int) -> [Double] {
        let s = c.seg
        func angle(_ d: Double) -> Double {
            let f = d / s - 0.5, fi = floor(f)
            if fi < 0 { return c.ang[0] }
            if fi >= Double(c.n - 1) { return c.ang[c.n - 1] }
            let i = Int(fi)
            return lerp(c.ang[i], c.ang[i + 1], f - fi)
        }
        var out = [Double](repeating: 0, count: count * 3)
        let start = pointAt(c, d0)
        var x = start.x, y = start.y
        let ds = (d1 - d0) / Double(count - 1)
        for k in 0..<count {
            let kk = Double(k)
            out[k * 3] = x
            out[k * 3 + 1] = y
            out[k * 3 + 2] = angle(d0 + ds * kk)
            let a2 = angle(d0 + ds * (kk + 0.5))
            x += sin(a2) * ds
            y -= cos(a2) * ds
        }
        return out
    }

    /// Builds the display list, back to front, and keeps it in `items` for water to hit next frame.
    @discardableResult
    func pose() -> [PoseItem] {
        let dry = dryness
        var back: [PoseItem] = [], tubes: [PoseItem] = [], thin: [PoseItem] = [], front: [PoseItem] = []
        for c in chains where c.vis {
            if case .leaf(let l) = c.kind {
                var bend = 0.0
                for i in 1..<c.n { bend += abs(c.th[i]) }
                let item = PoseItem.leaf(PoseLeaf(part: l.part, spine: smooth(c, 0, c.len, 13), scale: c.sc, flip: l.side,
                                                  dryness: dry, length: c.len, bend: bend, chain: c.id))
                if c.z < 0 { back.append(item) } else { front.append(item) }
            } else {
                let tube = PoseItem.tube(PoseTube(samples: smooth(c, 0, c.len, c.isStem ? 22 : 8), w0: c.w0, w1: c.w1,
                                                  dryness: dry, seed: c.seed))
                if c.isStem { tubes.append(tube) } else { thin.append(tube) }
            }
        }
        items.removeAll(keepingCapacity: true)
        items.append(contentsOf: back)
        items.append(contentsOf: thin)
        items.append(contentsOf: tubes)
        items.append(contentsOf: front)
        poseFruits(dry)
        poseHeads(dry)
        return items
    }

    private func poseFruits(_ dry: Double) {
        let body = parts[.tbody], calyx = parts[.calyx]
        for (index, f) in fruits.enumerated() where f.vis {
            let c = f.branch, x = c.px[c.n], y = c.py[c.n]
            f.x = x
            f.y = y
            let cs = f.r * 1.02 / calyx.half, bs = f.r / body.half
            let sx = -sin(f.psi), sy = cos(f.psi), st = calyx.length * cs * 0.36
            f.cx = x + sx * (st + f.r * 0.9)
            f.cy = y + sy * (st + f.r * 0.9)
            items.append(.rigid(PoseRigid(part: .tbody, position: Vec2(x: x + sx * st, y: y + sy * st), rotation: f.psi,
                                          sx: bs, sy: bs * (1 - 0.1 * clamp(dry - 1.5, 0, 1)), dryness: dry,
                                          ripeness: f.ripeness, offsetX: -(body.minX + body.maxX) / 2,
                                          owner: .fruit(index))))
            items.append(.rigid(PoseRigid(part: .calyx, position: Vec2(x: x, y: y), rotation: f.psi, sx: cs, sy: cs,
                                          dryness: dry, ripeness: nil, offsetX: -(calyx.minX + calyx.maxX) / 2,
                                          owner: .plain)))
        }
    }

    private func poseHeads(_ dry: Double) {
        for (index, h) in heads.enumerated() where h.vis {
            let c = h.chain, tx = c.px[c.n], ty = c.py[c.n], ax = c.ang[c.n - 1] + h.tilt * h.open
            let r = h.radius, op = h.open
            let cx = tx + sin(ax) * r * 0.30 * op, cy = ty - cos(ax) * r * 0.30 * op
            h.x = cx
            h.y = cy
            h.rot = ax
            h.catchRadius = r * (0.5 + 0.5 * op)
            let droop = interp4([0, 0.1, 0.42, 0.78], dry), limp = 1 - 0.1 * dry
            var hi: [PoseItem] = [], lo: [PoseItem] = [], sep: [PoseItem] = []
            for s in h.sepals {
                let a = lerp(s.a, s.out, ramp(op, 0.1, 0.75)), sl = r * lerp(0.66, 0.40, op) / parts[s.part].length
                sep.append(.rigid(PoseRigid(part: s.part, position: Vec2(x: tx - sin(ax) * r * 0.04, y: ty + cos(ax) * r * 0.04),
                                            rotation: ax + a, sx: sl * lerp(1, 0.8, op), sy: sl, dryness: dry,
                                            ripeness: nil, offsetX: 0, owner: .plain)))
            }
            for j in h.petals.indices {
                var p = h.petals[j]
                if dry > p.dropAt && !p.gone {
                    p.gone = true
                } else if dry < p.dropAt - 0.25 && p.gone {
                    p.gone = false
                }
                defer { h.petals[j] = p }
                if p.gone { continue }
                let o = ramp(op, p.st * 0.34, p.st * 0.34 + 0.66)
                let a = lerp(p.phi * 0.11, p.phi, o) + p.o
                var wa = ax + a
                var fold = 1.0
                if droop > 0 {
                    var dd = Double.pi - wa
                    dd = atan2(sin(dd), cos(dd))
                    fold = 1 - droop * 0.5 * o * max(0, cos(wa))
                    wa += dd * droop * 0.4 * o
                }
                let part = parts[p.part]
                let len = r * lerp(0.58, 1, o) * p.len * (1 - p.lift) * limp * fold, r0 = r * lerp(0.03, 0.2, o)
                let sy = len / part.length, sx = r * 0.185 * p.wd / part.half
                p.tx = cx + sin(wa) * (r0 + len * 0.7)
                p.ty = cy - cos(wa) * (r0 + len * 0.7)
                let item = PoseItem.rigid(PoseRigid(part: p.part, position: Vec2(x: cx + sin(wa) * r0, y: cy - cos(wa) * r0),
                                                    rotation: wa, sx: sx * lerp(0.7, 1, o) * p.flip * (1 + p.lift * 0.3),
                                                    sy: sy, dryness: dry, ripeness: nil, offsetX: 0,
                                                    owner: .petal(head: index)))
                if p.front { hi.append(item) } else { lo.append(item) }
            }
            let cs = r * 0.3 * lerp(0.25, 1, ramp(op, 0.25, 0.9)) / parts[.centre].half
            let centre = PoseItem.rigid(PoseRigid(part: .centre, position: Vec2(x: cx, y: cy), rotation: ax, sx: cs, sy: cs,
                                                  dryness: dry, ripeness: nil, offsetX: 0, owner: .plain))
            let cup = PoseItem.cup(PoseCup(center: Vec2(x: tx, y: ty), radius: max(2.2, r * 0.16), dryness: dry))
            if op < 0.45 {
                items.append(cup)
                items.append(contentsOf: lo)
                items.append(contentsOf: hi)
                items.append(contentsOf: sep)
            } else {
                items.append(contentsOf: sep)
                items.append(cup)
                items.append(contentsOf: lo)
                items.append(contentsOf: hi)
                items.append(centre)
            }
        }
    }
}

// MARK: Water

extension PlantRig {
    /// What a falling drop did to the plant, in rig space, for `GardenWater` to splash.
    struct DropHit {
        var splashes: Int
        var normal: Vec2
        var patter: Bool
    }

    /// Tests a live drop against the last display list. Leaves get knocked and may keep a bead, petals lift, fruit swing.
    func hit(position d: Vec2, velocity v: Vec2, radius: Double, random: inout RigRandom) -> DropHit? {
        for item in items {
            switch item {
            case .leaf(let it):
                let c = chains[it.chain], half = parts[it.part].half
                let near = nearSpine(it.spine, d)
                guard near.distance < half * it.scale * 0.6, near.u < 1, near.u > 0.08 else { continue }
                let lm = c.mpl * c.len
                impulse(c, near.u * c.len, v.x * lm * 0.05, v.y * lm * 0.085 * (radius / 3))
                if c.beads.count < 3 && random.next() < 0.6 {
                    let r = 1.5 + random.next() * 0.9, off = (random.next() - 0.5) * half * it.scale * 0.5
                    c.beads.append(RigChain.Bead(u: near.u, v: 0, m: lm * 0.3, r: r, off: off, age: 0))
                    return DropHit(splashes: 1, normal: Vec2(x: 0, y: -1), patter: true)
                }
                let count = 2 + (random.next() < 0.4 ? 1 : 0)
                return DropHit(splashes: count, normal: Vec2(x: -cos(it.spine[2]), y: -abs(sin(it.spine[2])) - 0.3), patter: true)
            case .rigid(let it):
                switch it.owner {
                case .petal(let index):
                    let h = heads[index]
                    guard h.open > 0.4 else { continue }
                    let dx = d.x - h.x, dy = d.y - h.y
                    guard dx * dx + dy * dy < h.catchRadius * h.catchRadius * 0.85 else { continue }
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
                    return DropHit(splashes: 2, normal: Vec2(x: dx > 0 ? 0.6 : -0.6, y: -0.8), patter: true)
                case .fruit(let index):
                    let f = fruits[index], dx = d.x - f.cx, dy = d.y - f.cy
                    guard dx * dx + dy * dy < f.r * f.r else { continue }
                    f.pv += (dx > 0 ? 1 : -1) * 1.4
                    impulse(f.branch, f.branch.len, 0, v.y * f.branch.payloadMass * 0.03)
                    let hl = (dx * dx + dy * dy).squareRoot(), l = hl > 0 ? hl : 1
                    return DropHit(splashes: 2, normal: Vec2(x: dx / l, y: dy / l - 0.4), patter: false)
                case .plain:
                    continue
                }
            case .tube, .cup:
                continue
            }
        }
        return nil
    }

    /// A drop soaked into this pot's soil.
    func soak(radius: Double) {
        wet = min(1, wet + 0.05)
        water += radius * 0.012
    }

    /// Beads that rolled off a leaf tip since the last call, in rig space.
    func takeShedDrops() -> [ShedDrop] {
        defer { shed.removeAll(keepingCapacity: true) }
        return shed
    }

    private func nearSpine(_ tab: [Double], _ p: Vec2) -> (distance: Double, u: Double) {
        var best = 1e9, bu = 0.0
        for i in 0..<12 {
            let ax = tab[i * 3], ay = tab[i * 3 + 1], vx = tab[i * 3 + 3] - ax, vy = tab[i * 3 + 4] - ay
            let ll = vx * vx + vy * vy, l = ll != 0 ? ll : 1
            let t = clamp(((p.x - ax) * vx + (p.y - ay) * vy) / l, 0, 1)
            let dx = p.x - ax - vx * t, dy = p.y - ay - vy * t, dist = (dx * dx + dy * dy).squareRoot()
            if dist < best {
                best = dist
                bu = (Double(i) + t) / 12
            }
        }
        return (best, bu)
    }
}
