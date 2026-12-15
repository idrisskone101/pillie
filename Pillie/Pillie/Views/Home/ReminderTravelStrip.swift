//
//  ReminderTravelStrip.swift
//  Pillie
//

import SwiftUI

/// "Your reminder moved to 3:00 PM" in Home's slot, after the phone changed time zone
/// and the reminder kept its moment. The row opens the sheet that explains it.
struct ReminderTravelStrip: View {
    let notice: ReminderTravelNotice
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        let title = notice.stripTitle(locale: locale)
        let action = PillieLocalization.string("home.travel.strip.cta", locale: locale)
        // The X sits over the row's button so both stay real buttons.
        ZStack(alignment: .trailing) {
            Button(action: onOpen) {
                HomeStripRow(title: title) {
                    HomeStripMark(glyph: .globe, tone: .lavender, background: PillieTheme.lavender)
                } line: {
                    VStack(alignment: .leading, spacing: 0) {
                        HomeStripLine(text: PillieLocalization.string("home.travel.strip.line", locale: locale))
                        Text(action)
                            .font(.pillie(13, weight: .semibold))
                            .underline()
                            .foregroundStyle(PillieTheme.textPrimary)
                            .homeStripLineHeight()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } action: {
                    Color.clear.frame(width: 16, height: 16)
                }
                .homeStripSurface()
                .contentShape(RoundedRectangle(cornerRadius: HomeStripStyle.radius))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityHint(action)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("homeReminderTravelStripOpen")

            HomeStripCloseButton(action: onDismiss)
                .padding(.trailing, 17)
                .accessibilityIdentifier("homeReminderTravelStripDismiss")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeReminderTravelStrip")
    }
}
