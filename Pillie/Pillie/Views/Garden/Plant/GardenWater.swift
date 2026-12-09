import Foundation

/// Falling water and its splash specks, in scene space. Drops knock leaves, petals and fruit,
/// leave beads on leaves, soak into a pot's soil, or burst on the shelf.
final class GardenWater {
    struct Drop {
        var position: Vec2
        var velocity: Vec2
        var radius: Double
        var life: Double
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

    private(set) var drops: [Drop] = []
    private(set) var specks: [Speck] = []
    private var random: RigRandom
    private var lastPatter = 0.0

    init(seed: Int64 = 3) {
        random = RigRandom(seed: seed)
    }

    func emit(at position: Vec2, velocity: Vec2, radius: Double) {
        drops.append(Drop(position: position, velocity: velocity, radius: radius, life: 2, spent: false))
    }

    /// One frame. Call after the rigs stepped and before they pose, as the prototype does.
    /// `shelves` is the y of each plank's top: a drop that reaches one bursts there.
    @discardableResult
    func step(dt: Double, time: Double, plants: [(rig: PlantRig, at: RigPlacement)], shelves: [Double]) -> WaterEvents {
        var events = WaterEvents()
        for plant in plants {
            for shed in plant.rig.takeShedDrops() {
                drops.append(Drop(position: plant.at.scenePoint(shed.position), velocity: shed.velocity * plant.at.scale,
                                  radius: shed.radius * plant.at.scale, life: 2, spent: true))
            }
        }
        var i = 0
        // Splashes append to `drops` while this runs and are stepped in the same frame.
        while i < drops.count {
            var d = drops[i]
            d.velocity.y += rigGravity * dt
            d.position = d.position + d.velocity * dt
            d.life -= dt
            if !d.done { land(&d, time: time, plants: plants, shelves: shelves, events: &events) }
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

    private func land(_ d: inout Drop, time: Double, plants: [(rig: PlantRig, at: RigPlacement)], shelves: [Double], events: inout WaterEvents) {
        for (rig, at) in plants {
            if abs(d.position.x - at.soil.x) > at.potWidth * 1.4 { continue }
            if !d.spent,
               let hit = rig.hit(position: at.rigPoint(d.position), velocity: d.velocity / at.scale, radius: d.radius / at.scale,
                                 random: &random) {
                splash(d, count: hit.splashes, normal: hit.normal)
                finish(&d)
                if hit.patter { patter(time, &events) }
                return
            }
            if d.position.y > at.soil.y - 2 && d.position.y < at.shelfY + 3 + Self.shelfReach
                && abs(d.position.x - at.soil.x) < at.potWidth * 0.36 {
                finish(&d)
                rig.soak(radius: d.radius)
                if d.radius > 1.6 {
                    for _ in 0..<2 {
                        let vx = (random.next() - 0.5) * 90, vy = -60 - random.next() * 70
                        let r = 1.1 + random.next() * 0.6, tint: Speck.Tint = random.next() < 0.5 ? .soil : .water
                        specks.append(Speck(position: Vec2(x: d.position.x, y: at.soil.y), velocity: Vec2(x: vx, y: vy),
                                            radius: r, life: 0.32, tint: tint))
                    }
                }
                patter(time, &events)
                return
            }
        }
        guard let shelf = shelves.first(where: { d.position.y > $0 && d.position.y < $0 + Self.shelfReach }) else { return }
        finish(&d)
        specks.append(Speck(position: Vec2(x: d.position.x, y: shelf + 2), velocity: Vec2(x: (random.next() - 0.5) * 80, y: -60),
                            radius: 1.2, life: 0.25, tint: .shelf))
    }

    private func splash(_ d: Drop, count: Int, normal n: Vec2) {
        for _ in 0..<count {
            let sp = 70 + random.next() * 110, a = (random.next() - 0.5) * 1.9
            let v = Vec2(x: (n.x * cos(a) - n.y * sin(a)) * sp + d.velocity.x * 0.15, y: (n.x * sin(a) + n.y * cos(a)) * sp)
            drops.append(Drop(position: Vec2(x: d.position.x, y: d.position.y - 1), velocity: v,
                              radius: min(1.5, d.radius * 0.5), life: 1.3, spent: true))
        }
    }

    private func finish(_ d: inout Drop) {
        d.done = true
        d.life = 0
    }

    private func patter(_ time: Double, _ events: inout WaterEvents) {
        guard time - lastPatter > 0.07 else { return }
        lastPatter = time
        events.patters += 1
    }

    /// How far under a plank's top a drop still counts as landing on it or soaking into a pot standing on it.
    /// The fastest drop falls less in a frame. Without it a pot would drink water falling past it to a lower shelf.
    private static let shelfReach = 40.0
}

struct WaterEvents: Equatable, Sendable {
    /// Drops that pattered on a leaf, petal or soil, throttled to one every 0.07 s, for a haptic tick each.
    var patters = 0
}
