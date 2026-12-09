import Foundation

// MARK: Display list

extension PlantRig {
    /// Builds the display list, back to front, and keeps it in `items` for water and shears to test against.
    ///
    /// Call it once a frame, after the step. It is also where a drought takes leaves and petals: with
    /// `falling` they drop as loose pieces, without it they are simply gone.
    @discardableResult
    func pose(falling: Bool = true) -> [PoseItem] {
        let dry = dryness
        var list: [PoseItem] = []
        var back: [PoseItem] = [], tubes: [PoseItem] = [], thin: [PoseItem] = [], front: [PoseItem] = []
        for c in chains where c.vis {
            let shown = c.shown
            if case .leaf(let l) = c.kind {
                var bend = 0.0
                for i in 1..<c.n { bend += abs(c.th[i]) }
                let cap = max(3, dry)
                let leafDry = c.age.map { min(cap, dry + $0 * habit.ageK * min(1, dry)) } ?? dry
                let yellowsFromTip = habit.tip != 0 && c.age != nil && c.len > 40
                var leaf = PoseLeaf(part: l.part, spine: smooth(c, 0, c.len, 13), scale: c.sc, flip: l.flip,
                                    u1: min(1, c.cutAt / c.len), dryness: leafDry,
                                    tipDryness: yellowsFromTip ? min(cap, leafDry + habit.tip * min(1, dry)) : 0,
                                    length: c.len, bend: bend, chain: c.id)
                if dry > c.dropAt {
                    if !c.fell && falling && c.amt > 0.5 {
                        leaf.bend = 1
                        let vx = (random.next() - 0.5) * 24, spin = (random.next() - 0.5) * 2
                        drop([.leaf(leaf)], velocity: Vec2(x: vx, y: 8), spin: spin, light: true)
                    }
                    c.fell = true
                    continue
                }
                if c.fell {
                    c.fell = false
                    c.re = 0.05
                    continue
                }
                if c.z < 0 { back.append(.leaf(leaf)) } else { front.append(.leaf(leaf)) }
            } else {
                let tube = PoseItem.tube(PoseTube(samples: smooth(c, 0, shown, c.isStem ? 22 : 8), w0: c.w0,
                                                  w1: lerp(c.w0, c.w1, shown / c.len), dryness: dry, seed: c.seed,
                                                  colors: c.colors, cutEnd: c.cutAt < c.len, visible: shown, chain: c.id))
                if c.isStem { tubes.append(tube) } else { thin.append(tube) }
            }
        }
        if let root, rise > 0.5 {
            let scale = root.length / root.part.length
            list.append(.rigid(PoseRigid(part: root.part, position: Vec2(x: 0, y: 3 - rise), rotation: 0, sx: scale, sy: scale,
                                         dryness: dry, offsetX: -root.part.midX, floor: 3, chain: 0)))
        }
        list.append(contentsOf: back)
        list.append(contentsOf: thin)
        list.append(contentsOf: tubes)
        list.append(contentsOf: front)
        poseFruits(dry, into: &list)
        poseHeads(dry, falling: falling, into: &list)
        items = list
        return list
    }

    private func poseFruits(_ dry: Double, into list: inout [PoseItem]) {
        for (index, f) in fruits.enumerated() where f.vis {
            let c = f.branch, kit = f.kit, body = f.body, x = c.px[c.n], y = c.py[c.n]
            f.x = x
            f.y = y
            let bs = f.r / body.half, bw = (body.maxX - body.minX) / 2 * bs, bh = body.length * bs
            let sx = -sin(f.psi), sy = cos(f.psi)
            let cs = f.cap.map { bw * kit.capWidth / $0.half } ?? 0
            let st = f.cap.map { $0.length * cs * kit.capK } ?? 0
            let mid = kit.isBall ? f.r * 0.9 : bh * 0.5
            f.hr = kit.isBall ? f.r : (bw + bh * 0.5) * 0.5
            f.cx = x + sx * (st + mid)
            f.cy = y + sy * (st + mid)
            let shrivel = 1 - 0.1 * clamp(dry - 1.5, 0, 1) - 0.2 * clamp(dry - 3, 0, 1)
            list.append(.rigid(PoseRigid(part: body, position: Vec2(x: x + sx * st, y: y + sy * st), rotation: f.psi,
                                         sx: bs, sy: bs * shrivel, dryness: dry, ripeness: f.ripeness, unripe: kit.unripe,
                                         offsetX: -body.midX, owner: .fruitBody(index), chain: c.id)))
            if let cap = f.cap {
                list.append(.rigid(PoseRigid(part: cap, position: Vec2(x: x, y: y), rotation: f.psi, sx: cs, sy: cs,
                                             dryness: dry, offsetX: kit.isBall ? -cap.midX : 0, owner: .fruitCap(index),
                                             chain: c.id)))
            }
        }
    }

    private func poseHeads(_ dry: Double, falling: Bool, into list: inout [PoseItem]) {
        for (index, h) in heads.enumerated() where h.vis {
            let c = h.chain, kit = h.kit, tx = c.px[c.n], ty = c.py[c.n], ax = c.ang[c.n - 1] + h.tilt * h.open
            let r = h.radius, op = h.open
            let cx = tx + sin(ax) * r * kit.lift * op, cy = ty - cos(ax) * r * kit.lift * op
            h.x = cx + sin(ax) * r * kit.hit
            h.y = cy - cos(ax) * r * kit.hit
            h.rot = ax
            h.catchRadius = r * (0.5 + 0.5 * op) * (kit.hit != 0 ? 0.8 : 1)
            let droop = interp4([0, 0.1, 0.42, 0.78], dry), limp = 1 - 0.1 * dry
            var hi: [PoseItem] = [], lo: [PoseItem] = [], sep: [PoseItem] = []
            for s in h.sepals {
                let a = lerp(s.a, s.out, ramp(op, 0.1, 0.75))
                let sl = r * lerp(0.66, 0.40, op) * kit.sepalLength / s.part.length
                sep.append(.rigid(PoseRigid(part: s.part, position: Vec2(x: tx - sin(ax) * r * 0.04, y: ty + cos(ax) * r * 0.04),
                                            rotation: ax + a, sx: sl * lerp(1, 0.8, op), sy: sl, dryness: dry,
                                            owner: .head(index), chain: c.id)))
            }
            for j in h.petals.indices {
                var p = h.petals[j]
                if dry > p.dropAt && !p.gone {
                    p.gone = true
                    if op > 0.5 && falling { shedPetal(p, of: h, angle: ax, centre: Vec2(x: cx, y: cy)) }
                } else if dry < p.dropAt - 0.25 && p.gone {
                    p.gone = false
                }
                defer { h.petals[j] = p }
                if p.gone { continue }
                let o = ramp(op, p.st * 0.34, p.st * 0.34 + 0.66)
                let a = lerp(p.phi * 0.11, p.phi, o) + p.o * kit.jitter
                var wa = ax + a
                var fold = 1.0
                if droop > 0 {
                    var dd = Double.pi - wa
                    dd = atan2(sin(dd), cos(dd))
                    fold = 1 - droop * 0.5 * o * max(0, cos(wa))
                    wa += dd * droop * 0.4 * o
                }
                let len = r * lerp(0.58, 1, o) * p.len * (1 - p.lift) * limp * fold * kit.petalLength
                let r0 = r * lerp(0.03, kit.r0, o)
                let sy = len / p.part.length, sx = r * kit.petalWidth * p.wd / p.part.half
                p.tx = cx + sin(wa) * (r0 + len * 0.7)
                p.ty = cy - cos(wa) * (r0 + len * 0.7)
                let item = PoseItem.rigid(PoseRigid(part: p.part, position: Vec2(x: cx + sin(wa) * r0, y: cy - cos(wa) * r0),
                                                    rotation: wa, sx: sx * lerp(0.7, 1, o) * p.flip * (1 + p.lift * 0.3),
                                                    sy: sy, dryness: dry, ripeness: kit.bud == nil ? nil : ramp(op, 0.05, 0.7),
                                                    unripe: kit.bud, owner: .petal(head: index, petal: j), chain: c.id))
                if p.front { hi.append(item) } else { lo.append(item) }
            }
            let cup = PoseItem.cup(PoseCup(center: Vec2(x: tx, y: ty), radius: max(2.2, r * 0.16), dryness: dry, chain: c.id))
            if op < 0.45 {
                list.append(cup)
                list.append(contentsOf: lo)
                list.append(contentsOf: hi)
                list.append(contentsOf: sep)
                continue
            }
            list.append(contentsOf: sep)
            list.append(cup)
            list.append(contentsOf: lo)
            list.append(contentsOf: hi)
            if let centre = h.centre {
                let cs = r * kit.centreRadius * lerp(0.25, 1, ramp(op, 0.25, 0.9)) / centre.half
                list.append(.rigid(PoseRigid(part: centre, position: Vec2(x: cx, y: cy), rotation: ax, sx: cs, sy: cs,
                                             dryness: dry, owner: .head(index), chain: c.id)))
            }
            // A flower that has lost its petals leaves a seed pod.
            if let pod = h.pod {
                let pk = ramp(dry, 1.9, 2.9)
                if pk > 0.02 {
                    let ps = r * kit.podLength * (0.35 + 0.65 * pk) / pod.length
                    list.append(.rigid(PoseRigid(part: pod, position: Vec2(x: tx, y: ty), rotation: ax, sx: ps, sy: ps,
                                                 dryness: max(0, dry - 2.2), owner: .head(index), chain: c.id)))
                }
            }
        }
    }

    private func shedPetal(_ p: RigHead.Petal, of h: RigHead, angle ax: Double, centre: Vec2) {
        let kit = h.kit, r = h.radius, wa = ax + p.phi
        let item = PoseRigid(part: p.part, position: Vec2(x: centre.x + sin(wa) * r * kit.r0, y: centre.y - cos(wa) * r * kit.r0),
                             rotation: wa, sx: r * kit.petalWidth * p.wd / p.part.half * p.flip,
                             sy: r * p.len * kit.petalLength / p.part.length, dryness: 2.4, chain: h.chain.id)
        let hull = [Vec2(x: centre.x + sin(wa) * r * 0.8, y: centre.y - cos(wa) * r * 0.8),
                    Vec2(x: centre.x + sin(wa) * r * 0.3, y: centre.y - cos(wa) * r * 0.3)]
        let vx = (random.next() - 0.5) * 30
        drop([.rigid(item)], hull: hull, velocity: Vec2(x: vx, y: 10), spin: 0, light: true)
    }
}

// MARK: What sits around the plant

extension PlantRig {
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
        return (0..<7).map { i in
            let n = Double(i)
            let r = (2.2 + hash01(n * 5.1) * 2.6) * k
            return SoilCrumb(center: Vec2(x: (hash01(n + 117) - 0.5) * 30 * k, y: 1 + hash01(n * 2.3) * 4),
                             radius: r, dark: i % 3 != 0)
        }
    }

    /// The seed, bulb or young plant, sinking into the soil as the plant comes up.
    var startMark: StartMark? {
        let fade = startKit.keeps ? ramp(growth, 0.8, 1.35) : ramp(growth, 0.5, 0.95)
        guard 1 - fade >= 0.02 else { return nil }
        let height = startKit.size, scale = height / (start.maxY - start.minY)
        let down = height * (startKit.nest + (startKit.sink - startKit.nest) * ramp(growth, 0.1, 0.7))
        return StartMark(part: start, opacity: 1 - fade, center: Vec2(x: 0, y: 2.5 - height / 2 + down), scale: scale)
    }

    var caneMark: CaneMark? {
        guard let cane else { return nil }
        let k = ramp(growth, cane.on.lowerBound, cane.on.upperBound)
        guard k >= 0.02 else { return nil }
        let base = Vec2(x: cane.dx, y: 2), height = cane.height * k
        var ties: [Vec2] = []
        var d = 34.0
        while d < height - 6 {
            ties.append(Vec2(x: base.x + d * cane.lean, y: base.y - d))
            d += 46
        }
        return CaneMark(base: base, top: Vec2(x: base.x + height * cane.lean, y: base.y - height), width: 3.6, ties: ties)
    }
}
