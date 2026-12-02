//
//  HomeHeader.swift
//  Pillie
//

import SwiftUI

/// Home's A2 header: the date and avatar, then "Today" with the streak chip.
struct HomeHeader: View {
    let date: String
    /// Nil hides the chip: a streak of zero is never shown.
    let streak: Int?
    let onAvatarTap: (() -> Void)?

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(date)
                    .font(.pillie(15, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 12)
                avatar
            }

            HStack(spacing: 12) {
                Text(PillieLocalization.string("today.navigation.title", locale: locale))
                    .font(.pillie(42, weight: .extraBold))
                    .pillieTracking(42 * -0.02)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .allowsTightening(true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let streak {
                    HomeStreakChip(count: streak)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
        }
    }

    @ViewBuilder
    private var avatar: some View {
        if let onAvatarTap {
            Button(action: onAvatarTap) { HomeAvatarLogoBadge() }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: "Developer menu"))
                .accessibilityIdentifier("developerMenuAvatarButton")
        } else {
            HomeAvatarLogoBadge()
        }
    }
}

/// The streak in the title row. It appears with the first check-in, reading 1.
private struct HomeStreakChip: View {
    let count: Int

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 6) {
            PillieIcon(.flame, tone: .coral, size: 20)
            Text(count, format: .number.locale(locale))
                .font(.pillie(20, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .contentTransition(.numericText(value: Double(count)))
        }
        .padding(.vertical, 8)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .background {
            Capsule()
                .fill(PillieTheme.cardWhite)
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .overlay(Capsule().strokeBorder(Self.border, lineWidth: 1))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(PillieLocalization.string("today.streak.title", locale: locale)), \(count.formatted(.number.locale(locale)))"))
        .accessibilityIdentifier("homeStreakChip")
    }

    private static let border = Color(hex: "F0EEEA")
}
