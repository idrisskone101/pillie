import SwiftUI

/// The garden's row under the week on the pill taken screen (board section 2, `.earn`): the
/// seeds this pill earns and the one thing it does for the garden. It fades and rises in once
/// the week's marks are in; calm motion only fades it.
struct ShakeGardenRow: View {
    /// Fixed, so the screen can keep its room from the moment it opens: a two-line subtitle
    /// beside the title, inside 12 of padding.
    static let height: CGFloat = 82

    let row: GardenPillRow
    let popsIn: Bool
    let onTap: () -> Void

    @Environment(\.locale) private var locale
    @State private var isShown = false

    var body: some View {
        let copy = GardenCopy.pillRow(row, locale: locale)
        Button(action: onTap) {
            HStack(spacing: 12) {
                seeds
                VStack(alignment: .leading, spacing: 0) {
                    Text(copy.title)
                        .font(.pillie(18, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .paperLineHeight(22, fontSize: 18)
                    Text(copy.subtitle)
                        .font(.pillie(14, weight: .medium))
                        .foregroundStyle(PillieTheme.textMuted)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .paperLineHeight(18, fontSize: 14)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 4) {
                    art
                    PillieIcon(.chevronRight, tone: .foreground, size: 16)
                        .foregroundStyle(PillieTheme.textMuted)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(PillieTheme.cardWhite)
                    .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
            }
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(PillieTheme.listLine, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        // The row's height is fixed, so its text stops growing where two lines still fit.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(Text(verbatim: "\(copy.title), \(copy.subtitle)"))
        .accessibilityIdentifier("shakeGardenRow")
        .opacity(isShown ? 1 : 0)
        .offset(y: isShown || !popsIn ? 0 : ShakeMotion.contentRise)
        .animation(popsIn ? ShakeMotion.contentIn(delay: ShakeMotion.gardenRowDelay) : ShakeMotion.calmFade, value: isShown)
        .onAppear { isShown = true }
    }

    /// One seed, or four in a two by two.
    private var seeds: some View {
        Grid(horizontalSpacing: 2, verticalSpacing: 2) {
            switch row.seeds {
            case .one:
                seed(side: 30)
            case .four:
                ForEach(0..<2, id: \.self) { _ in
                    GridRow {
                        seed(side: 19)
                        seed(side: 19)
                    }
                }
            }
        }
        .frame(width: 54, height: 54)
        .background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(PillieTheme.sage))
        .accessibilityHidden(true)
    }

    private func seed(side: CGFloat) -> some View {
        Image("GardenSeed").resizable().scaledToFit().frame(width: side)
    }

    @ViewBuilder
    private var art: some View {
        if case .nothingPlanted = row.news {
            Image("GardenPacket").resizable().scaledToFit().frame(width: 46, height: 44)
        } else {
            // The garden has no drop of its own to draw yet, so the pill that waters it shows the can too.
            Image("GardenCan").resizable().scaledToFit().frame(width: 46)
        }
    }
}
