//
//  EarlyGiftStrip.swift
//  Pillie
//

import SwiftUI

/// "Psst, your gift is waiting" in Home's slot while a grandfathered install's gift
/// is unclaimed (ADR 0008). Open brings the gift screen back.
struct EarlyGiftStrip: View {
    let content: EarlyGiftHomeContent
    let onOpen: () -> Void

    var body: some View {
        HomeStripRow(title: content.title, actionDropsWhenTight: true) {
            Image(systemName: "gift")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(PillieTheme.textPrimary)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 44, height: 44)
                .background(PillieTheme.coralLight, in: Circle())
                .accessibilityHidden(true)
        } line: {
            HomeStripLine(text: content.line)
        } action: {
            HomeStripButton(title: content.actionTitle, horizontalPadding: 14, action: onOpen)
                .accessibilityIdentifier("homeEarlyGiftOpen")
        }
        .homeStripSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeEarlyGiftStrip")
    }
}
