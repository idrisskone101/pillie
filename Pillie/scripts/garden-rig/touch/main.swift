import Foundation

// Scripted fingers against the Swift plant rig, measured. Usage: touch <GardenParts.bin> [slop]
// slop drops finger samples until the finger has moved that far from where it landed, in rig units,
// as a pan recognizer does before it begins. 40 rig units is a 10 pt pan on the wall.
let arguments = CommandLine.arguments
let parts = try PlantParts(contentsOf: URL(fileURLWithPath: arguments[1]))
let slop = arguments.count > 2 ? Double(arguments[2])! : 0
let kinds: [PlantKind] = [.daisy, .tulip, .sunflower, .tomato, .basil, .lettuce, .lavender, .strawberry, .rose, .mint]
let dt = 1.0 / 60, radius = 34.0

struct Sample { var at: Vec2; var down: Bool }

func tips(_ rig: PlantRig) -> [Vec2?] { rig.chains.map { $0.vis ? Vec2(x: $0.px[$0.n], y: $0.py[$0.n]) : nil } }

/// The part a finger lands on in each script: halfway out the longest leaf, else up the stalk.
func target(_ rig: PlantRig) -> (chain: RigChain, d: Double) {
    let leaves = rig.chains.filter { $0.vis && $0.isLeaf && $0.py[$0.n] < -40 }
    if let leaf = leaves.max(by: { $0.len < $1.len }) { return (leaf, leaf.len * 0.55) }
    let stem = rig.chains[0]
    return (stem, stem.len * 0.6)
}

func point(_ rig: PlantRig, _ c: RigChain, _ d: Double) -> Vec2 { let p = rig.pointAt(c, d); return Vec2(x: p.x, y: p.y) }

struct Measure { var follow = 0.0, gain = 0.0, kick = 0.0, swings = 0, settle = 0.0, grip = "", slipAt = 0.0 }

func run(_ kind: PlantKind, _ script: (Vec2, Vec2, PlantRig) -> [Sample?]) throws -> Measure {
    let rig = try PlantRig(kind: kind, parts: parts, growth: 4, dryness: 0)
    let rest = tips(rig)
    let (c, d) = target(rig)
    let at = point(rig, c, d)
    let a = rig.pointAt(c, d).a
    let across = Vec2(x: cos(a), y: sin(a))
    let samples = script(at, across, rig) + Array(repeating: nil, count: 240)
    var clock = 0.0, landed: Vec2?, delivered = false, previous: Vec2?, lift = -1
    var series: [[Vec2]] = []
    var r = Measure(), travel = 0.0, grabbed: Vec2?
    for (f, s) in samples.enumerated() {
        clock += dt
        var finger: RigFinger?
        if let s {
            if landed == nil { landed = s.at }
            let first = !delivered
            if !delivered, let l = landed, hypot(s.at.x - l.x, s.at.y - l.y) >= slop { delivered = true }
            if delivered {
                let v = previous.map { (s.at - $0) / dt } ?? .zero
                finger = RigFinger(position: s.at, velocity: v, radius: radius, landed: first)
                travel = max(travel, hypot(s.at.x - at.x, s.at.y - at.y))
                grabbed = s.at
            }
            previous = s.at
        } else if lift < 0, landed != nil {
            lift = f
            if let g = grabbed { r.follow = hypot(point(rig, c, d).x - g.x, point(rig, c, d).y - g.y) }
            switch rig.hold {
            case .holding(let g)?:
                // Held: the gap between the held spot and where the finger carries it.
                let p = point(rig, rig.chains[g.chain], g.distance), want = g.finger + g.offset
                r.follow = hypot(p.x - want.x, p.y - want.y)
                r.grip = "held"
            case .letGo?: r.grip = String(format: "slip after %.0f", r.slipAt)
            case .brushing?, nil: r.grip = "brush"
            }
        }
        let wasHolding: Bool
        if case .holding? = rig.hold { wasHolding = true } else { wasHolding = false }
        rig.step(dt: dt, time: clock, wind: 0, finger: finger)
        if wasHolding, case .letGo? = rig.hold { r.slipAt = travel }
        rig.pose()
        series.append(zip(tips(rig), rest).map { now, was in now.flatMap { n in was.map { n - $0 } } ?? .zero })
    }
    let mags = series.map { $0.map { hypot($0.x, $0.y) } }
    let contactPeak = mags[..<lift].flatMap { $0 }.max() ?? 0
    r.gain = contactPeak / max(travel, 8)
    // The tip that moves most after the finger lifts.
    let count = rest.count
    var best = 0, bestPeak = 0.0
    for i in 0..<count {
        let peak = mags[lift...].map { $0[i] }.max() ?? 0
        if peak > bestPeak { bestPeak = peak; best = i }
    }
    for f in (lift + 1)..<series.count {
        for i in 0..<count {
            let v = series[f][i] - series[f - 1][i]
            r.kick = max(r.kick, hypot(v.x, v.y) / dt)
        }
    }
    let track = series[lift...].map { $0[best] }
    let start = track.first!, sl = hypot(start.x, start.y)
    if sl > 1e-6 {
        let u = start / sl
        var sign = 1.0, lobes = [0.0]
        for p in track {
            let along = p.x * u.x + p.y * u.y
            if along * sign < 0 { sign = -sign; lobes.append(0) }
            lobes[lobes.count - 1] = max(lobes.last!, abs(along))
        }
        r.swings = lobes.dropFirst().filter { $0 > 0.05 * bestPeak && $0 > 1 }.count
    }
    var last = 0
    for (k, p) in track.enumerated() where hypot(p.x, p.y) > max(1, 0.05 * bestPeak) { last = k }
    r.settle = Double(last) * dt
    return r
}

func hold(_ at: Vec2, frames: Int) -> [Sample?] {
    (0..<frames).map { f in Sample(at: at + Vec2(x: sin(Double(f) * 0.7) * 1.5, y: cos(Double(f) * 0.9) * 1.5), down: f == 0) }
}
func line(from a: Vec2, by step: Vec2, frames: Int) -> [Sample?] {
    (0..<frames).map { f in Sample(at: a + step * Double(f), down: false) }
}

let scripts: [(String, (Vec2, Vec2, PlantRig) -> [Sample?])] = [
    ("press   (land on a leaf, hold 0.5 s, lift)", { at, _, _ in hold(at, frames: 30) }),
    ("nudge   (land, drift 12 pt across it, lift)", { at, n, _ in hold(at, frames: 4) + line(from: at, by: n * 2, frames: 25) }),
    ("pull    (land, drag 30 pt across, hold, lift)", { at, n, _ in
        let end = at + n * 120
        return hold(at, frames: 4) + line(from: at, by: n * 4, frames: 30) + hold(end, frames: 20)
    }),
    ("lift up (land, drag 25 pt upward, lift)", { at, _, _ in hold(at, frames: 4) + line(from: at, by: Vec2(x: 0, y: -4), frames: 25) }),
    ("ruffle  (fast sweep through the top, lift)", { _, _, rig in
        let top = (tips(rig).compactMap { $0?.y }.min() ?? -200) * 0.65
        return line(from: Vec2(x: -170, y: top), by: Vec2(x: 26, y: 0), frames: 14)
    }),
]

func f1(_ v: Double) -> String { String(format: "%6.1f", v) }
print("finger radius \(Int(radius)) rig units, slop \(Int(slop))")
print("follow: at lift, the gap between a held spot and the finger, else between the landed-on point and the finger")
print("grip: held, slip (the plant could not follow and the finger let go), or brush (landed in the air)")
print("gain: furthest any tip moved while touched / finger travel. kick: fastest tip after lift, rig/s")
print("swings: swings past rest after lift. settle: s until the most moved tip rests")
for (name, script) in scripts {
    print("\n\(name)")
    print("  plant        follow   gain   kick  swings settle  grip")
    var sums = (0.0, 0.0, 0.0, 0.0, 0.0)
    for kind in kinds {
        let r = try run(kind, script)
        print("  \(kind.rawValue.padding(toLength: 11, withPad: " ", startingAt: 0)) \(f1(r.follow)) \(f1(r.gain)) \(f1(r.kick))   \(r.swings)   \(String(format: "%5.2f", r.settle))  \(r.grip)")
        sums.0 += r.follow; sums.1 += r.gain; sums.2 += r.kick; sums.3 += Double(r.swings); sums.4 += r.settle
    }
    let n = Double(kinds.count)
    print("  mean        \(f1(sums.0 / n)) \(f1(sums.1 / n)) \(f1(sums.2 / n)) \(String(format: "%5.1f", sums.3 / n)) \(String(format: "%6.2f", sums.4 / n))")
}
