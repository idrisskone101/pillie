import Foundation

// Prints the same numbers as js-reference.mjs, from the Swift rig. Usage: main <cases.json> <GardenParts.bin>
let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: swift-dump <cases.json> <GardenParts.bin>\n".utf8))
    exit(2)
}

struct Spec: Decodable {
    struct Settle: Decodable { var growth: [Double]; var dryness: [Double] }
    struct Impulse: Decodable { var growth: Double; var dryness: Double; var j: [Double]; var steps: Int; var dt: Double }
    struct Grow: Decodable { var from: [Double]; var to: [Double]; var frames: Int; var dt: Double }
    struct Idle: Decodable { var growth: [Double]; var dryness: [Double]; var frames: Int; var dt: Double }
    struct Drought: Decodable { var growth: Double; var from: Double; var to: Double; var frames: Int; var dt: Double }
    struct Wind: Decodable { var growth: Double; var dryness: Double; var frames: Int; var dt: Double }
    struct Finger: Decodable {
        var growth: Double; var dryness: Double; var frames: Int; var dt: Double; var radius: Double
        var from: [Double]; var to: [Double]
    }
    struct Water: Decodable {
        var growth: Double; var dryness: Double; var frames: Int; var dt: Double
        var soil: [Double]; var potWidth: Double; var shelfY: Double; var seed: Int64
        var emitFrames: Int; var spread: [Double]; var y: Double; var velocity: [Double]; var radius: Double
    }
    struct Cut: Decodable {
        struct One: Decodable { var name: String; var chain: Int?; var fruit: Int?; var leaf: Int?; var at: Double }
        var growth: Double; var dryness: [Double]; var floor: Double; var dt: Double
        var fallFrames: Int; var regrowFrames: Int; var cuts: [String: [One]]
    }
    var species: [String]
    var settle: Settle
    var impulse: Impulse
    var grow: Grow
    var idle: Idle
    var drought: Drought
    var wind: Wind
    var finger: Finger
    var water: Water
    var cut: Cut
}

// Two plants the app does not ship yet, to prove the parts of the engine daisy and tomato never reach:
// a bulb's habit and shoot, petals placed by hand, bud colours, a swelling root and another leaflet kit.
enum Extra {
    static let tulipHead = HeadKit(
        count: 5, petals: ["tuP2", "tuP2", "tuP3", "tuP3", "tuP1"], petalWidth: 0.37, sepals: [], sepalAngles: [],
        lift: 0, r0: 0, petalLength: 0.98, jitter: 0.5, hit: 0.5,
        placed: [.init(phi: -0.46, front: false, flip: 1, width: 0.74), .init(phi: 0.46, front: false, flip: -1, width: 0.74),
                 .init(phi: -0.2, front: false, flip: 1, width: 0.62), .init(phi: 0.2, front: false, flip: -1, width: 0.62),
                 .init(phi: 0, front: true, flip: 1, width: 1.04)],
        bud: UnripeColor(id: "tu", lo: .init(r: 122, g: 150, b: 52), hi: .init(r: 206, g: 216, b: 128), mid: nil)
    )

    static func tulip(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 10, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#86a558", light: "#b4c98a", shade: "#63843c")
        let s0 = b.stem(lengths: [0, 8, 66, 150, 190], lean: 0.03, curve: 0.07, w0: 6, w1: 4.8, f: 1.5, colors: g)
        b.head(on: s0, kit: tulipHead, size: 1.16, bud: 2.2...3.0, opening: 3.15...3.95, tilt: 0.04)
        let s1 = b.stem(lengths: [0, 0, 36, 112, 154], lean: 0.27, curve: 0.10, w0: 5.4, w1: 4.3, f: 1.7, dx: 6, colors: g)
        b.head(on: s1, kit: tulipHead, size: 1.02, bud: 2.5...3.2, opening: 3.3...3.98, tilt: 0.1)
        let s2 = b.stem(lengths: [0, 0, 26, 90, 124], lean: -0.30, curve: -0.08, w0: 5.2, w1: 4.1, f: 1.8, dx: -6, colors: g)
        b.head(on: s2, kit: tulipHead, size: 0.94, bud: 2.7...3.3, opening: 3.4...4.0, tilt: -0.12)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ st: RigChain, _ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double,
                _ on: ClosedRange<Double>, z: Double = -1, n: Int = 4, curl: Double = 0.5, flip: Double? = nil) {
            b.leaf(on: st, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: n,
                   curl: curl, f: 3.1, flip: flip ?? side * 0.8)
        }
        lf(s0, "tuL1", 4, -1, -0.34, 122, 1.1...2.5)
        lf(s0, "tuL2", 5, 1, 0.4, 108, 1.25...2.6)
        lf(s1, "tuL1", 4, 1, 0.3, 96, 1.9...2.9, z: 1)
        lf(s2, "tuL2", 4, -1, -0.32, 82, 1.8...2.8, z: 1)
        lf(s0, "tuL3", 7, 1, 0.8, 62, 1.5...2.4, n: 3, curl: 0.4, flip: 0.7)
        lf(s0, "tuL3", 7, -1, -0.85, 56, 1.6...2.5, n: 3, curl: 0.4, flip: -0.7)
        return b
    }

    static let frond = [
        Leaflet(part: "caF2", frac: 0.3, side: -1, a0: -1.0, length: 34), Leaflet(part: "caF1", frac: 0.3, side: 1, a0: 0.98, length: 34),
        Leaflet(part: "caF1", frac: 0.5, side: -1, a0: -0.92, length: 33), Leaflet(part: "caF2", frac: 0.5, side: 1, a0: 0.9, length: 33),
        Leaflet(part: "caF5", frac: 0.68, side: -1, a0: -0.84, length: 28), Leaflet(part: "caF3", frac: 0.68, side: 1, a0: 0.82, length: 30),
        Leaflet(part: "caF6", frac: 0.85, side: -1, a0: -0.76, length: 19), Leaflet(part: "caF6", frac: 0.85, side: 1, a0: 0.76, length: 19),
        Leaflet(part: "caF4", frac: 1, side: 0, a0: 0.04, length: 26),
    ]
    static let frondSmall = [
        Leaflet(part: "caF6", frac: 0.42, side: -1, a0: -1.0, length: 19), Leaflet(part: "caF6", frac: 0.42, side: 1, a0: 1.0, length: 19),
        Leaflet(part: "caF5", frac: 0.7, side: -1, a0: -0.85, length: 20), Leaflet(part: "caF3", frac: 0.7, side: 1, a0: 0.85, length: 21),
        Leaflet(part: "caF1", frac: 1, side: 0, a0: 0.04, length: 26),
    ]

    static func carrot(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 37, start: .seeds, sprout: .grass, habit: .soft)
        let cr = b.stem(lengths: [0, 22, 12, 10, 10], lean: 0, curve: 0, w0: 6.5, w1: 5.5, f: 2.6, n: 3, kink: 0)
        b.root = RigRoot(part: b.part("caRoot"), length: 82, up: 46, on: 2.7...3.9)
        b.sprouts(on: cr, off: 1.3...1.9)
        func fr(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>, z: Double = 1, kit: [Leaflet] = frond) {
            b.compound(on: cr, at: .distance(5), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, z: z, kit: kit,
                       w0: 2.3, w1: 1.5, f: 3.2)
        }
        fr(-0.05, 128, 1.1...2.3, z: -1)
        fr(-0.36, 112, 1.25...2.4, z: -1)
        fr(0.32, 116, 1.4...2.5, z: -1)
        fr(-0.66, 92, 1.8...2.8)
        fr(0.62, 96, 1.9...2.9)
        fr(-0.98, 62, 2.3...3.2, kit: frondSmall)
        fr(0.95, 66, 2.4...3.3, kit: frondSmall)
        fr(0.12, 100, 2.6...3.5)
        return b
    }
}

func r5(_ v: Double) -> Double { (v * 1e5).rounded() / 1e5 }
func tri(_ a: [Double], _ k: Int) -> [Double] { [r5(a[k * 3]), r5(a[k * 3 + 1]), r5(a[k * 3 + 2])] }

func dump(_ rig: PlantRig, items: [PoseItem]) -> [String: Any] {
    var counts: [String: Int] = [:]
    var list: [[String: Any]] = []
    for item in items {
        switch item {
        case .tube(let t):
            counts["tube", default: 0] += 1
            list.append(["t": "tube", "a": tri(t.samples, 0), "b": tri(t.samples, t.count >> 1), "c": tri(t.samples, t.count - 1),
                         "w0": r5(t.w0), "w1": r5(t.w1), "cutEnd": t.cutEnd])
        case .leaf(let l):
            counts["bent", default: 0] += 1
            list.append(["t": "bent", "part": l.part.name, "a": tri(l.spine, 0), "b": tri(l.spine, 6), "c": tri(l.spine, 12),
                         "sc": r5(l.scale), "bend": r5(l.bend), "u1": r5(l.u1), "dry": r5(l.dryness), "tipDry": r5(l.tipDryness)])
        case .cup(let c):
            counts["cup", default: 0] += 1
            list.append(["t": "cup", "x": r5(c.center.x), "y": r5(c.center.y), "r": r5(c.radius)])
        case .rigid(let r):
            let kind = r.floor == nil ? "rigid" : "root"
            counts[kind, default: 0] += 1
            list.append(["t": kind, "part": r.part.name, "x": r5(r.position.x), "y": r5(r.position.y), "rot": r5(r.rotation),
                         "sx": r5(r.sx), "sy": r5(r.sy), "dry": r5(r.dryness)])
        }
    }
    let chains: [[String: Any]] = rig.chains.map { c in
        c.vis ? ["vis": true, "tip": [r5(c.px[c.n]), r5(c.py[c.n])], "ang": r5(c.ang[c.n - 1]), "len": r5(c.len)] : ["vis": false]
    }
    let heads: [[String: Any]] = rig.heads.map { h in
        h.vis ? ["vis": true, "x": r5(h.x), "y": r5(h.y), "rot": r5(h.rot), "R": r5(h.radius), "open": r5(h.open)] : ["vis": false]
    }
    let fruits: [[String: Any]] = rig.fruits.map { f in
        f.vis ? ["vis": true, "x": r5(f.x), "y": r5(f.y), "r": r5(f.r), "rp": r5(f.ripeness), "psi": r5(f.psi)] : ["vis": false]
    }
    let loose: [[String: Any]] = rig.loose.map {
        ["x": r5($0.position.x), "y": r5($0.position.y), "rot": r5($0.angle), "alpha": r5($0.opacity)]
    }
    return ["chains": chains, "heads": heads, "fruits": fruits, "counts": counts, "items": list,
            "water": r5(rig.water), "wet": r5(rig.wet), "beads": rig.chains.map(\.beads.count), "loose": loose]
}

func dump(_ rig: PlantRig) -> [String: Any] { dump(rig, items: rig.pose(falling: false)) }

do {
    let spec = try JSONDecoder().decode(Spec.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1])))
    let parts = try PlantParts(contentsOf: URL(fileURLWithPath: arguments[2]))
    var out: [String: Any] = [:]
    func fmt(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(v) }
    func make(_ kind: String, _ growth: Double, _ dryness: Double) throws -> PlantRig {
        switch kind {
        case "tulip": try PlantRig(body: Extra.tulip(parts: parts), growth: growth, dryness: dryness)
        case "carrot": try PlantRig(body: Extra.carrot(parts: parts), growth: growth, dryness: dryness)
        default: try PlantRig(species: PlantSpecies(rawValue: kind)!, parts: parts, growth: growth, dryness: dryness)
        }
    }

    for kind in spec.species {
        for g in spec.settle.growth {
            for d in spec.settle.dryness {
                out["settle \(kind) g\(fmt(g)) d\(fmt(d))"] = dump(try make(kind, g, d))
            }
        }

        do {
            let s = spec.impulse, rig = try make(kind, s.growth, s.dryness)
            let stem = rig.chains[0]
            rig.impulse(stem, stem.len, s.j[0], s.j[1])
            for _ in 0..<(s.steps / 4) { rig.step(dt: s.dt * 4, time: 0, wind: 0) }
            out["impulse \(kind)"] = dump(rig)
        }

        do {
            let s = spec.grow, rig = try make(kind, s.from[0], s.from[1])
            rig.growthTarget = s.to[0]
            rig.drynessTarget = s.to[1]
            var clock = 0.0
            for _ in 0..<s.frames {
                clock += s.dt
                rig.step(dt: s.dt, time: clock, wind: 0)
                rig.pose()
            }
            out["grow \(kind)"] = dump(rig, items: rig.items)
        }

        for g in spec.idle.growth {
            for d in spec.idle.dryness {
                let s = spec.idle, rig = try make(kind, g, d)
                var clock = 0.0
                for _ in 0..<s.frames {
                    clock += s.dt
                    rig.step(dt: s.dt, time: clock, wind: 0)
                    rig.pose()
                }
                out["idle \(kind) g\(fmt(g)) d\(fmt(d))"] = dump(rig, items: rig.items)
            }
        }

        do {
            let s = spec.drought, rig = try make(kind, s.growth, s.from)
            rig.drynessTarget = s.to
            var clock = 0.0, fell = 0
            for _ in 0..<s.frames {
                clock += s.dt
                rig.step(dt: s.dt, time: clock, wind: 0, floor: spec.cut.floor)
                let before = rig.loose.count
                rig.pose()
                fell += rig.loose.count - before
            }
            var d = dump(rig, items: rig.items)
            d["fell"] = fell
            out["drought \(kind)"] = d
        }

        do {
            let s = spec.finger, rig = try make(kind, s.growth, s.dryness)
            var clock = 0.0, previous = Vec2.zero, touchFrames = 0
            for f in 0..<s.frames {
                clock += s.dt
                let u = Double(f) / Double(s.frames - 1)
                let p = Vec2(x: s.from[0] + (s.to[0] - s.from[0]) * u, y: s.from[1] + (s.to[1] - s.from[1]) * u)
                let v = f == 0 ? Vec2.zero : (p - previous) / s.dt
                previous = p
                if rig.step(dt: s.dt, time: clock, wind: 0, finger: RigFinger(position: p, velocity: v, radius: s.radius)) {
                    touchFrames += 1
                }
                rig.pose()
            }
            var d = dump(rig, items: rig.items)
            d["touchFrames"] = touchFrames
            out["finger \(kind)"] = d
        }

        do {
            let s = spec.water, rig = try make(kind, s.growth, s.dryness)
            let at = RigPlacement(soil: Vec2(x: s.soil[0], y: s.soil[1]), scale: 1, potWidth: s.potWidth, shelfY: s.shelfY)
            let water = GardenWater(seed: s.seed)
            var clock = 0.0, patters = 0
            for f in 0..<s.frames {
                clock += s.dt
                if f < s.emitFrames {
                    let u = Double(f) / Double(s.emitFrames - 1)
                    water.emit(at: Vec2(x: s.soil[0] + s.spread[0] + (s.spread[1] - s.spread[0]) * u, y: s.soil[1] + s.y),
                               velocity: Vec2(x: s.velocity[0], y: s.velocity[1]), radius: s.radius)
                }
                rig.step(dt: s.dt, time: clock, wind: 0)
                patters += water.step(dt: s.dt, time: clock, plants: [(rig, at)], shelves: [at.shelfY + 3]).patters
                rig.pose()
            }
            var d = dump(rig, items: rig.items)
            d["heads"] = [Any]()
            d["fruits"] = [Any]()
            d["items"] = [Any]()
            d["drops"] = water.drops.count
            d["fx"] = water.specks.count
            d["patters"] = patters
            out["water \(kind)"] = d
        }

        do {
            let s = spec.wind, rig = try make(kind, s.growth, s.dryness)
            var clock = 0.0
            for _ in 0..<s.frames {
                clock += s.dt
                rig.step(dt: s.dt, time: clock, wind: 1)
                rig.pose()
            }
            out["wind \(kind)"] = dump(rig, items: rig.items)
        }

        let s = spec.cut
        for dryness in s.dryness {
            for one in s.cuts[kind] ?? [] {
                func cut(_ rig: PlantRig) -> Bool {
                    if let index = one.leaf {
                        let leaves = rig.items.compactMap { if case .leaf(let l) = $0 { l } else { nil } }
                        return rig.cutLeaf(leaves[index], at: one.at)
                    }
                    let c = one.fruit.map { rig.fruits[$0].branch } ?? rig.chains[one.chain!]
                    return rig.cutChain(c, at: one.at * c.len)
                }
                let name = "\(kind) \(one.name) d\(fmt(dryness))"
                do {
                    let rig = try make(kind, s.growth, dryness)
                    let did = cut(rig)
                    rig.loose = []
                    rig.update(dt: s.dt)
                    rig.relax()
                    var d = dump(rig)
                    d["did"] = did
                    out["cut \(name)"] = d
                }
                do {
                    let rig = try make(kind, s.growth, dryness)
                    _ = cut(rig)
                    var clock = 0.0
                    for _ in 0..<s.fallFrames {
                        clock += s.dt
                        rig.step(dt: s.dt, time: clock, wind: 0, floor: s.floor)
                        rig.pose()
                    }
                    out["fall \(name)"] = dump(rig, items: rig.items)
                    rig.regrow()
                    for _ in 0..<s.regrowFrames {
                        clock += s.dt
                        rig.step(dt: s.dt, time: clock, wind: 0, floor: s.floor)
                        rig.pose()
                    }
                    out["regrow \(name)"] = dump(rig, items: rig.items)
                }
            }
        }
    }

    var fills: Set<String> = ["#8ea83a", "#b9c95c", "#6c8a2a", "#e3e9a8", "#d8b968"]
    for name in parts.names { for layer in parts.layers(of: try parts.part(named: name)) where !layer.isInk { fills.insert(layer.fill) } }
    var colors: [String: String] = [:]
    let raws: [UnripeColor?] = [nil, Extra.tulipHead.bud,
                                UnripeColor(id: "st", lo: .init(r: 176, g: 190, b: 92), hi: .init(r: 244, g: 242, b: 206), mid: .init(r: 246, g: 170, b: 130))]
    for (n, hex) in fills.sorted().enumerated() {
        for step in 0...32 {
            let d = Double(step) * 0.125
            for raw in raws {
                for ripeness in [nil, 0, 0.3, 0.6, 1] as [Double?] {
                    if raw != nil && (ripeness == nil || n % 40 != 0 || step % 4 != 0) { continue }
                    if raw == nil && ripeness != nil && !["#fc4a27", "#f22412", "#fd6843", "#fdd4c9", "#f5ede9"].contains(hex) { continue }
                    let c = PlantColor.paint(hex, dryness: d, ripeness: ripeness, unripe: raw)
                    colors["\(hex)|\(fmt(d))|\(ripeness.map(fmt) ?? "null")|\(raw?.id ?? "")"] = "rgb(\(Int(c.r)),\(Int(c.g)),\(Int(c.b)))"
                }
            }
        }
    }
    out["colors"] = colors
    let data = try JSONSerialization.data(withJSONObject: out, options: [.sortedKeys])
    FileHandle.standardOutput.write(data)
} catch {
    FileHandle.standardError.write(Data("swift-dump failed: \(error)\n".utf8))
    exit(1)
}
