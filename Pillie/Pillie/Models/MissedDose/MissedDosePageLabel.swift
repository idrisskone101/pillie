import Foundation

/// The small label at the top of the missed dose page: what was missed and when. The rules
/// tickets build it; the page shows it and picks its hero and its sources by it.
enum MissedDosePageLabel: Hashable, Sendable {
    /// "Pill 17 · Tuesday"
    case pill(number: Int, day: Date)
    /// "Pills 16 and 17", or "Pills 14 to 17" for three or more.
    case pills(first: Int, last: Int)
    /// "New pack · due Sunday"
    case newPack(due: Date)
    /// "Patch 3 · due Monday"
    case patch(number: Int, due: Date)
    /// "Patch off · due Monday"
    case patchOff(due: Date)
    /// "New patch · due Sunday"
    case newPatch(due: Date)
    /// "Ring out · due Monday"
    case ringOut(due: Date)
    /// "New ring · due Sunday"
    case newRing(due: Date)
    /// "Your pill", "Your patch", "Your ring": opened from a menu, not from a dose.
    case yourPill, yourPatch, yourRing

    var task: MissedDoseTask {
        switch self {
        case .pill, .pills, .yourPill: .pill
        case .newPack: .newPack
        case .patch, .patchOff, .newPatch, .yourPatch: .patch
        case .ringOut, .newRing, .yourRing: .ring
        }
    }

    var hero: Hero {
        switch self {
        case .pill, .yourPill: .pill
        case .pills: .pills
        case .newPack: .pack
        case .patch, .patchOff, .newPatch, .yourPatch: .patch
        case .ringOut: .ringOut
        case .newRing, .yourRing: .ring
        }
    }

    /// The drawing at the top of the page, carried up from the card that opened it.
    enum Hero: Hashable, Sendable {
        case pill, pills, pack, patch, ringOut, ring
    }

    func text(now: Date, calendar: Calendar, locale: Locale) -> String {
        func day(_ date: Date) -> String { Self.dayText(date, now: now, calendar: calendar, locale: locale) }
        func format(_ key: String, _ arguments: CVarArg...) -> String {
            String(format: PillieLocalization.string(key, locale: locale), locale: locale, arguments: arguments)
        }
        switch self {
        case .pill(let number, let date): return format("missed_dose.label.pill", number, day(date))
        case .pills(let first, let last) where last == first + 1: return format("missed_dose.label.pills_two", first, last)
        case .pills(let first, let last): return format("missed_dose.label.pills_range", first, last)
        case .newPack(let due): return format("missed_dose.label.new_pack", day(due))
        case .patch(let number, let due): return format("missed_dose.label.patch", number, day(due))
        case .patchOff(let due): return format("missed_dose.label.patch_off", day(due))
        case .newPatch(let due): return format("missed_dose.label.new_patch", day(due))
        case .ringOut(let due): return format("missed_dose.label.ring_out", day(due))
        case .newRing(let due): return format("missed_dose.label.new_ring", day(due))
        case .yourPill: return PillieLocalization.string("missed_dose.label.your_pill", locale: locale)
        case .yourPatch: return PillieLocalization.string("missed_dose.label.your_patch", locale: locale)
        case .yourRing: return PillieLocalization.string("missed_dose.label.your_ring", locale: locale)
        }
    }

    /// The weekday within the last six days ("Tuesday"), then the date ("Dec 2").
    static func dayText(_ date: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        if (0...6).contains(days) {
            formatter.dateFormat = "EEEE"
        } else {
            formatter.setLocalizedDateFormatFromTemplate("MMMd")
        }
        return formatter.string(from: date)
    }
}
