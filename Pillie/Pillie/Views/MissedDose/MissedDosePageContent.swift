import Foundation

/// Everything the missed dose page says, worked out from what was missed and where she is.
/// A value, so every country, method and language can be checked without drawing the page.
struct MissedDosePageContent: Equatable {
    let label: String
    let hero: MissedDosePageLabel.Hero
    let headline: String
    let intro: String
    /// One row per source page. Empty on the page with no link.
    let links: [MissedDoseLink]
    /// Shown on the page with no link only.
    let leaflet: Row?
    let pharmacist: Row
    let helpline: MissedDoseHelpline?
    let callTitle: String?
    let finePrint: String

    struct Row: Equatable {
        let title: String
        let detail: String
    }

    var isNoLink: Bool { links.isEmpty }

    init(label: MissedDosePageLabel, sources: MissedDoseSources, now: Date, calendar: Calendar, locale: Locale) {
        func text(_ key: String) -> String { PillieLocalization.string(key, locale: locale) }
        let task = label.task
        let pillPage = task == .pill || task == .newPack || task == .miniPill

        self.label = label.text(now: now, calendar: calendar, locale: locale)
        hero = label.hero
        headline = text("missed_dose.page.headline")
        links = sources.links
        helpline = sources.helpline
        callTitle = sources.helpline.map {
            String(format: text("missed_dose.row.call"), locale: locale, arguments: [$0.number])
        }

        switch sources.publisher {
        case nil:
            intro = text(sources.helpline == nil ? "missed_dose.page.intro.no_link" : "missed_dose.page.intro.no_link_helpline")
            finePrint = text("missed_dose.page.fine_print.no_link")
        case .sogc?:
            intro = text("missed_dose.page.intro.sogc")
            finePrint = text("missed_dose.page.fine_print.sogc")
        case .cdc?:
            intro = text("missed_dose.page.intro.cdc")
            finePrint = text("missed_dose.page.fine_print.cdc")
        case .nhs?:
            intro = text(pillPage ? "missed_dose.page.intro.nhs_pill" : "missed_dose.page.intro.nhs_method")
            finePrint = text("missed_dose.page.fine_print.nhs")
        case .healthdirect?:
            intro = text(task == .ring ? "missed_dose.page.intro.healthdirect_ring" : "missed_dose.page.intro.healthdirect_pill")
            finePrint = text("missed_dose.page.fine_print.healthdirect")
        case .healthify?:
            intro = text("missed_dose.page.intro.healthify")
            finePrint = text("missed_dose.page.fine_print.healthify")
        }

        leaflet = sources.links.isEmpty
            ? Row(title: text("missed_dose.row.leaflet.title"), detail: text("missed_dose.row.leaflet.body"))
            : nil
        pharmacist = Row(
            title: text("missed_dose.row.pharmacist.title"),
            detail: text(sources.links.isEmpty && pillPage ? "missed_dose.row.pharmacist.which_pill" : "missed_dose.row.pharmacist.pack")
        )
    }
}
