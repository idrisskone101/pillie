import Foundation

// Prints the same numbers as js-reference.mjs, from the Swift rig. Usage: main <cases.json> <GardenParts.json>
let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write(Data("usage: swift-dump <cases.json> <GardenParts.json>\n".utf8))
    exit(2)
}

struct Spec: Decodable {
    struct Settle: Decodable { var species: [PlantSpecies]; var growth: [Double]; var dryness: [Double] }
    struct Impulse: Decodable { var growth: Double; var dryness: Double; var j: [Double]; var steps: Int; var dt: Double }
    struct Grow: Decodable { var from: [Double]; var to: [Double]; var frames: Int; var dt: Double }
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
    var settle: Settle
    var impulse: Impulse
    var grow: Grow
    var wind: Wind
    var finger: Finger
    var water: Water
}

func r5(_ v: Double) -> Double { (v * 1e5).rounded() / 1e5 }
func tri(_ a: [Double], _ k: Int) -> [Double] { [r5(a[k * 3]), r5(a[k * 3 + 1]), r5(a[k * 3 + 2])] }

func dump(_ rig: PlantRig) -> [String: Any] {
    let items = rig.pose()
    var counts: [String: Int] = [:]
    var list: [[String: Any]] = []
    for item in items {
        switch item {
        case .tube(let t):
            counts["tube", default: 0] += 1
            list.append(["t": "tube", "a": tri(t.samples, 0), "b": tri(t.samples, t.count >> 1), "c": tri(t.samples, t.count - 1),
                         "w0": r5(t.w0), "w1": r5(t.w1)])
        case .leaf(let l):
            counts["bent", default: 0] += 1
            list.append(["t": "bent", "part": l.part.key, "a": tri(l.spine, 0), "b": tri(l.spine, 6), "c": tri(l.spine, 12),
                         "sc": r5(l.scale), "bend": r5(l.bend)])
        case .cup(let c):
            counts["cup", default: 0] += 1
            list.append(["t": "cup", "x": r5(c.center.x), "y": r5(c.center.y), "r": r5(c.radius)])
        case .rigid(let r):
            counts["rigid", default: 0] += 1
            list.append(["t": "rigid", "part": r.part.key, "x": r5(r.position.x), "y": r5(r.position.y), "rot": r5(r.rotation),
                         "sx": r5(r.sx), "sy": r5(r.sy)])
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
    return ["chains": chains, "heads": heads, "fruits": fruits, "counts": counts, "items": list,
            "water": r5(rig.water), "wet": r5(rig.wet), "beads": rig.chains.map(\.beads.count)]
}

do {
    let spec = try JSONDecoder().decode(Spec.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1])))
    let parts = try PlantParts(contentsOf: URL(fileURLWithPath: arguments[2]))
    var out: [String: Any] = [:]
    func fmt(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(v) }

    for species in spec.settle.species {
        for g in spec.settle.growth {
            for d in spec.settle.dryness {
                let rig = PlantRig(species: species, parts: parts, growth: g, dryness: d)
                out["settle \(species.rawValue) g\(fmt(g)) d\(fmt(d))"] = dump(rig)
            }
        }

        do {
            let s = spec.impulse, rig = PlantRig(species: species, parts: parts, growth: s.growth, dryness: s.dryness)
            let stem = rig.chains[0]
            rig.impulse(stem, stem.len, s.j[0], s.j[1])
            for _ in 0..<(s.steps / 4) { rig.step(dt: s.dt * 4, time: 0, wind: 0) }
            out["impulse \(species.rawValue)"] = dump(rig)
        }

        do {
            let s = spec.grow, rig = PlantRig(species: species, parts: parts, growth: s.from[0], dryness: s.from[1])
            rig.growthTarget = s.to[0]
            rig.drynessTarget = s.to[1]
            var clock = 0.0
            for _ in 0..<s.frames {
                clock += s.dt
                rig.step(dt: s.dt, time: clock, wind: 0)
            }
            out["grow \(species.rawValue)"] = dump(rig)
        }

        do {
            let s = spec.finger, rig = PlantRig(species: species, parts: parts, growth: s.growth, dryness: s.dryness)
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
            var d = dump(rig)
            d["touchFrames"] = touchFrames
            out["finger \(species.rawValue)"] = d
        }

        do {
            let s = spec.water, rig = PlantRig(species: species, parts: parts, growth: s.growth, dryness: s.dryness)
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
            var d = dump(rig)
            d["heads"] = [Any]()
            d["fruits"] = [Any]()
            d["items"] = [Any]()
            d["drops"] = water.drops.count
            d["fx"] = water.specks.count
            d["patters"] = patters
            out["water \(species.rawValue)"] = d
        }

        do {
            let s = spec.wind, rig = PlantRig(species: species, parts: parts, growth: s.growth, dryness: s.dryness)
            var clock = 0.0
            for _ in 0..<s.frames {
                clock += s.dt
                rig.step(dt: s.dt, time: clock, wind: 1)
            }
            out["wind \(species.rawValue)"] = dump(rig)
        }
    }
    var fills: Set<String> = ["#8ea83a", "#b9c95c", "#6c8a2a"]
    for name in PartName.allCases { for layer in parts[name].layers where !layer.isInk { fills.insert(layer.fill) } }
    var colors: [String: String] = [:]
    for hex in fills.sorted() {
        for step in 0...24 {
            let d = Double(step) * 0.125
            for ripeness in [nil, 0, 0.3, 0.6, 1] as [Double?] {
                if ripeness != nil && !["#fc4a27", "#f22412", "#fd6843", "#fdd4c9", "#f5ede9"].contains(hex) { continue }
                let c = PlantColor.paint(hex, dryness: d, ripeness: ripeness)
                colors["\(hex)|\(fmt(d))|\(ripeness.map(fmt) ?? "null")"] = "rgb(\(Int(c.r)),\(Int(c.g)),\(Int(c.b)))"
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
