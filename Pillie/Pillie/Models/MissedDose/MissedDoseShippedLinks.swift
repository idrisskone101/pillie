import Foundation

extension MissedDoseLinkTable {
    /// Every URL was opened and checked on 10 Dec 2026, except the two CDC charts, whose site
    /// refuses automated fetches (see the ENG-314 PR).
    static let shipped = MissedDoseLinkTable(version: 2026_12_10, entries: canada + unitedStates + unitedKingdom + australia + newZealand)

    private static func entry(
        _ country: String,
        _ task: MissedDoseTask,
        _ source: String,
        _ url: String,
        french: String? = nil,
        helpline: MissedDoseHelpline? = nil
    ) -> Entry {
        Entry(
            country: country,
            task: task,
            source: source,
            url: URL(string: url)!,
            frenchURL: french.map { URL(string: $0)! },
            helpline: helpline,
            on: true
        )
    }

    /// SOGC's Stay on Schedule tool covers the pill, patch and ring, and a late start, in one place.
    private static let canada: [Entry] = [MissedDoseTask.pill, .patch, .ring, .newPack].map {
        entry("CA", $0, "SOGC Stay on Schedule", "https://www.sexandu.ca/sos/", french: "https://www.sexandu.ca/fr_sos/")
    }

    /// CDC charts for pills only. The patch and ring open the no-link page.
    private static let unitedStates: [Entry] = [
        entry("US", .pill, "CDC", "https://stacks.cdc.gov/view/cdc/251909"),
        entry("US", .miniPill, "CDC", "https://stacks.cdc.gov/view/cdc/251910"),
        entry("US", .newPack, "CDC", "https://stacks.cdc.gov/view/cdc/251909"),
    ]

    private static let unitedKingdom: [Entry] = [
        entry("GB", .pill, "NHS", "https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/missed-or-extra-pill/"),
        entry("GB", .miniPill, "NHS", "https://www.nhs.uk/contraception/methods-of-contraception/progestogen-only-pill/missed-or-extra-pill/"),
        entry("GB", .patch, "NHS", "https://www.nhs.uk/contraception/methods-of-contraception/contraceptive-patch/how-to-use-it/"),
        entry("GB", .ring, "NHS", "https://www.nhs.uk/contraception/methods-of-contraception/vaginal-ring/how-to-use-it/"),
        entry("GB", .newPack, "NHS", "https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/missed-or-extra-pill/"),
    ]

    /// healthdirect for the pill and ring. The patch opens the no-link page.
    private static let australia: [Entry] = {
        let helpline = MissedDoseHelpline(name: "healthdirect", number: "1800 022 222")
        let pill = "https://www.healthdirect.gov.au/healthy-living/contraception/the-pill-combined-oral-contraceptive-pill"
        return [
            entry("AU", .pill, "healthdirect", pill, helpline: helpline),
            entry("AU", .miniPill, "healthdirect", "https://www.healthdirect.gov.au/healthy-living/contraception/mini-pill-progestogen-only-pill", helpline: helpline),
            entry("AU", .ring, "healthdirect", "https://www.healthdirect.gov.au/healthy-living/contraception/contraceptive-vaginal-ring", helpline: helpline),
            entry("AU", .newPack, "healthdirect", pill, helpline: helpline),
        ]
    }()

    /// Healthify for pills. The patch and ring open the no-link page.
    private static let newZealand: [Entry] = {
        let helpline = MissedDoseHelpline(name: "Healthline", number: "0800 611 116")
        let pill = "https://healthify.nz/medicines-a-z/c/combined-oral-contraceptive-pill"
        return [
            entry("NZ", .pill, "Healthify", pill, helpline: helpline),
            entry("NZ", .miniPill, "Healthify", "https://healthify.nz/medicines-a-z/p/progestogen-only-oral-contraceptive-pill", helpline: helpline),
            entry("NZ", .newPack, "Healthify", pill, helpline: helpline),
        ]
    }()
}
