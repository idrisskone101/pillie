import SwiftUI

/// The tools under the shelves: the watering can, then a packet for each plant she can grow.
/// The gestures come from the screen, which knows where the shelves are.
struct GardenTray<CanDrag: Gesture, PacketDrag: Gesture>: View {
    let garden: Garden
    let liftedPacket: PlantKind?
    let canIsLifted: Bool
    let canDrag: CanDrag
    let onCanTap: () -> Void
    let packetDrag: (PlantKind) -> PacketDrag

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            can
            ForEach(GardenPacket.onTray, id: \.self) { kind in
                packet(kind)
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
            Text(GardenCopy.text(isFull ? "garden.can.label.full" : "garden.can.label.empty", locale: locale))
                .font(.pillie(12, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onCanTap)
        .gesture(canDrag)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(GardenCopy.text("garden.can.water_all", locale: locale))
        .accessibilityValue(GardenCopy.status(garden.water, locale: locale))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onCanTap)
        .accessibilityIdentifier("gardenCan")
    }

    private func packet(_ kind: PlantKind) -> some View {
        let affordable = garden.canAfford(kind)
        return VStack(spacing: 2) {
            GardenPacket(kind: kind)
                .opacity(liftedPacket == kind ? 0.18 : affordable ? 1 : 0.45)
            HStack(spacing: 3) {
                Image("GardenSeed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 11, height: 11)
                Text(kind.row.price, format: .number.locale(locale))
                    .font(.pillie(12, weight: .bold))
                    .foregroundStyle(affordable ? PillieTheme.textPrimary : PillieTheme.textMuted)
            }
        }
        .contentShape(Rectangle())
        .gesture(packetDrag(kind))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(GardenCopy.name(of: kind, locale: locale)), \(GardenCopy.text("garden.seeds.title", locale: locale)), \(kind.row.price.formatted(.number.locale(locale)))"))
        .accessibilityIdentifier("gardenPacket.\(kind.rawValue)")
    }
}

/// A seed packet with its plant drawn above the envelope.
struct GardenPacket: View {
    /// The packets on the tray until the seed menu (ENG-289) offers every plant.
    static let onTray: [PlantKind] = [.daisy, .tomato]

    let kind: PlantKind

    var body: some View {
        ZStack(alignment: .bottom) {
            Image(kind == .daisy ? "GardenPacketDaisy" : "GardenPacketTomato")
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
