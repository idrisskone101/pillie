//
//  PaywallPlusIncludes.swift
//  Pillie
//

import SwiftUI

/// "Included in Plus" and the perks, two to a row. The boards on legacy terms
/// show it above their plans (App Store guideline 3.1.2(c)).
struct PaywallPlusIncludes: View {
    @Environment(\.locale) private var locale

    var body: some View {
        let perks = PilliePlusPerks.commerceKeys().map {
            PillieLocalization.string($0, table: "Commerce", locale: locale)
        }
        VStack(alignment: .leading, spacing: 10) {
            Text(PillieLocalization.string(
                "paywall.success.perks.first",
                table: "Commerce",
                locale: locale
            ))
            .font(.pillie(13, weight: .bold))
            .foregroundStyle(PillieTheme.textMuted)
            .accessibilityAddTraits(.isHeader)

            ForEach(Array(stride(from: 0, to: perks.count, by: 2)), id: \.self) { start in
                HStack(alignment: .top, spacing: 12) {
                    ForEach(start..<min(start + 2, perks.count), id: \.self) { index in
                        PaywallPerkRow(title: perks[index])
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywallPlusIncludes")
    }
}

private struct PaywallPerkRow: View {
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(PillieTheme.coral)
                .frame(width: 22, height: 22)
                .overlay {
                    PaywallCheckmark()
                        .stroke(PillieTheme.textPrimary, style: PaywallCheckmark.stroke(size: 12))
                        .frame(width: 12, height: 12)
                }
                .accessibilityHidden(true)

            Text(title)
                .font(.pillie(14, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// What Pillie Plus adds, as the "Included in Plus" list reads it.
enum PilliePlusPerks {
    /// Reading order: App blocking, Follow-up reminders, Shake to check in, Reminder messages,
    /// Reminder sound, then the garden last, only while its switch is on (ENG-304).
    private static let base = [
        "paywall.feature.app_blocking",
        "paywall.feature.smart_reminders",
        "paywall.feature.shake",
        "paywall.feature.custom_messages",
        "paywall.feature.reminder_sound.compact",
    ]

    static func commerceKeys(gardenIsOn: Bool = GardenSwitch.isOn) -> [String] {
        gardenIsOn ? base + ["paywall.feature.garden.compact"] : base
    }
}
