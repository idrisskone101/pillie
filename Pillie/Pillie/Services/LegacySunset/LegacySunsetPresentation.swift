//
//  LegacySunsetPresentation.swift
//  Pillie
//
//  Copy for the legacy sunset's notice, Home chip and strip. Value types, so
//  the day counts and dates are tested without a view.
//

import Foundation

struct LegacySunsetNoticeContent: Equatable {
    static let shownStorageKey = "legacySunsetNoticeShown"

    let daysLeft: Int
    let tileNumber: String
    let handwritten: String
    let title: String
    /// Markdown: the free-until date is bold.
    let body: String
    let freeRow: String
    let thenRow: String
    let promise: String
    let primaryAction: String
    let secondaryAction: String

    /// Nil once the 7 days are over: the wall speaks then.
    static func make(
        sunset: LegacySunset,
        calendar: Calendar,
        now: Date,
        locale: Locale = PillieLocalization.appLocale
    ) -> LegacySunsetNoticeContent? {
        guard case .free(let daysLeft) = sunset.phase(calendar: calendar, now: now) else { return nil }
        let days = max(daysLeft, 1)
        func commerce(_ key: String, _ arguments: CVarArg...) -> String {
            String(
                format: PillieLocalization.string(key, table: "Commerce", locale: locale),
                locale: locale,
                arguments: arguments
            )
        }
        let lastFreeDay = LegacySunsetDates.string(
            sunset.lastFreeDay(calendar: calendar),
            .weekdayMonthDay,
            calendar: calendar,
            locale: locale
        )
        return LegacySunsetNoticeContent(
            daysLeft: days,
            tileNumber: days.formatted(.number.locale(locale)),
            handwritten: commerce(days == 1 ? "legacy_sunset.notice.handwritten.one" : "legacy_sunset.notice.handwritten.other"),
            title: commerce("legacy_sunset.notice.title"),
            body: commerce("legacy_sunset.notice.body", lastFreeDay),
            freeRow: commerce("legacy_sunset.notice.row.free_days", Int64(days)),
            thenRow: commerce("legacy_sunset.notice.row.then_plus"),
            promise: commerce("legacy_sunset.notice.promise"),
            primaryAction: commerce("legacy_sunset.notice.see_options"),
            secondaryAction: commerce("legacy_sunset.notice.not_now")
        )
    }

    /// Once, on the first Home pass of the 7 days. Closing it does not pause them.
    static func isDue(sunset: LegacySunset?, hasPlusAccess: Bool, alreadyShown: Bool, calendar: Calendar, now: Date) -> Bool {
        guard let sunset, !hasPlusAccess, !alreadyShown else { return false }
        if case .free = sunset.phase(calendar: calendar, now: now) { return true }
        return false
    }
}

/// `fullScreenCover(item:)` identity: the content is fixed while it is up.
extension LegacySunsetNoticeContent: Identifiable {
    var id: Int { daysLeft }
}

struct LegacySunsetHomeContent: Equatable {
    enum Urgency: Equatable {
        case calm
        /// The last 3 days before the last one: amber, faded.
        case soon
        /// The last free day: solid amber.
        case lastDay
    }

    let chipLabel: String
    /// Days left before the last free day. Nil on the last free day, which shows the bell.
    let markNumber: String?
    let urgency: Urgency
    let title: String
    let line: String
    let actionTitle: String

    static func make(
        sunset: LegacySunset,
        calendar: Calendar,
        now: Date,
        locale: Locale = PillieLocalization.appLocale
    ) -> LegacySunsetHomeContent? {
        guard case .free(let daysLeft) = sunset.phase(calendar: calendar, now: now) else { return nil }
        func commerce(_ key: String, _ arguments: CVarArg...) -> String {
            String(
                format: PillieLocalization.string(key, table: "Commerce", locale: locale),
                locale: locale,
                arguments: arguments
            )
        }
        let lastFreeDay = LegacySunsetDates.string(
            sunset.lastFreeDay(calendar: calendar),
            .shortMonthDay,
            calendar: calendar,
            locale: locale
        )
        let urgency: Urgency = switch daysLeft {
        case 0: .lastDay
        case 1...3: .soon
        default: .calm
        }
        let line = switch daysLeft {
        case 0: commerce("legacy_sunset.strip.last_day.line")
        case 1: commerce("legacy_sunset.strip.line.tomorrow", lastFreeDay)
        default: commerce("legacy_sunset.strip.line", Int64(daysLeft), lastFreeDay)
        }
        return LegacySunsetHomeContent(
            chipLabel: commerce("legacy_sunset.chip", lastFreeDay),
            markNumber: daysLeft == 0 ? nil : daysLeft.formatted(.number.locale(locale)),
            urgency: urgency,
            title: commerce(daysLeft == 0 ? "legacy_sunset.strip.last_day.title" : "legacy_sunset.strip.title"),
            line: line,
            actionTitle: commerce("legacy_sunset.strip.see_plans")
        )
    }
}

/// Sunset dates in the app language, by template, so each locale orders and
/// spells them its own way.
enum LegacySunsetDates {
    enum Style: String {
        /// "Nov 24"
        case shortMonthDay = "MMMd"
        /// "November 24"
        case monthDay = "MMMMd"
        /// "Tuesday, November 24"
        case weekdayMonthDay = "EEEEMMMMd"
        /// "Tuesday"
        case weekday = "EEEE"
    }

    static func string(_ date: Date, _ style: Style, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(style.rawValue)
        return formatter.string(from: date)
    }
}
