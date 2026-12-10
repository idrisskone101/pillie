import Foundation

/// The rows that reach the missed dose page with no dose named: the pack menu (board 3E) and
/// Settings (board 3F). A value, so every method and every country is tested without a view,
/// and offline, because the shipped link table is what it reads.
struct MissedDoseEntryPoint: Equatable {
    /// "Your pill", "Your patch", "Your ring": the page makes no claim about which dose.
    let pageLabel: MissedDosePageLabel
    /// "Where to check, for Canada" where a source has a page, plain "Where to check" where
    /// none does. A country Pillie cannot resolve names nothing either.
    let subtitle: String

    init(method: ContraceptiveMethod, sources: MissedDoseSources, country: String?, locale: Locale) {
        pageLabel = Self.pageLabel(for: method)
        let countryName = country.flatMap { locale.localizedString(forRegionCode: $0) }
        subtitle = if let countryName, !sources.links.isEmpty {
            PillieLocalization.formatted("missed_dose.settings.where_to_check_in", locale: locale, arguments: countryName)
        } else {
            PillieLocalization.string("missed_dose.line.where_to_check", locale: locale)
        }
    }

    /// The caller resolves `sources` for this label's task, so it needs the label first.
    static func pageLabel(for method: ContraceptiveMethod) -> MissedDosePageLabel {
        switch method {
        case .pill: .yourPill
        case .patch: .yourPatch
        case .ring: .yourRing
        }
    }
}
