//
//  LegacySunsetStrip.swift
//  Pillie
//

import SwiftUI

/// "Free reminders end" in Home's slot during a grandfathered install's 7
/// free days (ADR 0008). The mark counts down and turns amber near the end.
struct LegacySunsetStrip: View {
    let content: LegacySunsetHomeContent
    let onSeePlans: () -> Void

    var body: some View {
        HomeStripRow(title: content.title, actionDropsWhenTight: true) {
            mark
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 44, height: 44)
                .background(markFill, in: Circle())
                .accessibilityHidden(true)
        } line: {
            HomeStripLine(text: content.line)
        } action: {
            HomeStripButton(title: content.actionTitle, horizontalPadding: 14, action: onSeePlans)
                .accessibilityIdentifier("homeLegacySunsetSeePlans")
        }
        .homeStripSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeLegacySunsetStrip")
    }

    @ViewBuilder private var mark: some View {
        if let number = content.markNumber {
            Text(number)
                .font(.pillie(20, weight: .extraBold))
                .foregroundStyle(PillieTheme.textPrimary)
        } else {
            PillieIcon(.bell, tone: .ink, size: 22)
        }
    }

    private var markFill: Color {
        switch content.urgency {
        case .calm: PillieTheme.coralLight
        case .soon: PillieTheme.amber.opacity(0.25)
        case .lastDay: PillieTheme.amber
        }
    }
}
