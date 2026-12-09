import SwiftUI

/// The white card under the wall (`.atray`): the hint row with its button, then the can, the
/// shears and Seeds. A garden that waters itself has no can. Seeds opens the seed menu, then
/// holds the packet she carries. The drags come from the screen, which knows where the shelves are.
/// Up close the same tools stand larger, with no card or hint under the shelf (`.tray.big`).
struct GardenTray<CanDrag: Gesture, ShearsDrag: Gesture, PacketDrag: Gesture>: View {
    let hint: GardenHint
    let canIsLifted: Bool
    let shearsAreLifted: Bool
    var isUpClose = false
    let canDrag: CanDrag
    let shearsDrag: ShearsDrag
    let onWaterAll: () -> Void
    let onBuyCan: () -> Void
    let seeds: GardenTraySeeds<PacketDrag>

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
                    seedsTool
                } else {
                    // Half the row each spaces the two around, as `.atools.two` does.
                    shears.frame(maxWidth: .infinity)
                    seedsTool.frame(maxWidth: .infinity)
                }
            }
            // Up close the tools sit in a fixed band under the shelf.
            .dynamicTypeSize(...(isUpClose ? DynamicTypeSize.xLarge : .accessibility1))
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
    }

    private var toolWidth: CGFloat { isUpClose ? 112 : 104 }

    /// One line when it fits, else the status over the hint. Never cut short: other languages run
    /// longer. At accessibility sizes the button goes under the words.
    @ViewBuilder
    private var hintRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                hintText
                hintAction
            }
        } else {
            HStack(spacing: 8) {
                hintText
                Spacer(minLength: 0)
                hintAction
            }
            .frame(minHeight: 28)
        }
    }

    private var hintText: some View {
        let status = Text(line.status)
            .font(.pillie(14, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
        let detail = Text(line.hint)
            .font(.pillie(14, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
        return ViewThatFits(in: .horizontal) {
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
    }

    @ViewBuilder
    private var hintAction: some View {
        if seeds.planting.carried != nil {
            cancelButton
        } else if let action = hint.action {
            hintButton(action)
        }
    }

    /// The bold word, then the muted line. While she plants they say so (`.ahint`).
    private var line: (status: String, hint: String) {
        switch seeds.planting {
        case .carrying(let kind):
            (GardenCopy.name(of: kind, locale: locale), GardenCopy.text("garden.hint.drop_on_empty_pot", locale: locale))
        case .planted:
            (GardenCopy.text("garden.status.planted", locale: locale), GardenCopy.text("garden.hint.comes_up", locale: locale))
        case .idle, .choosing:
            GardenCopy.line(hint, locale: locale)
        }
    }

    /// `.hbtn` while she carries a packet: puts it back.
    private var cancelButton: some View {
        Button(action: seeds.cancel) {
            Text(GardenCopy.text("global.action.cancel", locale: locale))
                .font(.pillie(13, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .padding(.horizontal, 12)
                .frame(minHeight: 28)
                .background(Capsule().fill(PillieTheme.textPrimary))
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        .layoutPriority(2)
        .accessibilityIdentifier("gardenCancelCarry")
    }

    /// The fanned packets open the seed menu. While she carries a plant, its packet waits here and
    /// is dragged up to a pot.
    @ViewBuilder
    private var seedsTool: some View {
        if let kind = seeds.planting.carried {
            let name = GardenCopy.name(of: kind, locale: locale)
            GardenTool(label: name, width: toolWidth, isUpClose: isUpClose) {
                SeedPacket(kind: kind, width: 40)
                    .frame(width: 54, height: 70, alignment: .bottom)
                    .scaleEffect(isUpClose ? 1.28 : 1, anchor: .bottom)
                    .opacity(seeds.packetIsLifted ? 0.18 : 1)
            }
            .contentShape(Rectangle())
            .gesture(seeds.packetDrag)
            .accessibilityLabel(name)
            .accessibilityIdentifier("gardenSeeds")
        } else {
            let title = GardenCopy.text("garden.seeds.title", locale: locale)
            Button(action: seeds.open) {
                GardenTool(label: title, width: toolWidth, isUpClose: isUpClose) { GardenSeedFan().scaleEffect(isUpClose ? 1.28 : 1, anchor: .bottom) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityIdentifier("gardenSeeds")
        }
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
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .padding(.horizontal, 12)
                .frame(minHeight: 28)
                .background(Capsule().fill(PillieTheme.textPrimary))
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
        .layoutPriority(2)
    }

    private func canTool(_ can: GardenHint.Can) -> some View {
        let label = GardenCopy.canLabel(can, locale: locale)
        let hasWater = can == .full || can == .pouring
        return GardenTool(label: label, width: toolWidth, isUpClose: isUpClose) {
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
        .accessibilityActions {
            if let water = waterAction {
                Button(GardenCopy.text(water.key, locale: locale), action: onWaterAll)
            }
        }
    }

    /// Water all or Water the rest, whether the hint row shows it or Buy a can has taken its place.
    private var waterAction: GardenHint.Action? {
        hint.action == .buyCan ? hint.actionSetAside : hint.action
    }

    /// Drag only. VoiceOver trims and removes from each plant's own actions instead.
    private var shears: some View {
        let label = GardenCopy.text("garden.tool.shears", locale: locale)
        return GardenTool(label: label, width: toolWidth, isUpClose: isUpClose) {
            Image("GardenShears").resizable().scaledToFit().frame(width: isUpClose ? 42 : 32)
                .opacity(shearsAreLifted ? 0.18 : 1)
        }
        .contentShape(Rectangle())
        .gesture(shearsDrag)
        .accessibilityLabel(label)
        .accessibilityIdentifier("gardenShears")
        .accessibilityHidden(true)
    }
}

/// One place in the tray (`.tool`): a picture standing 16 pt up, its name under it. On the wall,
/// once text is larger than standard, the name may take two lines and the picture stands higher
/// to make room. Up close the tools keep to the band under the shelf.
private struct GardenTool<Picture: View>: View {
    let label: String
    let width: CGFloat
    let isUpClose: Bool
    @ViewBuilder let picture: Picture

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var line: CGFloat = 16

    private var isLarger: Bool { !isUpClose && dynamicTypeSize > .large }
    private var labelRoom: CGFloat { isLarger ? line * 2 : 16 }

    var body: some View {
        ZStack(alignment: .bottom) {
            picture
                .padding(.bottom, labelRoom)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .accessibilityHidden(true)
            Text(label)
                .font(.pillie(12, weight: .semibold))
                .foregroundStyle(PillieTheme.textMuted)
                .lineLimit(isLarger ? 2 : 1)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .offset(y: 2)
        }
        .frame(width: width, height: 76 + labelRoom)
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
