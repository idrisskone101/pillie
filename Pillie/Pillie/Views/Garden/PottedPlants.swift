//
//  PottedPlants.swift
//  Pillie
//

import os
import SwiftUI

/// Plants in their pots as they stand on the wall, for a still picture of the
/// garden. Nothing here steps the rigs.
struct PottedPlants {
    struct Plant {
        let kind: PlantKind
        let growth: Double
        let dryness: Double
    }

    private let rigs: [PlantRig]

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")

    /// Builds one plant a frame, so the screen that asked never waits. Nil when
    /// cancelled or when a plant has no rig.
    @MainActor
    static func build(_ plants: [Plant]) async -> PottedPlants? {
        var rigs: [PlantRig] = []
        for plant in plants {
            guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return nil }
            do {
                rigs.append(try PlantRig(
                    kind: plant.kind, parts: PlantParts.bundled(), growth: plant.growth, dryness: plant.dryness
                ))
            } catch {
                log.error("No potted \(plant.kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
                return nil
            }
        }
        return PottedPlants(rigs: rigs)
    }

    /// Draws one row, a plant from `first` on in each pot.
    func draw(from first: Int = 0, in pots: [CGRect], shelfY: CGFloat, context: inout GraphicsContext) {
        for (rig, pot) in zip(rigs.dropFirst(first), pots) {
            GardenShelfPainter.drawPot(pot, in: &context)
            GardenShelfPainter.drawSoil(of: pot, dryness: rig.dryness, wet: rig.wet, in: &context)
            PlantPainter.draw(
                rig,
                at: RigPlacement(
                    soil: Vec2(x: pot.midX, y: pot.minY + pot.height * GardenLayout.Pot.soil),
                    scale: pot.width * GardenLayout.plantScale / GardenLayout.potWidth,
                    potWidth: pot.width,
                    shelfY: shelfY
                ),
                in: &context
            )
        }
    }
}
