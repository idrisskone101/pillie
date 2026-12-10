import SwiftUI

/// The white row a card shows after an answer or a late check-in: what happened, and "Where
/// to check", which opens the missed dose page with `label`. At accessibility text sizes the
/// two stack, so neither breaks mid-word.
struct MissedDoseLine: View {
    let text: String
    let label: MissedDosePageLabel
    let open: (MissedDosePageLabel) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        Button { open(label) } label: {
            layout {
                Text(text)
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 2) {
                    Text(PillieLocalization.string("missed_dose.line.where_to_check"))
                        .font(.pillie(13, weight: .semibold))
                        .underline(true, color: PillieTheme.textPrimary)
                        .foregroundStyle(PillieTheme.textPrimary)
                    PillieIcon(.chevronRight, tone: .ink, size: 14)
                }
                .frame(minHeight: 34)
                .padding(.trailing, 4)
            }
            .padding(.vertical, 8)
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("missedDoseLine")
    }
}
