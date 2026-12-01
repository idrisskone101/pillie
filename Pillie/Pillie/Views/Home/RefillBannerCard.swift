//
//  RefillBannerCard.swift
//  Pillie
//
//  The supply strip in Home's slot once a patch or ring cycle has run out
//  (ENG-264). A finished pill pack has no strip: its card starts the next pack
//  (ENG-256).
//

import SwiftUI

struct RefillBannerCard: View {
    @Environment(PillStore.self) var store
    @Environment(\.locale) private var locale
    let onRefill: () -> Void

    var body: some View {
        HomeStripRow(title: SettingsPresentation.supplyReminderTitle(method: store.pack.method, locale: locale), actionDropsWhenTight: true) {
            HomeStripMark(glyph: .refresh, tone: .ink, background: PillieTheme.coral)
        } line: {
            HomeStripLine(text: PillieLocalization.string("today.refill.detail.cycle", locale: locale))
        } action: {
            HomeStripButton(
                title: PillieLocalization.string("today.pack.start_new.confirm", locale: locale),
                style: .quiet,
                action: onRefill
            )
            .accessibilityIdentifier("homeRefillStripStart")
        }
        .homeStripSurface()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeRefillStrip")
    }
}

#Preview {
    RefillBannerCard(onRefill: {})
        .padding()
        .background(PillieTheme.bg)
        .environment(PillStore.previewStore())
}
