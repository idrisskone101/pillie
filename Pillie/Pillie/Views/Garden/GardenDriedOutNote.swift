import SwiftUI

/// "The garden dried out" (board section 17, "Coming back to it"): the sheet shown once, the
/// first time the pane shows a dead plant. Not now and a swipe down close it the same way.
/// As tall as what it holds, and it scrolls when larger text outgrows the screen.
struct GardenDriedOutNote: View {
    let onClear: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var height: CGFloat = 360

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                Capsule()
                    .fill(PillieTheme.hairlineStrong)
                    .frame(width: 36, height: 5)
                    .accessibilityHidden(true)
                Text(GardenCopy.text("garden.dried_out.title", locale: locale))
                    .font(.pillieExtraBold(24))
                    .pillieTracking(-0.24)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("gardenDriedOutNote")
                    .padding(.top, 22)
                Text(GardenCopy.text("garden.dried_out.body", locale: locale))
                    .font(.pillie(16))
                    .foregroundStyle(PillieTheme.textMuted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                Button(action: onClear) {
                    Text(GardenCopy.text("garden.dried_out.clear", locale: locale))
                }
                .buttonStyle(.pillieDark)
                .accessibilityIdentifier("gardenDriedOutClear")
                .padding(.top, 28)
                Button {
                    dismiss()
                } label: {
                    Text(GardenCopy.text("global.action.not_now", locale: locale))
                        .font(.pillie(15, weight: .bold))
                        .foregroundStyle(PillieTheme.textMuted)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gardenDriedOutLater")
                .padding(.top, 6)
            }
            .multilineTextAlignment(.center)
            .padding(.top, 12)
            .padding(.horizontal, 28)
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(PillieTheme.bg.ignoresSafeArea())
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(34)
        .presentationBackground(PillieTheme.bg)
    }
}
