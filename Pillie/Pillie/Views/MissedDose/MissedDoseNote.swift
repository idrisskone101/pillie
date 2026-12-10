import SwiftUI

/// "The white note" (board 1, board 5): asks about a dose with no check-in, inside the card.
/// A solid white panel with the "NO CHECK-IN" eyebrow, one dashed hollow icon per dose asked
/// about, the question, and two answers tinted by the card. Only the first tap counts.
struct MissedDoseNote: View {
    let tint: Tint
    /// How many dashed icons the eyebrow draws: one per dose, three at most.
    let doses: Int
    let question: String
    let yes: String
    let no: String
    let answer: (Answer) -> Void

    enum Answer { case yes, no }

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isAnswered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: -7) {
                    ForEach(0..<min(max(doses, 1), 3), id: \.self) { _ in
                        Circle()
                            .fill(tint.iconFill)
                            .overlay(Circle().strokeBorder(tint.iconStroke, style: StrokeStyle(lineWidth: 2, dash: [3, 2.2])))
                            .frame(width: 22, height: 22)
                    }
                }
                .accessibilityHidden(true)
                Text(PillieLocalization.string("missed_dose.note.eyebrow", locale: locale))
                    .font(.pillie(11, weight: .bold))
                    .tracking(0.88)
                    .textCase(.uppercase)
                    .foregroundStyle(tint.eyebrow)
            }
            Text(question)
                .font(.pillie(18, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            buttons
                .padding(.top, 4)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("missedDoseNote")
    }

    @ViewBuilder
    private var buttons: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 8) { yesButton; noButton }
        } else {
            HStack(spacing: 8) { yesButton; noButton }
        }
    }

    private var yesButton: some View {
        button(yes) { answer(.yes) }
            .accessibilityIdentifier("missedDoseNoteYes")
    }

    private var noButton: some View {
        button(no) { answer(.no) }
            .accessibilityIdentifier("missedDoseNoteNo")
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            guard !isAnswered else { return }
            isAnswered = true
            action()
        } label: {
            Text(title)
                .font(.pillie(15, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(tint.button, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

extension MissedDoseNote {
    /// The card the note sits on picks its tints (ENG-312: coral, amber, lavender).
    enum Tint: Equatable {
        case coral, amber, lavender

        var button: Color {
            switch self {
            case .coral: Color(hex: "FFE3DF")
            case .amber: Color(hex: "FFEAD6")
            case .lavender: Color(hex: "ECE9F7")
            }
        }

        var iconFill: Color {
            switch self {
            case .coral: Color(hex: "FFF1EF")
            case .amber: Color(hex: "FFF3E6")
            case .lavender: Color(hex: "F3F1FB")
            }
        }

        var iconStroke: Color {
            switch self {
            case .coral: Color(hex: "E0766F")
            case .amber: Color(hex: "9A5B2E")
            case .lavender: Color(hex: "8B7FC7")
            }
        }

        var eyebrow: Color {
            switch self {
            case .coral: Color(hex: "B4534B")
            case .amber: Color(hex: "9A5B2E")
            case .lavender: Color(hex: "6B5FA8")
            }
        }
    }
}
