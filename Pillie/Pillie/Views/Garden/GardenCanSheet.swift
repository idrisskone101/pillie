import SwiftUI

/// "Grab a watering can?" (board section 15): the one question before cans are bought. A buy
/// button closes it and the screen buys once it is gone, so the plants lift in view. As tall as
/// what it holds, and it scrolls when larger text outgrows the screen.
struct GardenCanSheet: View {
    let pitch: GardenCanPitch
    let onBuy: (_ cans: Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var height: CGFloat = 420

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                Image("GardenCan")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120)
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text(GardenCopy.text(pitch.titleKey, locale: locale))
                    .font(.pillie(28, weight: .extraBold))
                    .pillieTracking(28 * -0.02)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("gardenCanSheet")
                Text(bodyText)
                    .font(.pillie(16, weight: .medium))
                    .lineSpacing(4)
                    .foregroundStyle(PillieTheme.textMuted)
                    .padding(.top, 6)
                    .padding(.horizontal, 4)
                button(pitch.primary, look: pitch.primary.cans == nil ? .off : .dark)
                    .accessibilityIdentifier("gardenCanBuy")
                    .padding(.top, 20)
                if let secondary = pitch.secondary {
                    button(secondary, look: secondary.cans == nil ? .off : .lite)
                        .accessibilityIdentifier("gardenCanBuyOne")
                        .padding(.top, 10)
                }
                Button { dismiss() } label: {
                    Text(GardenCopy.text(pitch.dismissKey, locale: locale))
                        .font(.pillie(15, weight: .bold))
                        .foregroundStyle(PillieTheme.textMuted)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: PillieTheme.quietButtonHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gardenCanLater")
                .padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
            .padding(.top, 31)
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

    private var bodyText: String {
        switch pitch.body {
        case .short(let seeds, let freeWay):
            let short = GardenCopy.formatted("garden.can.sheet.body.short", locale: locale, arguments: Garden.canPrice, seeds)
            return freeWay ? short + "\n" + GardenCopy.text("garden.can.sheet.free_way", locale: locale) : short
        case .keepsOne(let streak):
            return GardenCopy.formatted("garden.can.sheet.body.keeps_one", locale: locale, arguments: streak)
        case .keepsTwo(let streak):
            return GardenCopy.formatted("garden.can.sheet.body.keeps_two", locale: locale, arguments: streak)
        case .lastDay:
            return GardenCopy.text("garden.can.sheet.body.last_day", locale: locale)
        case .streakEnded:
            return GardenCopy.text("garden.can.sheet.body.streak_ended", locale: locale)
        }
    }

    private func button(_ button: GardenCanPitch.Button, look: GardenCanButtonStyle.Look) -> some View {
        Button {
            guard let cans = button.cans else { return }
            onBuy(cans)
        } label: {
            HStack(spacing: 6) {
                if button.cans != nil {
                    Image("GardenSeed")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                }
                Text(label(of: button))
            }
        }
        .buttonStyle(GardenCanButtonStyle(look: look))
        .disabled(button.cans == nil)
    }

    private func label(of button: GardenCanPitch.Button) -> String {
        switch button {
        case .buyOne:
            GardenCopy.formatted("garden.can.buy_for", locale: locale, arguments: Garden.canPrice)
        case .buy(let cans):
            GardenCopy.formatted("garden.can.cans_for", locale: locale, arguments: cans, cans * Garden.canPrice)
        case .short(let missing):
            GardenCopy.formatted("garden.can.more_seeds", locale: locale, arguments: missing)
        }
    }
}

/// The sheet's buttons (`.wsheet .btn`): dark, outlined (`.btn.lite`) or greyed out (`.btn.off`).
/// At accessibility sizes a label may take two lines, and the button grows to hold them.
private struct GardenCanButtonStyle: ButtonStyle {
    enum Look {
        case dark, lite, off
    }

    let look: Look

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeBody(configuration: Configuration) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return configuration.label
            .font(.pillie(17, weight: .bold))
            .lineLimit(isLarge ? 2 : 1)
            .minimumScaleFactor(isLarge ? 1 : 0.6)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, isLarge ? 10 : 0)
            .frame(minHeight: 54)
            .frame(height: isLarge ? nil : 54)
            .background(Capsule().fill(background))
            .overlay(Capsule().strokeBorder(look == .lite ? PillieTheme.hairline : .clear, lineWidth: 1.5))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch look {
        case .dark: .white
        case .lite: PillieTheme.textPrimary
        case .off: Color(hex: "A8A29E")
        }
    }

    private var background: Color {
        switch look {
        case .dark: PillieTheme.textPrimary
        case .lite: PillieTheme.cardWhite
        case .off: PillieTheme.hairline
        }
    }
}
