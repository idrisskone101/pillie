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
        guard let kind = PlantKind(rawValue: kind) else { throw PlantPartsError.malformed("cases.json", "no plant named \(kind)") }
        return try PlantRig(kind: kind, parts: parts, growth: growth, dryness: dryness)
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
                               velocity: Vec2(x: s.velocity[0], y: s.velocity[1]), radius: s.radius, shelf: 0)
                }
                rig.step(dt: s.dt, time: clock, wind: 0)
                patters += water.step(dt: s.dt, plants: [GardenWater.Plant(rig: rig, at: at, shelf: 0)], shelves: [at.shelfY + 3]).landings.count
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
    let raws: [UnripeColor?] = [nil, HeadKit.tulip.bud, FruitKit.strawberry.unripe]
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
