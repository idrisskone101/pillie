import Foundation

// Pours the can by hand on a wall of three shelves, 390 pt wide, and checks where the water goes.
// The can, the water and the plants are the app's own (`PouringCan`, `GardenWater`, `PlantRig`).

let parts = try PlantParts(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
let layout = GardenLayout(width: 390, shelves: 3, hasLockedShelf: false, viewport: 600)
let boards = (0..<layout.shelves).map { Double(layout.surfaceY(shelf: $0)) + 3 }

func plant(_ kind: PlantKind, growth: Double, in pot: Int) -> GardenWater.Plant {
    let soil = layout.soilPoint(pot), shelf = pot / Garden.potsPerShelf
    let at = RigPlacement(
        soil: Vec2(x: Double(soil.x), y: Double(soil.y)), scale: Double(layout.plantScale),
        potWidth: Double(layout.potSize.width), shelfY: Double(layout.surfaceY(shelf: shelf))
    )
    guard let rig = try? PlantRig(kind: kind, parts: parts, growth: growth, dryness: 0) else { fatalError("no rig for \(kind)") }
    return GardenWater.Plant(rig: rig, at: at, shelf: shelf)
}

struct Pour {
    var seconds = 0.0
    var emitted = 0
    var landings = 0
    /// Seconds until the pot under the finger had soaked up a full drink. Nil when it never did.
    var filledAfter: Double?
}

/// Holds the can still with the finger `offset` from the soil of `pot`, for `seconds`.
func pour(over pot: Int, offset: CGPoint, among plants: [GardenWater.Plant], canWidth: CGFloat, seconds: Double = 1.5) -> Pour {
    let water = GardenWater()
    var random = SystemRandomNumberGenerator()
    let soil = layout.soilPoint(pot)
    let finger = CGPoint(x: soil.x + offset.x, y: soil.y + offset.y)
    var can = PouringCan(point: finger, hasWater: true, width: canWidth, shelf: layout.shelf(pouredOnAt: finger.y))
    let target = plants.first { $0.at.soil.x == Double(soil.x) && $0.shelf == pot / Garden.potsPerShelf }
    var result = Pour()
    let dt = 1.0 / 60
    while result.seconds < seconds {
        result.seconds += dt
        for p in plants { _ = p.rig.step(dt: dt, time: result.seconds, wind: 0, finger: nil, floor: p.at.floor) }
        let before = water.drops.count
        can.pour(dt, into: water, using: &random)
        result.emitted += water.drops.count - before
        result.landings += water.step(dt: dt, plants: plants, shelves: boards).landings.count
        for p in plants { p.rig.pose() }
        if result.filledAfter == nil, let target, target.rig.water >= 1 { result.filledAfter = result.seconds }
    }
    // Let the last drops come down, so every drop the can let go has landed.
    for _ in 0..<60 {
        for p in plants { _ = p.rig.step(dt: dt, time: result.seconds, wind: 0, finger: nil, floor: p.at.floor) }
        result.landings += water.step(dt: dt, plants: plants, shelves: boards).landings.count
        for p in plants { p.rig.pose() }
    }
    return result
}

var failures = 0
func check(_ ok: Bool, _ what: String) {
    print("\(ok ? "ok  " : "FAIL") \(what)")
    if !ok { failures += 1 }
}

let fingers: [(name: String, offset: CGPoint)] = [
    ("on the soil", CGPoint(x: 0, y: 0)),
    ("on the pot", CGPoint(x: 0, y: 22)),
    ("among the leaves", CGPoint(x: 0, y: -28)),
    ("just under the board", CGPoint(x: 0, y: 50)),
]
let subjects: [(name: String, kind: PlantKind, growth: Double)] = [
    ("a seed just planted", .daisy, 0), ("a grown daisy", .daisy, 4), ("a grown tomato", .tomato, 4),
]
// Up close the shelf is drawn 2.6 times larger, so the can and a finger's reach are that much smaller in the scene.
let cans: [(name: String, width: CGFloat, zoom: CGFloat)] = [("on the wall", layout.canWidth, 1), ("up close", 134 / 2.6, 2.6)]

for can in cans {
    for (shelfName, pot) in [("bottom shelf", 2), ("middle shelf", 7), ("top shelf", 12)] {
        for subject in subjects {
            for finger in fingers {
                let target = plant(subject.kind, growth: subject.growth, in: pot)
                let beside = plant(.daisy, growth: 0, in: pot + 1)
                let above = pot + 5 < layout.potCount ? plant(.daisy, growth: 0, in: pot + 5) : nil
                let below = pot >= 5 ? plant(.daisy, growth: 0, in: pot - 5) : nil
                let all = [target, beside] + [above, below].compactMap { $0 }
                let offset = CGPoint(x: finger.offset.x / can.zoom, y: finger.offset.y / can.zoom)
                let result = pour(over: pot, offset: offset, among: all, canWidth: can.width)
                let time = result.filledAfter.map { String(format: "drank after %.2f s", $0) } ?? String(format: "soaked %.2f of 1", target.rig.water)
                let name = "\(can.name), \(shelfName), \(subject.name), finger \(finger.name)"
                check((result.filledAfter ?? 9) <= 1.2, "\(name): \(time)")
                check(beside.rig.water == 0 && (above?.rig.water ?? 0) == 0 && (below?.rig.water ?? 0) == 0, "\(name): no other pot got water")
                check(result.landings == result.emitted, "\(name): \(result.emitted) drops left the can, \(result.landings) taps")
            }
        }
    }
}

for y in stride(from: layout.rowTop(layout.shelves - 1), to: layout.height, by: 1) {
    let shelf = layout.shelf(pouredOnAt: y)
    let over = layout.surfaceY(shelf: shelf) - y
    if !(over >= -layout.rowHeight * 0.25 - 0.01 && over < layout.rowHeight * 0.75 + 0.01) && !(shelf == 0 && over < 0) && !(shelf == layout.shelves - 1 && over > 0) {
        check(false, "finger at y \(y) pours on shelf \(shelf), whose board is \(over) pt under it")
    }
}
check(true, "every finger height pours on the shelf whose board is up to a quarter row above it or three quarters below")

print(failures == 0 ? "All pours passed." : "\(failures) checks failed.")
exit(failures == 0 ? 0 : 1)
