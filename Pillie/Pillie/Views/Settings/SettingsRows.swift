//
//  SettingsRows.swift
//  Pillie
//

import SwiftUI

/// The pieces the Settings root is built from (Paper, A2 · Touch, refined).

struct SettingsSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.pillie(12, weight: .bold))
            .pillieTracking(1.92)
            .textCase(.uppercase)
            .foregroundStyle(PillieTheme.textMuted)
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A white card of rows. Rows are separated with `SettingsRowDivider`.
struct SettingsCard<Content: View>: View {
    /// The root's cards are 28; the sub-screens' are 24.
    var cornerRadius: CGFloat = PillieTheme.cardRadius
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(PillieTheme.cardWhite)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(PillieTheme.sageHalf, lineWidth: 1)
        )
        .shadow(color: PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
    }
}

struct SettingsRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(SettingsRowMetrics.divider)
            .frame(height: 1)
    }
}

enum SettingsRowMetrics {
    static let iconSize: CGFloat = 22
    static let iconGap: CGFloat = 12
    static let leading: CGFloat = 20
    static let divider = Color(hex: "F0EEEA")
    static let control = Color(hex: "F5F5F4")
    static let chevron = Color(hex: "A8A29E")
}

/// What a row shows on its trailing side.
enum SettingsRowValue: Equatable {
    case none
    case text(String)
    /// The feature needs Plus: the word in coral with a lock.
    case plus
}

/// A row that opens something: icon, title, value, chevron.
struct SettingsNavigationRow: View {
    let glyph: PillieIcon.Glyph
    var tone: PillieIcon.Tone = .coral
    let title: String
    var value: SettingsRowValue = .none
    /// A second line under the title, always stacked (ENG-322, board 3F). A row has this or
    /// a `value`, never both.
    var subtitle: String?
    var trailing: CGFloat = 20
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: SettingsRowMetrics.iconGap) {
                PillieIcon(glyph, tone: tone, size: SettingsRowMetrics.iconSize)
                // Title and value share the line when both fit whole. Otherwise
                // (long languages, large text) the value moves under the title and
                // both wrap, so neither shrinks to an ellipsis.
                if let subtitle {
                    subtitled(subtitle)
                } else if dynamicTypeSize.isAccessibilitySize {
                    stacked
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 4) {
                            titleText.fixedSize()
                            Spacer(minLength: 4)
                            valueText.fixedSize()
                        }
                        stacked
                    }
                }
                PillieIcon(.chevronRight, tone: .muted, size: 16)
            }
            .padding(.leading, SettingsRowMetrics.leading)
            .padding(.trailing, trailing)
            .padding(.vertical, 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 4) {
            titleText.fixedSize(horizontal: false, vertical: true)
            valueText.fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func subtitled(_ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            titleText.fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.pillie(15))
                .foregroundStyle(PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var titleText: some View {
        Text(title)
            .font(.pillie(16, weight: .bold))
            .foregroundStyle(PillieTheme.textPrimary)
    }

    @ViewBuilder
    private var valueText: some View {
        switch value {
        case .none:
            EmptyView()
        case .text(let text):
            Text(text)
                .font(.pillie(15))
                .foregroundStyle(PillieTheme.textMuted)
        case .plus:
            HStack(spacing: 4) {
                PillieIcon(.lock, tone: .coral, size: 16)
                Text(verbatim: "Plus")
                    .font(.pillie(15, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
            }
        }
    }
}

/// Stepping through a setting's allowed values. A stored value outside the
/// list (an older default) steps to its nearest neighbour.
enum SettingsStepper {
    static func neighbor(of value: Int, in options: [Int], up: Bool) -> Int? {
        up ? options.first { $0 > value } : options.last { $0 < value }
    }
}

/// A row that edits a number in place with minus and plus (Follow up every,
/// Repeat up to). VoiceOver reads it as one adjustable control; each button
/// is labeled with the value it moves to.
struct SettingsStepperRow: View {
    /// nil on a sub-screen, whose rows carry no icon.
    let glyph: PillieIcon.Glyph?
    let title: String
    let value: String
    /// The value one step down and up, or nil at the end of the range.
    let lower: String?
    let higher: String?
    let identifier: String
    /// A value that is a phrase, not a number, takes two lines in a fixed column.
    var valueWraps = false
    let onStep: (_ up: Bool) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Large text stacks the controls under the title, starting where the
        // title starts, so the icon keeps the column the other rows use.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .settingsRowTitle, spacing: 10))
            : AnyLayout(HStackLayout(spacing: SettingsRowMetrics.iconGap))
        layout {
            HStack(spacing: SettingsRowMetrics.iconGap) {
                if let glyph {
                    PillieIcon(glyph, tone: .coral, size: SettingsRowMetrics.iconSize)
                }
                Text(title)
                    .font(.pillie(16, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .alignmentGuide(.settingsRowTitle) { $0[.leading] }
            }
            // Takes the whole gap to the controls (no spacer), so "Follow up
            // every" stays on one line on a 390 pt wide iPhone.
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: if higher != nil { onStep(true) }
                case .decrement: if lower != nil { onStep(false) }
                @unknown default: break
                }
            }
            .accessibilityIdentifier(identifier)
            HStack(spacing: 4) {
                stepButton(.minus, target: lower, up: false)
                Text(value)
                    .font(.pillie(16, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(PillieTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(valueWraps ? 2 : 1)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: 66, idealWidth: valueWraps ? 132 : nil)
                    .accessibilityHidden(true)
                stepButton(.plus, target: higher, up: true)
            }
            // The controls keep their width; a long title wraps beside them.
            .fixedSize()
        }
        .padding(.leading, SettingsRowMetrics.leading)
        .padding(.trailing, 16)
        .padding(.vertical, 14)
    }

    private func stepButton(_ glyph: PillieIcon.Glyph, target: String?, up: Bool) -> some View {
        Button {
            onStep(up)
        } label: {
            PillieIcon(glyph, tone: .ink, size: 18)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 34, height: 34)
                .background(SettingsRowMetrics.control, in: Circle())
                .opacity(target == nil ? 0.35 : 1)
                .contentShape(Circle())
        }
        .buttonStyle(SettingsPressStyle())
        .disabled(target == nil)
        .accessibilityLabel(target.map { "\(title), \($0)" } ?? title)
        .accessibilityIdentifier("\(identifier).\(up ? "increase" : "decrease")")
    }
}

/// A row with a switch (Break-week notice).
struct SettingsToggleRow: View {
    /// nil on a sub-screen, whose rows carry no icon.
    let glyph: PillieIcon.Glyph?
    var tone: PillieIcon.Tone = .coral
    let title: String
    /// What the switch does, under the title.
    var detail: String?
    let isOn: Binding<Bool>

    var body: some View {
        Toggle(isOn: isOn) {
            HStack(spacing: SettingsRowMetrics.iconGap) {
                if let glyph {
                    PillieIcon(glyph, tone: tone, size: SettingsRowMetrics.iconSize)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.pillie(16, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)
                    if let detail {
                        Text(detail)
                            .font(.pillie(13))
                            .foregroundStyle(PillieTheme.textMuted)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(PillieSwitchStyle())
        .padding(.horizontal, SettingsRowMetrics.leading)
        .padding(.vertical, 14)
    }
}

/// The ink switch from the board: 52 by 32, a 26 white thumb. The thumb
/// moves on Commit; Reduce Motion fades it on the calmer timing.
struct PillieSwitchStyle: ToggleStyle {
    /// Ink on white rows; coral on the dark App blocking card.
    var onTrack: Color = PillieTheme.textPrimary

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            InteractionFeedback.live.perform(.lowRiskTap)
            #if DEBUG
            HapticTrace.note("switch")
            #endif
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 8)
                Capsule()
                    .fill(configuration.isOn ? onTrack : PillieTheme.hairline)
                    .frame(width: 52, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(.white)
                            .frame(width: 26, height: 26)
                            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                            .padding(3)
                    }
                    .animation(
                        PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: accessibilityReduceMotion),
                        value: configuration.isOn
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// A light press for the round stepper buttons: they dip, then settle on Commit.
struct SettingsPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !accessibilityReduceMotion ? 0.92 : 1)
            .animation(PillieMotion.animation(for: .commitSpring), value: configuration.isPressed)
    }
}

private extension HorizontalAlignment {
    enum SettingsRowTitle: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[.leading] }
    }

    static let settingsRowTitle = HorizontalAlignment(SettingsRowTitle.self)
}
