//
//  ProtectionOffCard.swift
//  Pillie
//
//  The "App blocking is off" strip in Home's slot (issue #167, ENG-264): after
//  Plus Access ends for a user with saved blocker configuration, blocking has
//  stopped and this strip says so. The user must never believe blocking is
//  active when it is not. Persistent (no dismissal): it is the way back to the
//  upgrade path until access returns. Copy and gating live in
//  ProtectionOffCardContent (value-type tested).
//

import SwiftUI

struct ProtectionOffCard: View {
    let content: ProtectionOffCardContent
    let onPrimaryAction: () -> Void

    var body: some View {
        HomeStripRow(title: content.title, actionDropsWhenTight: true) {
            HomeStripMark(glyph: .shieldOff, tone: .ink, background: HomeStripStyle.quietFill)
        } line: {
            HomeStripLine(text: content.detail)
        } action: {
            HomeStripButton(title: content.ctaTitle, horizontalPadding: 14, action: onPrimaryAction)
                .accessibilityIdentifier("homeProtectionOffCardCTA")
        }
        .homeStripSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeProtectionOffCard")
    }
}

#Preview {
    ProtectionOffCard(
        content: ProtectionOffCardContent.make(
            hasPlusAccess: false,
            blockerConfigSaved: true
        )!,
        onPrimaryAction: {}
    )
    .padding(20)
    .background(PillieTheme.bg)
}
