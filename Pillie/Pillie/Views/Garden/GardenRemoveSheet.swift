import SwiftUI

/// The question before the shears clear a living plant (board section 17): it goes, the pot is
/// free, and the seeds it cost stay spent. As tall as what it holds.
struct GardenRemoveSheet: View {
    let onRemove: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var height: CGFloat = 300

    /// The pot the sheet asks about, for `.sheet(item:)`.
    struct Pot: Identifiable {
        let id: Int
    }

    var body: some View {
        // At the largest text sizes the sheet is taller than the screen, so it scrolls.
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                Text(GardenCopy.text("garden.remove.title", locale: locale))
                    .font(.pillie(28, weight: .extraBold))
                    .pillieTracking(28 * -0.02)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(GardenCopy.text("garden.remove.body", locale: locale))
                    .font(.pillie(16, weight: .medium))
                    .lineSpacing(4)
                    .foregroundStyle(PillieTheme.textMuted)
                    .padding(.top, 6)
                Button(GardenCopy.text("garden.remove.confirm", locale: locale), action: onRemove)
                    .buttonStyle(.pillieDark)
                    .accessibilityIdentifier("gardenRemoveConfirm")
                    .padding(.top, 20)
                Button { dismiss() } label: {
                    Text(GardenCopy.text("garden.remove.keep", locale: locale))
                        .font(.pillie(15, weight: .bold))
                        .foregroundStyle(PillieTheme.textMuted)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: PillieTheme.quietButtonHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gardenRemoveKeep")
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
}
