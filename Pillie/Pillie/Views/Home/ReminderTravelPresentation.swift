//
//  ReminderTravelPresentation.swift
//  Pillie
//

import Foundation

/// The words Home's time zone strip and its sheet say about a reminder that moved.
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

    /// The city that names the zone the trip started in: "Tokyo" for Asia/Tokyo. A zone
    /// with no city, such as GMT, goes by its short name.
    private func city(locale: Locale) -> String {
        guard let zone = TimeZone(identifier: fromIdentifier) else { return fromIdentifier }
        guard fromIdentifier.contains("/"), !fromIdentifier.hasPrefix("Etc/") else {
            return zone.localizedName(for: .shortGeneric, locale: locale) ?? fromIdentifier
        }
        return at.formatted(Date.FormatStyle(locale: locale, timeZone: zone).timeZone(.exemplarLocation))
    }

    private static func text(_ time: ReminderTimeChange.Time, locale: Locale) -> String {
        SettingsPresentation.time(hour: time.hour, minute: time.minute, locale: locale)
    }
}

extension ReminderTravelNotice: Identifiable {
    var id: Date { at }
}
