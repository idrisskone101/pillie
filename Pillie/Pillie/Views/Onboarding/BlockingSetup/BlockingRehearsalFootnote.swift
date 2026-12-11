import SwiftUI

/// A line over the blocking step's button: the trial it starts, or what Apple's prompt is.
struct BlockingRehearsalFootnote: View {
    let footnote: BlockingRehearsalChrome.Footnote

    var body: some View {
        switch footnote {
        case .trial(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PillieIcon(.sparkle, tone: .coral, size: 16)
                    .pillieIconBaseline(14)
                Text(text)
                    .font(.pillie(14, weight: .medium))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineSpacing(3)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .allowsTightening(true)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("appBlockingTrialLine")
        case .apple(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PillieIcon(.lock, size: 16)
                    .foregroundStyle(PillieTheme.textMuted)
                    .pillieIconBaseline(13)
                Text(text)
                    .font(.pillie(13, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .allowsTightening(true)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
