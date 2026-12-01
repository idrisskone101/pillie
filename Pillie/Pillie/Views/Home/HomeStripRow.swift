//
//  HomeStripRow.swift
//  Pillie
//

import SwiftUI

/// Every strip in Home's slot is this row: a round mark, a title, one line, and
/// one trailing action (board "A2 · States and modules", ENG-264). At the
/// accessibility text sizes the action drops under the words.
struct HomeStripRow<Mark: View, Line: View, Action: View>: View {
    let title: String
    @ViewBuilder let mark: Mark
    @ViewBuilder let line: Line
    @ViewBuilder let action: Action

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 14))
        layout {
            HStack(spacing: 14) {
                mark
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.pillie(16, weight: .semibold))
                        .foregroundStyle(PillieTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    line
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            action
        }
    }
}

extension HomeStripRow where Action == EmptyView {
    init(title: String, @ViewBuilder mark: () -> Mark, @ViewBuilder line: () -> Line) {
        self.init(title: title, mark: mark, line: line, action: { EmptyView() })
    }
}

/// The strip's grey second line.
struct HomeStripLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pillie(13, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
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
    /// The white strip surface. Only the slot's own row padding differs by strip.
    func homeStripSurface(
        border: Color = HomeStripStyle.border,
        top: CGFloat = 14,
        bottom: CGFloat = 14
    ) -> some View {
        padding(.top, top)
            .padding(.bottom, bottom)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: HomeStripStyle.radius))
            .overlay(
                RoundedRectangle(cornerRadius: HomeStripStyle.radius)
                    .strokeBorder(border, lineWidth: 1)
            )
            .shadow(color: PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
    }
}
