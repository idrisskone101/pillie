import Foundation

/// A cut or fallen piece: one stiff body that falls, tumbles and lands on what sticks out, then fades.
struct LoosePiece {
    /// What it looked like the moment it came loose, in rig space.
    let items: [PoseItem]
    /// The point of `items` the body turns about.
    let origin: Vec2
    var position: Vec2
    var angle = 0.0
    var velocity: Vec2
    var spin: Double
    var opacity = 1.0

    fileprivate let inertia: Double
    /// Points on its outline, about `origin`.
    fileprivate let hull: [Vec2]
    fileprivate let span: Double
    /// Thin things: air pushes hard on the flat side, so they slip sideways and rock.
    fileprivate let light: Bool
    /// The radius of a round fruit, which bounces a little and then rolls. 0 for anything else.
    fileprivate let ball: Double
    fileprivate let phase: Double
    fileprivate var age = 0.0
    fileprivate var calm = 0.0
    fileprivate var rest = 0.0
}

extension PlantRig {
    /// Lets `items` go as one loose piece. `hull` is its outline; left out, it is read off the items.
    func drop(_ items: [PoseItem], hull given: [Vec2]? = nil, centre: Vec2? = nil, velocity: Vec2, spin: Double,
              light: Bool = false, ball: Double = 0) {
        let points = given ?? outline(of: items)
        guard !points.isEmpty else { return }
        var middle = points.reduce(Vec2.zero, +) / Double(points.count)
        if let centre { middle = centre }
        let hull = points.map { $0 - middle }
        let inertia = hull.reduce(0) { $0 + $1.x * $1.x + $1.y * $1.y } / Double(hull.count) + 20
        let span = 2 * hull.reduce(0) { max($0, ($1.x * $1.x + $1.y * $1.y).squareRoot()) }
        loose.append(LoosePiece(items: items, origin: middle, position: middle, velocity: velocity, spin: spin,
                                inertia: inertia, hull: hull, span: span, light: light, ball: ball,
                                phase: random.next() * 6))
    }

    private func outline(of items: [PoseItem]) -> [Vec2] {
        var points: [Vec2] = []
        for item in items {
            switch item {
            case .tube(let t):
                for k in stride(from: 0, to: t.count, by: 3) { points.append(Vec2(x: t.samples[k * 3], y: t.samples[k * 3 + 1])) }
                points.append(Vec2(x: t.samples[(t.count - 1) * 3], y: t.samples[(t.count - 1) * 3 + 1]))
            case .leaf(let l):
                let from = Int((l.u0 * 12).rounded()), to = Int((l.u1 * 12).rounded())
                for k in stride(from: from, through: to, by: 3) { points.append(Vec2(x: l.spine[k * 3], y: l.spine[k * 3 + 1])) }
            case .rigid(let r):
                switch r.owner {
                case .petal(let head, let petal):
                    let p = heads[head].petals[petal]
                    points.append(Vec2(x: p.tx, y: p.ty))
                case .fruitBody(let index):
                    let f = fruits[index]
                    for a in 0..<6 {
                        points.append(Vec2(x: f.cx + cos(Double(a) * 1.047) * f.hr, y: f.cy + sin(Double(a) * 1.047) * f.hr))
                    }
                case .plain, .head, .fruitCap:
                    continue
                }
            case .cup:
                continue
            }
        }
        return points
    }

    func stepLoose(dt: Double, floor gy: Double) {
        guard !loose.isEmpty else { return }
        for index in loose.indices {
            var f = loose[index]
            defer { loose[index] = f }
            f.age += dt
            if f.rest > 0 {
                f.rest += dt
                if f.rest > 1.3 { f.opacity = max(0, 1 - (f.rest - 1.3) / 0.5) }
                continue
            }
            if f.light {
                let tx = cos(f.angle), ty = sin(f.angle)
                let vt = f.velocity.x * tx + f.velocity.y * ty, vn = -f.velocity.x * ty + f.velocity.y * tx
                f.velocity.x += (-1.1 * vt * tx + 7.5 * vn * ty) * dt
                f.velocity.y += (rigGravity * 0.42 - 1.1 * vt * ty - 7.5 * vn * tx) * dt
                f.spin += (-2.6 * f.spin + 0.055 * vt * vn + sin(f.age * 5 + f.phase) * 1.2) * dt
            } else {
                f.velocity.y += rigGravity * dt
                f.velocity.x *= 1 - 0.4 * dt
                f.spin *= 1 - 0.5 * dt
            }
            f.position = f.position + f.velocity * dt
            f.angle += f.spin * dt
            if f.ball > 0 {
                if f.position.y + f.ball > gy {
                    f.position.y = gy - f.ball
                    if f.velocity.y > 0 { f.velocity.y = f.velocity.y > 70 ? -0.36 * f.velocity.y : 0 }
                    f.velocity.x *= 1 - 1.6 * dt
                    f.spin += (f.velocity.x / f.ball - f.spin) * min(1, dt * 14)
                    f.calm = abs(f.velocity.x) < 7 && f.velocity.y == 0 ? f.calm + dt : 0
                    if f.calm > 0.3 { f.rest = 0.001 }
                }
            } else {
                land(&f, dt: dt, floor: gy)
            }
            if abs(f.position.x) > 300 || f.age > 7 { f.opacity = 0 }
        }
        loose.removeAll { $0.opacity <= 0 }
    }

    /// Only the lowest point pushes back.
    private func land(_ f: inout LoosePiece, dt: Double, floor gy: Double) {
        let c = cos(f.angle), s = sin(f.angle)
        var deep = 0.0, bx = 0.0, by = 0.0, lo = 1e9, hi = -1e9
        for p in f.hull {
            let rx = p.x * c - p.y * s, ry = p.x * s + p.y * c, d = f.position.y + ry - gy
            if d > -4 {
                lo = min(lo, rx)
                hi = max(hi, rx)
            }
            if d > deep {
                deep = d
                bx = rx
                by = ry
            }
        }
        guard deep > 0 else { return }
        f.position.y -= deep
        let vpx = f.velocity.x - f.spin * by, vpy = f.velocity.y + f.spin * bx
        if vpy > 0 {
            let e = f.light ? 0 : 0.12, jn = -(1 + e) * vpy / (1 + bx * bx / f.inertia)
            f.velocity.y += jn
            f.spin += bx * jn / f.inertia
            let jt = clamp(-vpx / (1 + by * by / f.inertia), -0.7 * abs(jn), 0.7 * abs(jn))
            f.velocity.x += jt
            f.spin += -by * jt / f.inertia
        }
        f.velocity.x *= 1 - 6 * dt
        f.spin *= 1 - 2.2 * dt
        if f.light {
            f.velocity.x *= 0.8
            f.spin *= 0.8
        }
        let flat = hi - lo > f.span * 0.3 || f.light || f.age > 4.5
        let speed = abs(f.velocity.x) + abs(f.velocity.y) + abs(f.spin) * 24
        f.calm = speed < 60 && flat ? f.calm + dt : 0
        if f.calm > 0.25 || (f.light && f.calm > 0.05) { f.rest = 0.001 }
    }
}
