import Foundation

/// The catalog keys the garden demo owns, so the copy test can walk every case
/// in every catalog. The trial line lives in Commerce with the other trial copy.
enum GardenDemoCopyKey: String, CaseIterable {
    case eyebrow = "onboarding.garden_demo.eyebrow"
    case seedTitle = "onboarding.garden_demo.seed.title"
    case seedBody = "onboarding.garden_demo.seed.body"
    case showMe = "onboarding.garden_demo.show_me"
    case day = "onboarding.garden_demo.day"
    case playingBody = "onboarding.garden_demo.playing.body"
    case skip = "onboarding.garden_demo.skip"
    case grownTitle = "onboarding.garden_demo.wall.title"
    case grownBody = "onboarding.garden_demo.grown.body"
    case sampleNote = "onboarding.garden_demo.chip.sample"
    case plants = "onboarding.garden_demo.plants"
    case grownCTA = "onboarding.garden_demo.yours.cta"

    func string(locale: Locale) -> String {
        PillieLocalization.string(rawValue, locale: locale)
    }

    func formatted(_ arguments: CVarArg..., locale: Locale) -> String {
        String(format: string(locale: locale), locale: locale, arguments: arguments)
    }
}
