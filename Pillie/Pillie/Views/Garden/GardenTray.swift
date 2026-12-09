import SwiftUI

/// The white card under the wall (`.atray`): the hint row, then the can, the shears and Seeds.
/// What the shears and Seeds do comes with ENG-291 and ENG-289. The can's drag comes from the
/// screen, which knows where the shelves are. Up close the same three tools stand larger with no
/// card or hint under the shelf (`.tray.big`).
struct GardenTray<CanDrag: Gesture>: View {
    let water: GardenWaterLevel
    let hint: GardenHint
    let canIsLifted: Bool
    var isUpClose = false
    let canDrag: CanDrag
    let onCanTap: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isUpClose {
                hintRow
                    .padding(.horizontal, 2)
                    .padding(.bottom, 8)
            }
            HStack(alignment: .bottom, spacing: 0) {
                can
                Spacer(minLength: 0)
                let shears = GardenCopy.text("garden.tool.shears", locale: locale)
                GardenTool(label: shears, width: toolWidth) {
                    Image("GardenShears").resizable().scaledToFit().frame(width: isUpClose ? 42 : 32)
                }
                .accessibilityLabel(shears)
                .accessibilityIdentifier("gardenShears")
                Spacer(minLength: 0)
                let seeds = GardenCopy.text("garden.seeds.title", locale: locale)
                GardenTool(label: seeds, width: toolWidth) {
                    GardenSeedFan().scaleEffect(isUpClose ? 1.28 : 1, anchor: .bottom)
                }
                    .accessibilityLabel(seeds)
                    .accessibilityIdentifier("gardenSeeds")
            }
            .frame(height: 92)
            .padding(.horizontal, isUpClose ? 24 : 0)
        }
        .padding(isUpClose ? 0 : 12)
        .background {
            if !isUpClose {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(PillieTheme.cardWhite)
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(PillieTheme.listLine, lineWidth: 1))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var toolWidth: CGFloat { isUpClose ? 112 : 104 }

    private var hintRow: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(PillieTheme.verifiedGreen)
                .frame(width: 8, height: 8)
            Text(GardenCopy.text(hint.statusKey, locale: locale))
                .font(.pillie(14, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .layoutPriority(1)
            Text(GardenCopy.text(hint.hintKey, locale: locale))
                .font(.pillie(14, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .frame(minHeight: 28)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gardenStatus")
    }

    private var can: some View {
        let isFull = water == .full
        return GardenTool(label: GardenCopy.canLabel(water, locale: locale), width: toolWidth) {
            Image("GardenCan")
                .resizable()
                .scaledToFit()
                .frame(width: isUpClose ? 100 : 78)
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
    let width: CGFloat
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
        .frame(width: width, height: 92)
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
