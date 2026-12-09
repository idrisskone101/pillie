import SwiftUI

/// The sheet behind the next shelf (board section 16, "Locked shelf tapped" and "Not enough
/// seeds"): when the streak opens it, and the way to open it today with seeds, or how many seeds
/// are missing. As tall as what it holds. Unlike the wall, it follows the language's direction.
struct GardenShelfSheet: View {
    let offer: ShelfOffer
    let onOpen: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var height: CGFloat = 320

    private var canOpen: Bool { offer.missing == 0 }

    var body: some View {
        // At the largest text sizes the sheet is taller than the screen, so it scrolls.
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                Text(title)
                    .font(.pillie(28, weight: .extraBold))
                    .pillieTracking(28 * -0.02)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(GardenCopy.shelfSheetBody(offer, locale: locale))
                    .font(.pillie(16, weight: .medium))
                    .lineSpacing(4)
                    .foregroundStyle(PillieTheme.textMuted)
                    .padding(.top, 6)
                primaryButton
                    .padding(.top, 20)
                Group {
                    if canOpen {
                        dismissButton("garden.shelf.wait")
                            .accessibilityIdentifier("gardenShelfWait")
                    } else {
                        dismissButton("global.action.close")
                            .accessibilityIdentifier("gardenShelfClose")
                    }
                }
                .padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 24)
            .padding(.top, 33)
            .padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(.container, edges: .bottom)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(36)
        .presentationBackground(PillieTheme.cardWhite)
    }

    private var title: String {
        canOpen
            ? GardenCopy.formatted("garden.shelf.sheet.title", locale: locale, arguments: offer.shelf)
            : GardenCopy.formatted("garden.shelf.sheet.title_short", locale: locale, arguments: offer.shelf)
    }

    private func dismissButton(_ key: String) -> some View {
        Button { dismiss() } label: {
            Text(GardenCopy.text(key, locale: locale))
                .font(.pillie(15, weight: .bold))
                .foregroundStyle(PillieTheme.textMuted)
                .frame(maxWidth: .infinity)
                .frame(minHeight: PillieTheme.quietButtonHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var primaryButton: some View {
        if canOpen {
            Button(action: onOpen) {
                HStack(spacing: 6) {
                    Image("GardenSeed")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                    Text(GardenCopy.formatted("garden.shelf.open_for", locale: locale, arguments: offer.unlock.seeds))
                }
            }
            .buttonStyle(.pillieDark)
            .accessibilityIdentifier("gardenShelfOpen")
        } else {
            Button {} label: {
                Text(GardenCopy.formatted("garden.shelf.missing_seeds", locale: locale, arguments: offer.missing))
                    .font(.pillie(18, weight: .semibold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.6)
                    .foregroundStyle(PillieTheme.textFaint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 10 : 0)
                    .frame(minHeight: PillieTheme.ctaHeight)
                    .background(Capsule().fill(PillieTheme.hairline))
            }
            .buttonStyle(.plain)
            .disabled(true)
            .accessibilityIdentifier("gardenShelfMissing")
        }
    }
}
