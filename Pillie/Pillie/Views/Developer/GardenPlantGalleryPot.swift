#if DEBUG
import os
import SwiftUI

/// One plant on one pot, for the plant gallery: its rig, the rain over it and the finger or blade on it.
/// It is stepped from the canvas that draws it, so it is deliberately not observable.
@MainActor
final class GardenPlantGalleryPot {
    static let stages = ["Planted", "Sprout", "Leaves", "Budding", "Grown"]
    static let conditions = ["Fresh", "Thirsty", "Wilting", "Dried", "Dead"]
    static let height: CGFloat = 330

    /// A state the board draws: the five stages fresh, then a grown plant drying out.
    struct BoardState: Identifiable {
        let stage: Int
        let dryness: Int
        var id: String { "\(stage)-\(dryness)" }
        var name: String { dryness == 0 ? GardenPlantGalleryPot.stages[stage] : GardenPlantGalleryPot.conditions[dryness] }
    }

    static let boardRow = stages.indices.map { BoardState(stage: $0, dryness: 0) }
        + conditions.indices.dropFirst().map { BoardState(stage: stages.count - 1, dryness: $0) }

    /// How wide the pot is drawn. The plant is sized to it as on the wall.
    private let potWidth: CGFloat
    private var rig: PlantRig?
    private let water = GardenWater()
    private var placement = RigPlacement(soil: .zero, scale: 1, potWidth: 1, shelfY: 0)
    private var plank = CGRect.zero
    private var pot = CGRect.zero
    private var finger: RigFinger?
    private var rainLeft = 0.0
    private var time = 0.0
    private var lastDate: Date?
    private var calmFor = 0.0

    init(potWidth: CGFloat = 112) {
        self.potWidth = potWidth
    }

    /// Nothing has moved for a moment, so the clock can stop.
    var isResting: Bool { calmFor > 0.4 }

    /// Puts a plant on the pot. The same kind of plant grows or dries into the new state. Another kind replaces it.
    func show(_ kind: PlantKind, stage: Int, dryness: Int) {
        calmFor = 0
        if let rig, rig.kind == kind {
            rig.growthTarget = Double(stage)
            rig.drynessTarget = Double(dryness)
            return
        }
        do {
            rig = try PlantRig(kind: kind, parts: PlantParts.bundled(), growth: Double(stage), dryness: Double(dryness))
        } catch {
            rig = nil
            Self.log.error("No rig for \(kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }

    func touch(at point: CGPoint, velocity: CGVector) {
        calmFor = 0
        finger = RigFinger(
            position: placement.rigPoint(Vec2(x: point.x, y: point.y)),
            velocity: Vec2(x: velocity.dx / placement.scale, y: velocity.dy / placement.scale),
            radius: 15,
            landed: finger == nil || finger?.landed == true
        )
    }

    func liftFinger() {
        finger = nil
    }

    func cut(from a: CGPoint, to b: CGPoint, speed: Double) {
        calmFor = 0
        let from = placement.rigPoint(Vec2(x: a.x, y: a.y)), to = placement.rigPoint(Vec2(x: b.x, y: b.y))
        if a == b {
            rig?.cut(near: to)
        } else {
            rig?.cut(from: from, to: to, swipe: speed / placement.scale)
        }
    }

    func rain() {
        calmFor = 0
        rainLeft = 2.5
    }

    func advance(to date: Date, size canvas: CGSize) {
        defer { lastDate = date }
        place(in: canvas)
        guard let rig, let lastDate, date > lastDate else { return }
        let dt = min(1.0 / 30, max(1.0 / 60, date.timeIntervalSince(lastDate)))
        time += dt
        if rainLeft > 0 {
            rainLeft -= dt
            let reach = placement.potWidth * 0.5
            water.emit(
                at: Vec2(x: placement.soil.x + .random(in: -reach...reach), y: 4),
                velocity: Vec2(x: .random(in: -6...6), y: 90 * potWidth / 86), radius: 2.4, shelf: 0
            )
        }
        rig.step(dt: dt, time: time, wind: 0, finger: finger, floor: placement.floor)
        finger?.landed = false
        water.step(dt: dt, plants: [GardenWater.Plant(rig: rig, at: placement, shelf: 0)], shelves: [placement.shelfY + 3])
        if rig.water >= 1 {
            rig.water = 0
            rig.regrow()
        }
        rig.pose()
        let still = rig.isCalm && finger == nil && rainLeft <= 0 && water.drops.isEmpty && water.specks.isEmpty
        calmFor = still ? calmFor + dt : 0
    }

    private func place(in canvas: CGSize) {
        let boardHeight = canvas.width * GardenLayout.Board.aspect
        plank = CGRect(x: 0, y: canvas.height - 2 - boardHeight * GardenLayout.squash, width: canvas.width, height: boardHeight)
        let surface = plank.minY + boardHeight * GardenLayout.Board.surface * GardenLayout.squash
        let potHeight = potWidth * GardenLayout.Pot.aspect
        pot = CGRect(x: (canvas.width - potWidth) / 2, y: surface - potHeight * GardenLayout.Pot.foot, width: potWidth, height: potHeight)
        placement = RigPlacement(
            soil: Vec2(x: pot.midX, y: pot.minY + potHeight * GardenLayout.Pot.soil),
            scale: potWidth * GardenLayout.plantScale / GardenLayout.potWidth, potWidth: potWidth, shelfY: surface
        )
    }

    func draw(in context: inout GraphicsContext, size canvas: CGSize) {
        place(in: canvas)
        GardenShelfPainter.drawShelf(plank, squash: GardenLayout.squash, pots: [pot.midX], potWidth: potWidth, in: &context)
        GardenShelfPainter.drawPot(pot, in: &context)
        guard let rig else { return }
        GardenShelfPainter.drawSoil(of: pot, dryness: rig.dryness, wet: rig.wet, in: &context)
        PlantPainter.draw(rig, at: placement, in: &context)
        PlantPainter.draw(water, in: &context)
    }

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")
}
#endif
