import SwiftUI

/// The white card under the wall (`.atray`): the hint row, then the can, the shears and Seeds.
/// What the shears do comes with ENG-291. Seeds opens the seed menu, then holds the packet she
/// carries. The drags come from the screen, which knows where the shelves are.
struct GardenTray<CanDrag: Gesture, PacketDrag: Gesture>: View {
    let water: GardenWaterLevel
    let hint: GardenHint
    let canIsLifted: Bool
    let canDrag: CanDrag
    let onCanTap: () -> Void
    let seeds: GardenTraySeeds<PacketDrag>

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            hintRow
                .padding(.horizontal, 2)
                .padding(.bottom, 8)
            HStack(alignment: .bottom, spacing: 0) {
                can
                Spacer(minLength: 0)
                let shears = GardenCopy.text("garden.tool.shears", locale: locale)
                GardenTool(label: shears) {
                    Image("GardenShears").resizable().scaledToFit().frame(width: 32)
                }
                .accessibilityLabel(shears)
                .accessibilityIdentifier("gardenShears")
                Spacer(minLength: 0)
                seedsTool
            }
            .frame(height: 92)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(PillieTheme.cardWhite)
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(PillieTheme.listLine, lineWidth: 1))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var hintRow: some View {
        HStack(spacing: 7) {
            HStack(spacing: 7) {
                Circle()
                    .fill(PillieTheme.verifiedGreen)
                    .frame(width: 8, height: 8)
                Text(line.status)
                    .font(.pillie(14, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .layoutPriority(1)
                Text(line.hint)
                    .font(.pillie(14, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("gardenStatus")
            Spacer(minLength: 0)
            if seeds.planting.carried != nil {
                Button(action: seeds.cancel) {
                    Text(GardenCopy.text("global.action.cancel", locale: locale))
                        .font(.pillie(13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(PillieTheme.textPrimary, in: Capsule())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityIdentifier("gardenCancelCarry")
            }
        }
        .lineLimit(1)
        .frame(minHeight: 28)
    }

    /// The bold word, then the muted line. While she plants they say so (`.ahint`).
    private var line: (status: String, hint: String) {
        switch seeds.planting {
        case .carrying(let kind):
            (GardenCopy.name(of: kind, locale: locale), GardenCopy.text("garden.hint.drop_on_empty_pot", locale: locale))
        case .planted:
            (GardenCopy.text("garden.status.planted", locale: locale), GardenCopy.text("garden.hint.comes_up", locale: locale))
        case .idle, .choosing:
            (GardenCopy.text(hint.statusKey, locale: locale), GardenCopy.text(hint.hintKey, locale: locale))
        }
    }

    /// The fanned packets open the seed menu. While she carries a plant, its packet waits here and
    /// is dragged up to a pot.
    @ViewBuilder
    private var seedsTool: some View {
        if let kind = seeds.planting.carried {
            let name = GardenCopy.name(of: kind, locale: locale)
            GardenTool(label: name) {
                SeedPacket(kind: kind, width: 40)
                    .frame(width: 54, height: 70, alignment: .bottom)
                    .opacity(seeds.packetIsLifted ? 0.18 : 1)
            }
            .contentShape(Rectangle())
            .gesture(seeds.packetDrag)
            .accessibilityLabel(name)
            .accessibilityIdentifier("gardenSeeds")
        } else {
            let title = GardenCopy.text("garden.seeds.title", locale: locale)
            Button(action: seeds.open) {
                GardenTool(label: title) { GardenSeedFan() }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityIdentifier("gardenSeeds")
        }
    }

    private var can: some View {
        let isFull = water == .full
        return GardenTool(label: GardenCopy.canLabel(water, locale: locale)) {
            Image("GardenCan")
                .resizable()
                .scaledToFit()
                .frame(width: 78)
                .saturation(isFull ? 1 : 0.25)
                .opacity(canIsLifted ? 0.18 : isFull ? 1 : 0.5)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onCanTap)
        .gesture(canDrag)
        .accessibilityLabel(GardenCopy.text("garden.can.water_all", locale: locale))
        .accessibilityValue(GardenCopy.text(hint.statusKey, locale: locale))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onCanTap)
        .accessibilityIdentifier("gardenCan")
    }
}

/// One place in the tray (`.tool`): a picture standing 16 pt up, its name under it.
private struct GardenTool<Picture: View>: View {
    let label: String
    @ViewBuilder let picture: Picture

    var body: some View {
        ZStack(alignment: .bottom) {
            picture
                .padding(.bottom, 16)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .accessibilityHidden(true)
            Text(label)
                .font(.pillie(12, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .offset(y: 2)
        }
        .frame(width: 104, height: 92)
        .accessibilityElement(children: .ignore)
    }
}

/// Three seed packets fanned out (`.tool.seeds .spk.fan`).
private struct GardenSeedFan: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            packet.rotationEffect(.degrees(13), anchor: .bottom).brightness(-0.07).offset(x: 17, y: -1)
            packet.rotationEffect(.degrees(-13), anchor: .bottom).brightness(-0.04).offset(x: -3, y: -1)
            packet.offset(x: 7)
        }
        .frame(width: 54, height: 70, alignment: .bottomLeading)
    }

    private var packet: some View {
        Image("GardenPacket").resizable().scaledToFit().frame(width: 40)
    }
}
