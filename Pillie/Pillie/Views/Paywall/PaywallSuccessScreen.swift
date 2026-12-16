//
//  PaywallSuccessScreen.swift
//  Pillie
//
//  Covers the paywall once a purchase or restore lands.
//

import SwiftUI

struct PaywallSuccessScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let content: PaywallSuccessContent
    let onDone: () -> Void

    @State private var isRevealed = false
    @AccessibilityFocusState private var isTitleFocused: Bool

    private var rows: RowSequence {
        RowSequence(perkCount: content.perks.count, hasReminder: content.reminder != nil)
    }

    var body: some View {
        PaywallCoverPage {
            message
        } footer: {
            footer
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywallSuccessScreen")
        .task {
            // Rows reveal after the hidden first frame, so their fades have a start.
            await Task.yield()
            isRevealed = true
            try? await Task.sleep(for: reduceMotion ? PaywallSuccessMotion.reducedSettled : PaywallSuccessMotion.settled)
            guard !Task.isCancelled else { return }
            isTitleFocused = true
        }
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(content.title)
                .font(.pillie(30, weight: .black))
                .pillieTracking(-0.9)
                .foregroundStyle(PillieTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
                .accessibilityIdentifier("paywallSuccessTitle")
                .successRow(rows.title, isRevealed: isRevealed)

            Text(content.receipt)
                .font(.pillie(14, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .padding(.vertical, 7)
                .padding(.horizontal, 14)
                .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: 18))
                .accessibilityIdentifier("paywallSuccessReceipt")
                .padding(.top, 12)
                .successRow(rows.receipt, isRevealed: isRevealed)

            PaywallSuccessPerks(
                label: content.perksLabel,
                perks: content.perks,
                rows: rows,
                isRevealed: isRevealed
            )
            .padding(.top, 24)

            if let reminder = content.reminder {
                PaywallSuccessReminderCard(reminder: reminder)
                    .padding(.top, 16)
                    .successRow(rows.reminder, isRevealed: isRevealed)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button(action: onDone) {
                Text(content.button)
                    .font(.pillie(17, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background {
                        Capsule()
                            .fill(PillieTheme.textPrimary)
                            .shadow(color: PillieTheme.textPrimary.opacity(0.25), radius: 7.5, y: 8)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("paywallSuccessDone")
            .successRow(rows.button, isRevealed: isRevealed)

            if let manageLine = content.manageLine {
                Text(manageLine)
                    .font(.pillie(13, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .successRow(rows.manage, isRevealed: isRevealed)
            }
        }
    }
}

/// Each row's place in the fade-up sequence. An absent reminder card closes its gap.
private struct RowSequence {
    let perkCount: Int
    let hasReminder: Bool

    let title = 0
    let receipt = 1
    /// The perks label rides with the first perk.
    func perk(_ index: Int) -> Int { 2 + index }
    var reminder: Int { perk(perkCount) }
    var button: Int { hasReminder ? reminder + 1 : reminder }
    var manage: Int { button + 1 }
}

private struct PaywallSuccessPerks: View {
    let label: String
    let perks: [PlusHighlightRow]
    let rows: RowSequence
    let isRevealed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.pillie(13, weight: .bold))
                .foregroundStyle(PillieTheme.textMuted)
                .successRow(rows.perk(0), isRevealed: isRevealed)

            VStack(spacing: 8) {
                ForEach(Array(perks.enumerated()), id: \.element.highlight) { index, perk in
                    perkRow(perk)
                        .successRow(rows.perk(index), isRevealed: isRevealed)
                }
            }
            .padding(.top, 8)
        }
    }

    private func perkRow(_ perk: PlusHighlightRow) -> some View {
        HStack(spacing: 10) {
            PaywallCheckmark()
                .stroke(PillieTheme.textPrimary, style: PaywallCheckmark.stroke(size: 12))
                .frame(width: 12, height: 12)
                .frame(width: 22, height: 22)
                .background(.white, in: Circle())
                .accessibilityHidden(true)

            Text(perk.label)
                .font(.pillie(15, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 11)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .background(perk.highlight.tint, in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct PaywallSuccessReminderCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let reminder: PaywallSuccessContent.Reminder

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    var body: some View {
        layout {
            VStack(alignment: .leading, spacing: 1) {
                Text(reminder.label)
                    .font(.pillie(13, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
                Text(reminder.when)
                    .font(.pillie(16, weight: .bold))
                    .foregroundStyle(PillieTheme.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(reminder.step)
                .font(.pillie(13, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .padding(.vertical, 5)
                .padding(.horizontal, 10)
                .background(Self.chipFill, in: RoundedRectangle(cornerRadius: 18))
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 16)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PillieTheme.cardWhite)
                .strokeBorder(Self.border, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("paywallSuccessReminder")
    }

    private static let chipFill = Color(hex: "F3F0EC")
    private static let border = Color(hex: "EDE9E5")
}

private struct SuccessRow: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let index: Int
    let isRevealed: Bool

    func body(content: Content) -> some View {
        content.animation(PaywallSuccessMotion.row(index)) {
            $0.opacity(isRevealed || reduceMotion ? 1 : 0)
                .offset(y: isRevealed || reduceMotion ? 0 : PaywallSuccessMotion.rowRise)
        }
    }
}

private extension View {
    func successRow(_ index: Int, isRevealed: Bool) -> some View {
        modifier(SuccessRow(index: index, isRevealed: isRevealed))
    }
}
