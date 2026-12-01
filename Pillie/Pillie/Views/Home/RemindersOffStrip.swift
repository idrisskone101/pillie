//
//  RemindersOffStrip.swift
//  Pillie
//

import SwiftUI
import UIKit

/// "Reminders are off" in Home's slot: notifications were refused before the
/// first reminder, so no nudge comes at the reminder time (ENG-256, ENG-264).
/// "Turn on" opens the app's notification settings.
struct RemindersOffStrip: View {
    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL

    var body: some View {
        let reminderTime = SettingsPresentation.time(
            hour: store.reminderHour,
            minute: store.reminderMinute,
            locale: locale
        )
        HomeStripRow(title: PillieLocalization.string("today.reminders_off", locale: locale), actionDropsWhenTight: true) {
            HomeStripMark(
                glyph: .bellOff,
                tone: .amber,
                background: PillieTheme.amber.opacity(0.22),
                iconSize: 24
            )
        } line: {
            HomeStripLine(text: PillieLocalization.formatted(
                "today.reminders_off.detail",
                locale: locale,
                arguments: reminderTime
            ))
        } action: {
            HomeStripButton(
                title: PillieLocalization.string("today.reminders_off.turn_on", locale: locale),
                action: openNotificationSettings
            )
            .accessibilityIdentifier("remindersOffTurnOn")
        }
        .homeStripSurface(border: HomeStripStyle.amberBorder)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeRemindersOffStrip")
    }

    private func openNotificationSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        openURL(url)
    }
}

#Preview {
    RemindersOffStrip()
        .padding()
        .background(PillieTheme.bg)
        .environment(PillStore.previewStore())
}
