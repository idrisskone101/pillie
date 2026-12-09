import SwiftUI

/// A short line in a white pill under the header (the board's `.toast`). It
/// fades in, stays about 3 seconds and fades out. A new line replaces the one showing and
/// starts the clock again. VoiceOver reads it out. It never takes a touch.
struct GardenToast: View {
    @Binding var message: Message?
    let isUpClose: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    struct Message: Hashable {
        let text: String
        /// Two cuts in a row say the same words, and the second still restarts the clock.
        private let id = UUID()

        init(_ text: String) {
            self.text = text
        }
    }

    /// 10 pt under the header, measured from the top safe area: the wall's title row ends about
    /// 118 pt down, the close shelf's name and hint about 56.
    static let wallTop: CGFloat = 128
    static let closeTop: CGFloat = 66
    static let shownFor: Duration = .seconds(3.2)

    var body: some View {
        ZStack {
            if let message {
                Text(message.text)
                    .font(.pillie(15, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background {
                        Capsule()
                            .fill(PillieTheme.cardWhite)
                            .shadow(color: PillieTheme.textPrimary.opacity(0.14), radius: 9, y: 8)
                    }
                    .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                    .id(message)
                    .transition(.opacity)
                    .accessibilityIdentifier("gardenToast")
            }
        }
        .padding(.top, isUpClose ? Self.closeTop : Self.wallTop)
        .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: message)
        .allowsHitTesting(false)
        .task(id: message) {
            guard let message else { return }
            AccessibilityNotification.Announcement(message.text).post()
            try? await Task.sleep(for: Self.shownFor)
            guard !Task.isCancelled else { return }
            self.message = nil
        }
    }
}
