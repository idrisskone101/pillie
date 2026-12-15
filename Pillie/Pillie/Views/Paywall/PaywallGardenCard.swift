//
//  PaywallGardenCard.swift
//  Pillie
//

import os
import SwiftUI

/// Her garden on the trial-ended wall, in the stat tiles' place: how many
/// plants grow, her streak, and up to three of the plants themselves.
struct PaywallGardenCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let record: PaywallGardenRecord

    var body: some View {
        // Beside the largest text the plants would leave a word a line.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
        layout {
            numbers
                .frame(maxWidth: .infinity, alignment: .leading)
            PaywallGardenPlants(plants: record.plants)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PillieTheme.butter, in: RoundedRectangle(cornerRadius: 28))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            ["\(record.count) \(record.label)", record.streak].compactMap { $0 }.joined(separator: ", ")
        )
        .accessibilityIdentifier("paywallGardenCard")
    }

    private var numbers: some View {
        VStack(alignment: .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 0) {
                Text(record.count)
                    .font(.pillie(40, weight: .black))
                    .tracking(-0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(record.label)
                    .font(.pillie(13, weight: .semibold))
            }
            .foregroundStyle(PillieTheme.dark)

            if let streak = record.streak {
                Text(streak)
                    .font(.pillie(12, weight: .bold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(PillieTheme.dark, in: Capsule())
            }
        }
    }
}

/// Plants in their pots as they stand on her wall, drawn by the garden's own
/// engine. They hold still: nothing here steps the rigs.
private struct PaywallGardenPlants: View {
    let plants: [GardenPlant]

    private static let potWidth: CGFloat = 34
    private static let pitch: CGFloat = 54
    private static let height: CGFloat = 88
    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")

    /// Empty until built, so the wall never waits on a plant.
    @State private var rigs: [PlantRig] = []

    var body: some View {
        Canvas { context, size in
            for (index, rig) in rigs.enumerated() {
                draw(rig, at: index, floor: size.height, in: &context)
            }
        }
        .frame(width: CGFloat(plants.count) * Self.pitch, height: Self.height)
        .opacity(rigs.isEmpty ? 0 : 1)
        .animation(PillieMotion.animation(for: .quick), value: rigs.isEmpty)
        .task(id: plants) { await build() }
    }

    private func draw(_ rig: PlantRig, at index: Int, floor: CGFloat, in context: inout GraphicsContext) {
        let potHeight = Self.potWidth * GardenLayout.Pot.aspect
        let pot = CGRect(
            x: (CGFloat(index) + 0.5) * Self.pitch - Self.potWidth / 2,
            y: floor - potHeight,
            width: Self.potWidth,
            height: potHeight
        )
        GardenShelfPainter.drawPot(pot, in: &context)
        GardenShelfPainter.drawSoil(of: pot, dryness: rig.dryness, wet: rig.wet, in: &context)
        PlantPainter.draw(
            rig,
            at: RigPlacement(
                soil: Vec2(x: pot.midX, y: pot.minY + potHeight * GardenLayout.Pot.soil),
                scale: Self.potWidth * GardenLayout.plantScale / GardenLayout.potWidth,
                potWidth: Self.potWidth,
                shelfY: floor
            ),
            in: &context
        )
    }

    /// One plant a frame, then all of them at once.
    private func build() async {
        var built: [PlantRig] = []
        for plant in plants {
            guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return }
            do {
                built.append(try PlantRig(
                    kind: plant.kind, parts: PlantParts.bundled(), growth: plant.growth, dryness: plant.dryness
                ))
            } catch {
                Self.log.error("No paywall picture of \(plant.kind.rawValue, privacy: .public): \(String(describing: error), privacy: .public)")
            }
        }
        rigs = built
    }
}
