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

extension ReminderTravelNotice {
    func stripTitle(locale: Locale) -> String {
        PillieLocalization.formatted("home.travel.strip.title", locale: locale, arguments: Self.text(current, locale: locale))
    }

    /// "8:00 AM in Tokyo is 3:00 PM here."
    func sheetBody(locale: Locale) -> String {
        PillieLocalization.formatted(
            "home.travel.sheet.body",
            locale: locale,
            arguments: Self.text(previous, locale: locale), city(locale: locale), Self.text(current, locale: locale)
        )
    }

    func stayTitle(locale: Locale) -> String {
        PillieLocalization.formatted("home.travel.sheet.stay.title", locale: locale, arguments: Self.text(current, locale: locale))
    }

    func earlierTitle(_ time: ReminderTimeChange.Time, locale: Locale) -> String {
        PillieLocalization.formatted("home.travel.sheet.earlier.title", locale: locale, arguments: Self.text(time, locale: locale))
    }

    static func hoursApart(_ hours: Int, locale: Locale) -> String {
        PillieLocalization.formatted("home.travel.sheet.hours_apart", locale: locale, arguments: hours)
    }

    /// The city that names the zone the trip started in: "Tokyo" for Asia/Tokyo.
    private func city(locale: Locale) -> String {
        guard let zone = TimeZone(identifier: fromIdentifier) else { return fromIdentifier }
        var style = Date.FormatStyle(locale: locale, timeZone: zone)
        style = style.timeZone(.exemplarLocation)
        return at.formatted(style)
    }

    private static func text(_ time: ReminderTimeChange.Time, locale: Locale) -> String {
        SettingsPresentation.time(hour: time.hour, minute: time.minute, locale: locale)
    }
}

extension ReminderTravelNotice: Identifiable {
    var id: Date { at }
}
