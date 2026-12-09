import Foundation

/// Falling water and its splash specks, in scene space. Drops knock leaves, petals and fruit,
/// leave beads on leaves, soak into a pot's soil, or burst on the shelf.
final class GardenWater {
    struct Drop {
        var position: Vec2
        var velocity: Vec2
        var radius: Double
        var life: Double
        /// The one shelf whose plants, pots and board it meets. It falls in front of every other.
        var shelf: Int
        /// What it carries to the soil. A splash shares out what the drop it came from carried.
        var water: Double
        /// A drop that already bounced or rolled off a leaf no longer hits the plant, only soil and shelf.
        var spent: Bool
        var done = false
    }

    struct Speck {
        enum Tint { case soil, water, shelf }
        var position: Vec2
        var velocity: Vec2
        var radius: Double
        var life: Double
        var tint: Tint
    }

    /// A planted pot the water can reach.
    struct Plant {
        let rig: PlantRig
        let at: RigPlacement
        let shelf: Int
    }

    private(set) var drops: [Drop] = []
    private(set) var specks: [Speck] = []
    private var random: RigRandom

    init(seed: Int64 = 3) {
        random = RigRandom(seed: seed)
    }

    func emit(at position: Vec2, velocity: Vec2, radius: Double, shelf: Int) {
        drops.append(Drop(position: position, velocity: velocity, radius: radius, life: 2, shelf: shelf, water: radius, spent: false))
    }

    /// One frame. Call after the rigs stepped and before they pose, as the prototype does.
    /// `shelves` is the y of each plank's top, lowest shelf first: a drop that falls through its own bursts there.
    @discardableResult
    func step(dt: Double, plants: [Plant], shelves: [Double]) -> WaterEvents {
        var events = WaterEvents()
        for plant in plants {
            for shed in plant.rig.takeShedDrops() {
                let radius = shed.radius * plant.at.scale
                drops.append(Drop(position: plant.at.scenePoint(shed.position), velocity: shed.velocity * plant.at.scale,
                                  radius: radius, life: 2, shelf: plant.shelf, water: radius, spent: true))
            }
        }
        var i = 0
        // Splashes append to `drops` while this runs and are stepped in the same frame.
        while i < drops.count {
            var d = drops[i]
            let from = d.position
            d.velocity.y += rigGravity * dt
            d.position = d.position + d.velocity * dt
            d.life -= dt
            if !d.done { land(&d, from: from, plants: plants, shelves: shelves, events: &events) }
            drops[i] = d
            i += 1
        }
        drops.removeAll { $0.life <= 0 }
        for j in specks.indices {
            specks[j].velocity.y += 900 * dt
            specks[j].position = specks[j].position + specks[j].velocity * dt
            specks[j].life -= dt
        }
        specks.removeAll { $0.life <= 0 }
        return events
    }

    /// `from` is where the drop was a frame ago. Soil and board are lines it falls through, so a
    /// fast drop cannot skip them and a drop under a board is never taken for one on it.
    private func land(_ d: inout Drop, from: Vec2, plants: [Plant], shelves: [Double], events: inout WaterEvents) {
        for plant in plants where plant.shelf == d.shelf {
            let rig = plant.rig, at = plant.at
            if abs(d.position.x - at.soil.x) > at.potWidth * 1.4 { continue }
            if !d.spent,
               let hit = rig.hit(position: at.rigPoint(d.position), velocity: d.velocity / at.scale, radius: d.radius / at.scale,
                                 random: &random) {
                splash(d, count: hit.splashes, normal: hit.normal, scale: at.scale)
                events.landings.append(WaterEvents.Landing(on: .plant, radius: d.radius))
                finish(&d)
                return
            }
            let soilLine = at.soil.y - 2
            if from.y <= soilLine && d.position.y > soilLine && abs(d.position.x - at.soil.x) < at.potWidth * Self.soilReach {
                rig.soak(d.water)
                if d.radius > 1.6 {
                    for _ in 0..<2 {
                        let vx = (random.next() - 0.5) * 90, vy = -60 - random.next() * 70
                        let r = 1.1 + random.next() * 0.6, tint: Speck.Tint = random.next() < 0.5 ? .soil : .water
                        specks.append(Speck(position: Vec2(x: d.position.x, y: at.soil.y), velocity: Vec2(x: vx, y: vy),
                                            radius: r, life: 0.32, tint: tint))
                    }
                }
                if !d.spent { events.landings.append(WaterEvents.Landing(on: .soil, radius: d.radius)) }
                finish(&d)
                return
            }
        }
        guard shelves.indices.contains(d.shelf), from.y <= shelves[d.shelf], d.position.y > shelves[d.shelf] else { return }
        specks.append(Speck(position: Vec2(x: d.position.x, y: shelves[d.shelf] + 2), velocity: Vec2(x: (random.next() - 0.5) * 80, y: -60),
                            radius: 1.2, life: 0.25, tint: .shelf))
        if !d.spent { events.landings.append(WaterEvents.Landing(on: .shelf, radius: d.radius)) }
        finish(&d)
    }

    /// The splash speeds are the prototype's, which drew the plant at full size, so they shrink
    /// with the plant. At shelf size a full-size splash flew a pot's width off the leaf it hit.
    private func splash(_ d: Drop, count: Int, normal n: Vec2, scale: Double) {
        for _ in 0..<count {
            let sp = (70 + random.next() * 110) * scale, a = (random.next() - 0.5) * 1.9
            let v = Vec2(x: (n.x * cos(a) - n.y * sin(a)) * sp + d.velocity.x * 0.15, y: (n.x * sin(a) + n.y * cos(a)) * sp)
            drops.append(Drop(position: Vec2(x: d.position.x, y: d.position.y - 1), velocity: v,
                              radius: min(1.5, d.radius * 0.5), life: 1.3, shelf: d.shelf, water: d.water / Double(count), spent: true))
        }
    }

    private func finish(_ d: inout Drop) {
        d.done = true
        d.life = 0
    }

    /// Half the soil's width, as a share of the pot's.
    static let soilReach = 0.36
}

struct WaterEvents: Equatable, Sendable {
    /// Where one drop from the can or the rain came down. Splashes off a leaf are not counted again.
    struct Landing: Equatable, Sendable {
        enum Surface: Sendable { case plant, soil, shelf }
        let on: Surface
        let radius: Double
    }

    var landings: [Landing] = []
}
