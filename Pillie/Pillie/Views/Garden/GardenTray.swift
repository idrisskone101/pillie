import SwiftUI

/// The tools under the shelves: the watering can, then a packet for each plant she can grow.
/// The gestures come from the screen, which knows where the shelves are.
struct GardenTray<CanDrag: Gesture, PacketDrag: Gesture>: View {
    let garden: Garden
    let liftedPacket: PlantSpecies?
    let canIsLifted: Bool
    let canDrag: CanDrag
    let onCanTap: () -> Void
    let packetDrag: (PlantSpecies) -> PacketDrag

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            can
            ForEach(PlantSpecies.allCases, id: \.self) { species in
                packet(species)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 16)
        .padding(.bottom, 8)
        .frame(height: 104, alignment: .bottom)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            Line()
                .stroke(PillieTheme.textPrimary.opacity(0.12), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                .frame(height: 1.5)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var can: some View {
        let isFull = garden.water == .full
        return VStack(spacing: 2) {
            Image("GardenCan")
                .resizable()
                .scaledToFit()
                .frame(width: 88, height: 60)
                .saturation(isFull ? 1 : 0.35)
                .opacity(canIsLifted ? 0.18 : isFull ? 1 : 0.7)
            Text(PillieLocalization.string(isFull ? "garden.can.label.full" : "garden.can.label.empty", locale: locale))
                .font(.pillie(12, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onCanTap)
        .gesture(canDrag)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.string("garden.can.water_all", locale: locale))
        .accessibilityValue(GardenCopy.status(garden.water, locale: locale))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onCanTap)
        .accessibilityIdentifier("gardenCan")
    }

    private func packet(_ species: PlantSpecies) -> some View {
        let affordable = garden.canAfford(species)
        return VStack(spacing: 2) {
            GardenPacket(species: species)
                .opacity(liftedPacket == species ? 0.18 : affordable ? 1 : 0.45)
            HStack(spacing: 3) {
                Image("GardenSeed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 11, height: 11)
                Text(species.seedCost, format: .number.locale(locale))
                    .font(.pillie(12, weight: .bold))
                    .foregroundStyle(affordable ? PillieTheme.textPrimary : PillieTheme.textMuted)
            }
        }
        .contentShape(Rectangle())
        .gesture(packetDrag(species))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(GardenCopy.name(of: species, locale: locale)), \(PillieLocalization.string("garden.seeds.title", locale: locale)), \(species.seedCost.formatted(.number.locale(locale)))"))
        .accessibilityIdentifier("gardenPacket.\(species.rawValue)")
    }
}

/// A seed packet with its plant drawn above the envelope.
struct GardenPacket: View {
    let species: PlantSpecies

    var body: some View {
        ZStack(alignment: .bottom) {
            Image(species == .daisy ? "GardenPacketDaisy" : "GardenPacketTomato")
                .resizable()
                .scaledToFit()
                .frame(height: 34)
                .padding(.bottom, 34)
            Image("GardenPacket")
                .resizable()
                .scaledToFit()
                .frame(width: 40)
        }
        .frame(width: 54, height: 70, alignment: .bottom)
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}
