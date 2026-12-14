//
//  HomeStripRow.swift
//  Pillie
//

import SwiftUI

/// Every strip in Home's slot is this row: a round mark, a title, one line, and
/// one trailing action (board "A2 · States and modules", ENG-264).
///
/// A long title wraps beside the button. Japanese and Chinese break a title
/// mid-word, so in those languages a button that does not fit beside a
/// one-line title drops under the words instead. At the accessibility text
/// sizes every action drops under the words.
struct HomeStripRow<Mark: View, Line: View, Action: View>: View {
    let title: String
    var actionDropsWhenTight = false
    @ViewBuilder let mark: Mark
    @ViewBuilder let line: Line
    @ViewBuilder let action: Action

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            stacked
        } else if actionDropsWhenTight, breaksTitlesMidWord {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    words(oneLineTitle: true)
                    action
                }
                stacked
            }
        } else {
            HStack(spacing: 14) {
                words(oneLineTitle: false)
                action
            }
        }
    }

    private var breaksTitlesMidWord: Bool {
        ["ja", "zh"].contains(locale.language.languageCode?.identifier ?? "")
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 12) {
            words(oneLineTitle: false)
            action.padding(.leading, 58)
        }
    }

    private func words(oneLineTitle: Bool) -> some View {
        HStack(spacing: 14) {
            mark
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.pillie(16, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .paperLineHeight(20, fontSize: 16)
                    .fixedSize(horizontal: oneLineTitle, vertical: true)
                // Only the title decides whether the button fits beside it; the line wraps.
                WrapsToProposal { line }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Reports no ideal width, so `ViewThatFits` measures the title and the button
/// alone, and wraps its content to whatever width it is given.
private struct WrapsToProposal: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        guard let width = proposal.width, width.isFinite else {
            return CGSize(width: 0, height: subview.sizeThatFits(.unspecified).height)
        }
        return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        subviews.first?.place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
        )
    }
}

/// The strip's grey second line.
struct HomeStripLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pillie(13, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
            .homeStripLineHeight()
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The 44 round mark with one icon from the set, in the strip's tone.
struct HomeStripMark: View {
    let glyph: PillieIcon.Glyph
    let tone: PillieIcon.Tone
    let background: Color
    var iconSize: CGFloat = 22

    var body: some View {
        PillieIcon(glyph, tone: tone, size: iconSize)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: 44, height: 44)
            .background(background, in: Circle())
    }
}

/// The strip's pill button: dark for the strip's main ask, grey for a quieter one.
struct HomeStripButton: View {
    enum Style {
        case dark
        case quiet
    }

    let title: String
    var style: Style = .dark
    var horizontalPadding: CGFloat = 16
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.pillie(14, weight: .semibold))
                .foregroundStyle(style == .dark ? .white : PillieTheme.textPrimary)
                .lineLimit(1)
                .frame(minHeight: 18)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 9)
                .background(style == .dark ? PillieTheme.dark : HomeStripStyle.quietFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

/// The quiet X that closes a strip. The hit area reaches past the 16 point icon.
struct HomeStripCloseButton: View {
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            PillieIcon(.x, tone: .muted, size: 16)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-12)
        .accessibilityLabel(PillieLocalization.string("global.action.close", locale: locale))
    }
}

enum HomeStripStyle {
    static let radius: CGFloat = 24
    static let border = PillieTheme.sage.opacity(0.9)
    /// "Reminders are off" is the one strip with an amber edge.
    static let amberBorder = PillieTheme.amber.opacity(0.45)
    static let quietFill = Color(hex: "F5F5F4")
}

extension View {
    /// The board's 18 point line height for the 13 point lines (Allo sets 16).
    func homeStripLineHeight() -> some View {
        lineSpacing(2).padding(.vertical, 1)
    }

    /// The white strip surface. The board's padding sits inside its 1 point
    /// border (CSS border-box), so each side gets one point more here.
    func homeStripSurface(
        border: Color = HomeStripStyle.border,
        top: CGFloat = 14,
        bottom: CGFloat = 14
    ) -> some View {
        padding(.top, top + 1)
            .padding(.bottom, bottom + 1)
            .padding(.horizontal, 17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: HomeStripStyle.radius))
            .overlay(
                RoundedRectangle(cornerRadius: HomeStripStyle.radius)
                    .strokeBorder(border, lineWidth: 1)
            )
            .shadow(color: PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
    }
}
