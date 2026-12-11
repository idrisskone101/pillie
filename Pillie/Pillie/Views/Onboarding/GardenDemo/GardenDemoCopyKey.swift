import Foundation

/// The catalog keys the garden demo owns, so the copy test can walk every case
/// in every catalog. The trial line lives in Commerce with the other trial copy.
enum GardenDemoCopyKey: String, CaseIterable {
    case eyebrow = "onboarding.garden_demo.eyebrow"
    case wallTitle = "onboarding.garden_demo.wall.title"
    case wallBody = "onboarding.garden_demo.wall.body"
    case sampleChip = "onboarding.garden_demo.chip.sample"
    case shelfChip = "onboarding.garden_demo.chip.shelf"
    case plants = "onboarding.garden_demo.plants"
    case showMine = "onboarding.garden_demo.show_mine"
    case nearTitle = "onboarding.garden_demo.near.title"
    case nearBody = "onboarding.garden_demo.near.body"
    case plantLabel = "onboarding.garden_demo.plant_label"
    case yoursHeader = "onboarding.garden_demo.yours.header"
    case yoursTitle = "onboarding.garden_demo.yours.title"
    case yoursBody = "onboarding.garden_demo.yours.body"
    case yoursCTA = "onboarding.garden_demo.yours.cta"

    func string(locale: Locale) -> String {
        PillieLocalization.string(rawValue, locale: locale)
    }

    func formatted(_ arguments: CVarArg..., locale: Locale) -> String {
        String(format: string(locale: locale), locale: locale, arguments: arguments)
    }
}
