//
//  PaywallGardenCard.swift
//  Pillie
//

import SwiftUI

/// Her garden under the days left of a trial, and in the stat tiles' place once
/// it ended: how many plants grow, her streak, and up to three of the plants.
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

/// Her plants in a row, as they stand on the wall.
private struct PaywallGardenPlants: View {
    let plants: [GardenPlant]

    private static let potWidth: CGFloat = 34
    private static let pitch: CGFloat = 54
    private static let height: CGFloat = 88

    /// Nil until built, so the wall never waits on a plant.
    @State private var potted: PottedPlants?

    var body: some View {
        Canvas { context, size in
            potted?.draw(in: pots(floor: size.height), shelfY: size.height, context: &context)
        }
        .frame(width: CGFloat(plants.count) * Self.pitch, height: Self.height)
        .opacity(potted == nil ? 0 : 1)
        .animation(PillieMotion.animation(for: .quick), value: potted == nil)
        .task(id: plants) {
            potted = await PottedPlants.build(plants.map {
                PottedPlants.Plant(kind: $0.kind, growth: $0.growth, dryness: $0.dryness)
            })
        }
    }

    private func pots(floor: CGFloat) -> [CGRect] {
        let height = Self.potWidth * GardenLayout.Pot.aspect
        return plants.indices.map { index in
            CGRect(
                x: (CGFloat(index) + 0.5) * Self.pitch - Self.potWidth / 2,
                y: floor - height,
                width: Self.potWidth,
                height: height
            )
        }
    }
}
