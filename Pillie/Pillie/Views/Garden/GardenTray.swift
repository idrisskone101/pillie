import SwiftUI

/// The white card under the wall (`.atray`): the hint row with its button, then the can, the
/// shears and Seeds. A garden that waters itself has no can. What Seeds do comes with ENG-289.
/// The can's and the shears' drags come from the screen, which knows where the shelves are.
/// Up close the same tools stand larger, with no card or hint under the shelf (`.tray.big`).
struct GardenTray<CanDrag: Gesture, ShearsDrag: Gesture>: View {
    let hint: GardenHint
    let canIsLifted: Bool
    let shearsAreLifted: Bool
    var isUpClose = false
    let canDrag: CanDrag
    let shearsDrag: ShearsDrag
    let onWaterAll: () -> Void
    let onBuyCan: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isUpClose {
                hintRow
                    .padding(.horizontal, 2)
                    .padding(.bottom, 8)
            }
            HStack(alignment: .bottom, spacing: 0) {
                if let can = hint.can {
                    canTool(can)
                    Spacer(minLength: 0)
                    shears
                    Spacer(minLength: 0)
                    seeds
                } else {
                    // Half the row each spaces the two around, as `.atools.two` does.
                    shears.frame(maxWidth: .infinity)
                    seeds.frame(maxWidth: .infinity)
                }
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

    /// One line when it fits, else the status over the hint. Never cut short: other languages run longer.
    private var hintRow: some View {
        let line = GardenCopy.line(hint, locale: locale)
        let status = Text(line.status)
            .font(.pillie(14, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
        let detail = Text(line.hint)
            .font(.pillie(14, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
        return HStack(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 7) {
                    dot
                    status
                    detail
                }
                .lineLimit(1)
                HStack(alignment: .top, spacing: 7) {
                    dot.padding(.top, 5)
                    VStack(alignment: .leading, spacing: 1) {
                        status
                        detail
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityActions {
                if let water = hint.actionSetAside {
                    Button(GardenCopy.text(water.key, locale: locale), action: onWaterAll)
                }
            }
            .accessibilityIdentifier("gardenStatus")
            Spacer(minLength: 0)
            if let action = hint.action {
                hintButton(action)
            }
        }
        .frame(minHeight: 28)
    }

    /// `.warn i`: amber while plants dry or lie dead.
    private var dot: some View {
        Circle()
            .fill(hint.isWarning ? Color(hex: "D08A56") : PillieTheme.verifiedGreen)
            .frame(width: 8, height: 8)
    }

    /// `.hbtn`: Water all, Water the rest, or Buy a can with its price after a seed. A button, so
    /// VoiceOver waters without a drag.
    @ViewBuilder
    private func hintButton(_ action: GardenHint.Action) -> some View {
        let title = GardenCopy.text(action.key, locale: locale)
        if action == .buyCan {
            hintCapsule(action: onBuyCan) {
                Text(title)
                Image("GardenSeed").resizable().scaledToFit().frame(width: 12)
                Text(Garden.canPrice, format: .number.locale(locale))
            }
            .accessibilityLabel(GardenCopy.formatted("garden.action.buy_can.a11y", locale: locale, arguments: Garden.canPrice))
            .accessibilityIdentifier("gardenBuyCan")
        } else {
            hintCapsule(action: onWaterAll) { Text(title) }
                .accessibilityIdentifier("gardenWaterAll")
        }
    }

    private func hintCapsule<Label: View>(action: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            HStack(spacing: 4) { label() }
                .font(.pillie(13, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Capsule().fill(PillieTheme.textPrimary))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .layoutPriority(2)
    }

    private func canTool(_ can: GardenHint.Can) -> some View {
        let label = GardenCopy.canLabel(can, locale: locale)
        let hasWater = can == .full || can == .pouring
        return GardenTool(label: label, width: toolWidth) {
            Image("GardenCan")
                .resizable()
                .scaledToFit()
                .frame(width: isUpClose ? 100 : 78)
                .saturation(hasWater ? 1 : 0.25)
                .opacity(canIsLifted || can == .pouring ? 0.18 : hasWater ? 1 : 0.5)
        }
        .contentShape(Rectangle())
        .gesture(canDrag)
        .accessibilityLabel(GardenCopy.text("garden.can.name", locale: locale))
        .accessibilityValue(label)
        .accessibilityIdentifier("gardenCan")
    }

    private var shears: some View {
        let label = GardenCopy.text("garden.tool.shears", locale: locale)
        return GardenTool(label: label, width: toolWidth) {
            Image("GardenShears").resizable().scaledToFit().frame(width: isUpClose ? 42 : 32)
                .opacity(shearsAreLifted ? 0.18 : 1)
        }
        .contentShape(Rectangle())
        .gesture(shearsDrag)
        .accessibilityLabel(label)
        .accessibilityIdentifier("gardenShears")
    }

    private var seeds: some View {
        let label = GardenCopy.text("garden.seeds.title", locale: locale)
        return GardenTool(label: label, width: toolWidth) { GardenSeedFan().scaleEffect(isUpClose ? 1.28 : 1, anchor: .bottom) }
            .accessibilityLabel(label)
            .accessibilityIdentifier("gardenSeeds")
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
