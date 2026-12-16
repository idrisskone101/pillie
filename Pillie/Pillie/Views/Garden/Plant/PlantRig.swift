import Foundation

/// One living plant: a tree of jointed chains under gravity, springs and damping, carrying heads, fruit and water beads.
/// It simulates in its own space (soil point at the origin, y down, unit scale); `RigPlacement` puts it in the scene.
///
/// This is the prototype's engine (`scripts/garden-rig/engine.js`) in Swift. Every number is the prototype's,
/// and `scripts/garden-rig/run.sh` proves the two agree.
final class PlantRig {
    let kind: PlantKind
    let parts: PlantParts
    /// 0 planted ... 4 grown.
    var growthTarget: Double
    /// 0 fresh, 1 thirsty, 2 wilting, 3 dried, 4 dead. Dryness weakens the springs, so wilting is the plant
    /// losing the strength to hold its weight.
    var drynessTarget: Double
    private(set) var growth: Double
    private(set) var dryness: Double
    /// Soil water collected from drops and beads. The scene reads and resets it.
    var water = 0.0
    /// 0...1 dark wet soil; decays on its own.
    var wet = 0.0
    /// The display list from the last `pose()`, back to front.
    var items: [PoseItem] = []
    /// Cut and fallen pieces, on their way down or lying on the shelf.
    var loose: [LoosePiece] = []

    let chains: [RigChain]
    let heads: [RigHead]
    let fruits: [RigFruit]
    let habit: PlantHabit
    let start: PlantPart
    let startKit: RigStart
    let root: RigRoot?
    let cane: RigCane?
    /// How far a swelling root has lifted the plant.
    private(set) var rise = 0.0
    var random: RigRandom
    var touching: Set<Int> = []
    /// Nil while no finger is down.
    private(set) var hold: RigHold?
    var shed: [ShedDrop] = []
    var sinceCut = 1.0
    /// Scatters the crumbs of soil around the stem. Give each pot its own so no two look alike.
    var crumbSeed = 117.0

    struct ShedDrop {
        var position: Vec2
        var velocity: Vec2
        var radius: Double
    }

    /// Builds the plant from its recipe and settles it at rest. The same kind always grows the same plant.
    init(kind: PlantKind, parts: PlantParts, growth: Double, dryness: Double) throws {
        guard let build = PlantRecipe.all[kind] else { throw PlantRecipe.NotDrawn(kind: kind) }
        var body = build(parts)
        body.finish()
        let start = body.part(body.start.part)
        if let name = body.missing.first { throw PlantPartsError.missingPart(name) }
        self.kind = kind
        self.parts = body.parts
        chains = body.chains
        heads = body.heads
        fruits = body.fruits
        habit = body.habit
        self.start = start
        startKit = body.start
        root = body.root
        cane = body.cane
        random = body.random
        self.growth = growth
        growthTarget = growth
        self.dryness = dryness
        drynessTarget = dryness
        settle(growth: growth, dryness: dryness)
    }

    /// Jumps to a resting pose with no animation. Nothing falls: leaves and petals a drought took are simply gone.
    func settle(growth: Double, dryness: Double) {
        self.growth = growth
        growthTarget = growth
        self.dryness = dryness
        drynessTarget = dryness
        for c in chains {
            for i in 0..<c.n { c.om[i] = 0 }
            c.first = true
        }
        update(dt: 1.0 / 60)
        for c in chains { c.th = c.rest }
        relax()
        pose(falling: false)
    }

    /// Lets the plant come to rest where it stands, in still air.
    func relax() {
        for _ in 0..<240 { physics(dt: 1.0 / 120, time: 0, wind: 0, quiet: true) }
        fk()
    }

    /// One frame: ease growth and dryness, then four physics substeps. `wind` scales the prototype's breeze
    /// (0 is still air). `floor` is where loose pieces land. Returns true when the finger took hold of the
    /// plant, slipped off it, or brushed something it was not already touching. `pace` is how many times faster
    /// than after a drink the plant grows toward its target.
    @discardableResult
    func step(dt: Double, time: Double, wind: Double, finger: RigFinger? = nil, floor: Double = 63, pace: Double = 1) -> Bool {
        growth += (growthTarget - growth) * (1 - exp(-dt * 2.2 * pace))
        dryness += (drynessTarget - dryness) * (1 - exp(-dt * 1.6))
        wet = max(0, wet - dt * 0.12)
        sinceCut += dt
        for c in chains where c.re < 1 { c.re = min(1, c.re + dt * 1.3) }
        update(dt: dt)
        var met = false
        if let finger, hold == nil {
            hold = finger.landed ? grab(finger) : .brushing
            if case .holding = hold { met = true }
        }
        let before = chains.map(\.th)
        var gap = 0.0
        for k in 0..<4 {
            physics(dt: dt / 4, time: time, wind: wind, quiet: false)
            if let finger {
                switch hold {
                case .brushing: if push(finger) { met = true }
                case .holding(var grip):
                    gap = max(gap, carry(&grip, to: finger, at: Double(k + 1) / 4))
                    hold = .holding(grip)
                case .letGo, nil: break
                }
            }
            stepLoose(dt: dt / 4, floor: floor)
        }
        if case .holding(var grip) = hold, let finger {
            grip.finger = finger.position
            // The spot has left the fingertip's pad: the plant met a limit it cannot bend past, or the finger ran off a tip.
            // A quarter of the pad lets go before a stretched stem stores enough to whip back hard.
            let slipped = gap > finger.radius * 0.25
            hold = slipped ? .letGo : .holding(grip)
            if slipped { met = true }
        }
        if finger == nil { lift() }
        for (c, was) in zip(chains, before) {
            c.swing = (0..<c.n).reduce(0) { max($0, abs(c.th[$1] - was[$1])) } / dt
        }
        fk()
        return met
    }

    /// The finger is up. True when it was holding or pressing the plant, which now swings back.
    @discardableResult
    func lift() -> Bool {
        var bent = !touching.isEmpty
        if case .holding = hold { bent = true }
        touching.removeAll()
        hold = nil
        return bent
    }

    /// Every joint, petal and fruit has stopped moving, no bead is rolling, nothing is falling or growing back,
    /// the soil has dried, and growth and dryness reached their targets. Joints are judged by how far they turned, because one
    /// pressed against its limit keeps a speed without moving.
    var isCalm: Bool {
        guard abs(growthTarget - growth) < 1e-3, abs(drynessTarget - dryness) < 1e-3, loose.isEmpty, wet < 0.02 else { return false }
        for c in chains {
            if c.re < 1 || c.growsBack { return false }
            guard c.vis else { continue }
            if !c.beads.isEmpty { return false }
            if c.swing > 0.01 { return false }
        }
        for h in heads where h.vis {
            if h.re < 1 { return false }
            for p in h.petals where abs(p.v) > 0.01 || abs(p.lv) > 0.01 || abs(p.o) > 1e-3 || abs(p.lift) > 1e-3 {
                return false
            }
        }
        for f in fruits where f.vis && abs(f.pv) > 0.01 { return false }
        return true
    }

    // MARK: Sizes from growth

    func update(dt: Double) {
        let g = growth, dry = dryness
        for c in chains {
            let ok: Bool
            switch c.kind {
            case .stem(let s):
                let i = rigIndex(g, upper: 3), t = g - Double(i)
                c.len = lerp(s.lengths[i], s.lengths[i + 1], t * t * (3 - 2 * t)) * (1 - 0.04 * dry) * (c.parent == nil ? 1 : c.re)
                if c.parent != nil { c.at = s.at }
                c.rest[0] = s.lean
                let side: Double = (s.lean + s.curve) < 0 ? -1 : 1
                let hook = s.hook.flatMap { $0 == 0 ? nil : $0 } ?? side
                let hk = (s.lengths[4] < 20 ? 0 : 1) * interp4([0, 0.3, 0.95, 1.75, 2.2], dry) * habit.hookK * hook
                var ws = 0.0
                for k in 1..<c.n { ws += Double(k * k) }
                for k in 1..<c.n {
                    let kk = Double(k)
                    c.rest[k] = s.curve / Double(c.n - 1) + (hk + s.arch) * kk * kk / ws + (hash01(kk * 3.7 + c.seed) - 0.5) * s.kink
                }
                c.mpl = 0.05 * c.w0 * c.w0
                ok = c.len > 1.5
            case .leaf(let l):
                var amt = ramp(g, l.on.lowerBound, l.on.upperBound)
                if let off = l.off { amt *= 1 - ramp(g, off.lowerBound, off.upperBound) }
                amt *= c.re
                c.amt = amt
                c.at = anchor(l.anchor, on: c.parent)
                c.sc = l.size * (0.25 + 0.75 * amt)
                c.len = l.part.length * c.sc
                c.mpl = 0.016 * l.part.half * c.sc + 0.02
                c.rest[0] = l.a0 * (0.55 + 0.45 * amt)
                let cu = (l.side * l.curl + l.side * (1 - amt) * 1.5) / Double(c.n - 1)
                for k in 1..<c.n { c.rest[k] = cu }
                // Thin-leaved plants go flat as soon as they are thirsty.
                let sag = habit.sag * interp4([0, 0.55, 0.85, 1, 1], dry)
                if sag > 0 {
                    c.rest[0] += l.side * sag * 0.6
                    for k in 1..<c.n { c.rest[k] += l.side * sag * 0.5 / Double(c.n - 1) }
                }
                if let flop = l.flop {
                    let fl = ramp(g, flop.over.lowerBound, flop.over.upperBound)
                    c.rest[0] += l.side * flop.lean * fl
                    for k in 1..<c.n { c.rest[k] += l.side * flop.curl * fl / Double(c.n - 1) }
                }
                ok = amt > 0.03
            case .rachis(let r):
                let amt = ramp(g, r.on.lowerBound, r.on.upperBound) * c.re
                c.amt = amt
                c.at = anchor(r.anchor, on: c.parent)
                c.len = r.length * (0.2 + 0.8 * amt)
                c.mpl = 0.05 * c.w0 * c.w0
                c.rest[0] = r.a0 * (0.55 + 0.45 * amt)
                let cu = r.side * (0.22 + (1 - amt) * 1.2) / Double(c.n - 1)
                for k in 1..<c.n { c.rest[k] = cu }
                ok = amt > 0.03
            case .branch(let b):
                c.gA = ramp(g, b.green.lowerBound, b.green.upperBound) * c.re
                c.at = b.distance
                c.len = b.out * (0.4 + 0.6 * c.gA)
                c.mpl = 0.05 * c.w0 * c.w0
                c.rest[0] = b.side * b.a0
                c.rest[1] = b.side * b.a1
                ok = c.gA > 0.03
            }
            if let p = c.parent {
                c.vis = ok && !c.gone && p.vis && c.at <= min(p.len, p.cutAt) + 0.5
            } else {
                c.vis = ok && !c.gone
            }
            c.seg = c.len / Double(c.n)
            if c.growsBack {
                c.cutAt += 90 * dt
                if c.cutAt >= c.len {
                    c.cutAt = RigChain.uncut
                    c.growsBack = false
                    if let h = c.head, heads[h].gone {
                        heads[h].gone = false
                        heads[h].re = 0.05
                    }
                }
            }
        }
        rise = root.map { $0.up * ramp(g, $0.on.lowerBound, $0.on.upperBound) } ?? 0
        for h in heads {
            let c = h.chain
            h.budAmount = ramp(g, h.bud.lowerBound, h.bud.upperBound) * h.re
            h.open = ramp(g, h.opening.lowerBound, h.opening.upperBound)
            h.radius = h.kit.radius * h.size * (0.5 + 0.5 * h.budAmount) * (1 - 0.05 * dry)
            h.vis = c.vis && !h.gone && h.budAmount > 0.03 && c.cutAt >= c.len
            c.payloadMass = h.vis ? (26 + 70 * h.open) * h.size * h.size * h.budAmount * h.kit.mass : 0
            if h.re < 1 { h.re = min(1, h.re + 1.2 * dt) }
        }
        for f in fruits {
            let c = f.branch
            f.ripeness = ramp(g, f.ripening.lowerBound, f.ripening.upperBound)
            f.vis = c.vis && !f.gone && c.cutAt >= c.len
            f.r = f.body.half * f.bodyScale * c.gA * (0.62 + 0.38 * f.ripeness) * (1 - 0.07 * dry)
            c.payloadMass = f.vis ? 0.2 * f.r * f.r * (f.kit.isBall ? 1 : 0.45) : 0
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

    func fk() {
        for c in chains where c.vis {
            var x: Double, y: Double, a: Double
            if let p = c.parent {
                let f = clamp(c.at / p.seg, 0, Double(p.n) - 1e-4), i = rigIndex(f, upper: p.n - 1), u = f - Double(i)
                x = lerp(p.px[i], p.px[i + 1], u)
                y = lerp(p.py[i], p.py[i + 1], u)
                a = p.ang[i]
            } else {
                if case .stem(let s) = c.kind { x = s.dx } else { x = 0 }
                y = 2 - rise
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

    func pointAt(_ c: RigChain, _ d: Double) -> (x: Double, y: Double, a: Double) {
        let f = clamp(d / c.seg, 0, Double(c.n) - 1e-4), i = rigIndex(f, upper: c.n - 1), u = f - Double(i)
        return (lerp(c.px[i], c.px[i + 1], u), lerp(c.py[i], c.py[i + 1], u), c.ang[i])
    }

    /// For every joint, the mass it carries and its first and second moments about the origin.
    private func masses() {
        for c in chains.reversed() where c.vis {
            var m = 0.0, sx = 0.0, sy = 0.0, s2 = 0.0
            let s = c.seg, shown = c.shown
            for i in stride(from: c.n - 1, through: 0, by: -1) {
                let d0 = Double(i) * s, d1 = min(d0 + s, shown), last = i == c.n - 1
                if d1 > d0 {
                    let mm = c.mpl * (d1 - d0), u = (d1 - d0) / (2 * s)
                    let x = lerp(c.px[i], c.px[i + 1], u), y = lerp(c.py[i], c.py[i + 1], u)
                    m += mm; sx += mm * x; sy += mm * y; s2 += mm * (x * x + y * y)
                }
                let pd = c.len
                if c.payloadMass > 0 && pd >= d0 && (pd < d0 + s || last) && pd <= shown + 0.5 {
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

    func physics(dt: Double, time: Double, wind windScale: Double, quiet: Bool) {
        fk()
        masses()
        let tmin = clamp(lerp(1, interp4([1, 0.42, 0.15, 0.05, 0.03], dryness), habit.limp), 0.02, 1)
        let stemT = clamp(lerp(1, interp4([1, 0.6, 0.3, 0.15, 0.07], dryness), habit.stemLimp), 0.03, 1)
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
            if let p = c.parent {
                let a = p.acc[rigIndex(c.at / p.seg, upper: p.n - 1)]
                carried = a.isNaN ? 0 : a
            }
            // Grows from the soil, so it can lie on it but not swing below it.
            let low = !c.isStem && !c.isBranch && c.py[0] > -16 - rise
            var iRef = 0.0
            let wmax = 0.8 / dt, spring = c.spring
            for i in 0..<c.n {
                let x = c.px[i], y = c.py[i], m = c.aM[i], r2 = x * x + y * y
                let iMin = c.mpl * c.seg * c.seg * c.seg * 0.33 + 0.5
                let inertia = max(iMin, c.aS2[i] - 2 * (x * c.aSx[i] + y * c.aSy[i]) + r2 * m)
                if i == 0 { iRef = c.isLeaf ? max(iMin, c.mpl * c.len * c.len * c.len / 3) : inertia }
                let rx = c.aSx[i] - x * m, ry = c.aSy[i] - y * m, t = (Double(i) + 0.5) / Double(c.n)
                var k: Double
                if c.isStem {
                    let wd = lerp(c.w0, c.w1, t)
                    k = spring.kb * wd * wd * wd * wd / max(8, c.seg) * lerp(1, stemT, t.squareRoot())
                } else {
                    k = c.w * c.w * iRef * (1 - 0.5 * t) * lerp(1, tmin, spring.soft)
                }
                k = min(k * spring.kmul, inertia * wmax * wmax)
                let tau = rigGravity * rx - (rx * c.bay - ry * c.bax) - ry * wind * (c.isStem ? 0.5 : 1.6)
                let damping = 2 * spring.zeta * (k * inertia).squareRoot() + spring.drag * inertia
                let al = (tau - k * (c.th[i] - c.rest[i]) - damping * c.om[i]) / inertia - 0.55 * carried
                let th0 = c.th[i]
                c.om[i] = clamp(c.om[i] + al * dt, -40, 40)
                c.th[i] += c.om[i] * dt
                if low {
                    let base = c.ang[i] - th0, a = base + c.th[i]
                    if a > 1.5 {
                        c.th[i] = 1.5 - base
                        if c.om[i] > 0 { c.om[i] *= -0.15 }
                    } else if a < -1.5 {
                        c.th[i] = -1.5 - base
                        if c.om[i] < 0 { c.om[i] *= -0.15 }
                    }
                }
                let lo = c.rest[i] - spring.lim, hi = c.rest[i] + spring.lim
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
            let last = h.chain.acc[h.chain.n - 1], a = last.isNaN ? 0 : last
            for j in h.petals.indices {
                var p = h.petals[j]
                p.v += (-260 * p.o - 16 * p.v - a * 0.04 * (1 + p.st)) * dt
                p.o = clamp(p.o + p.v * dt, -0.6, 0.6)
                p.lv += (-300 * p.lift - 12 * p.lv) * dt
                p.lift = clamp(p.lift + p.lv * dt, -0.25, 0.5)
                h.petals[j] = p
            }
        }
        for f in fruits where f.vis {
            let c = f.branch, l = max(6, f.r * 1.1)
            let last = c.acc[c.n - 1]
            let throwAcc = c.bax + (last.isNaN ? 0 : last) * c.len * cos(c.ang[c.n - 1])
            f.pv += (-(rigGravity / l) * sin(f.psi) * 0.5 - 12 * f.pv - throwAcc * cos(f.psi) / l * 0.22) * dt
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
        let end = min(1, c.cutAt / c.len)
        c.beads.removeAll { b in
            if b.u >= end {
                let p = pointAt(c, end * c.len)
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

    /// `count` samples of x, y, angle along a chain, with the corners rounded off.
    func smooth(_ c: RigChain, _ d0: Double, _ d1: Double, _ count: Int) -> [Double] {
        let s = c.seg
        func angle(_ d: Double) -> Double {
            let f = d / s - 0.5, fi = floor(f)
            if !(fi >= 0) { return c.ang[0] }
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
}
