import Foundation

extension MissedDoseLinkTable {
    /// Every URL was opened and checked on 10 Dec 2026. The two CDC charts refuse automated
    /// fetches, so Idriss opened them by hand that day (see the ENG-314 PR).
    static let shipped = MissedDoseLinkTable(
        version: 2026_12_10,
        entries: canada + unitedStates + unitedKingdom + australia + newZealand,
        helplines: [
            Helpline(country: "AU", name: "healthdirect helpline", number: "1800 022 222"),
            Helpline(country: "NZ", name: "Healthline", number: "0800 611 116"),
        ]
    )

    private static func entry(
        _ country: String,
        _ task: MissedDoseTask,
        _ publisher: MissedDosePublisher,
        _ title: String,
        _ url: String,
        french: String? = nil
    ) -> Entry {
        Entry(
            country: country,
            task: task,
            publisher: publisher,
            title: title,
            url: URL(string: url)!,
            frenchURL: french.map { URL(string: $0)! },
            on: true
        )
    }

    /// SOGC's Stay on Schedule tool covers the pill, patch and ring, and a late start, in one place.
    private static let canada: [Entry] = [MissedDoseTask.pill, .patch, .ring, .newPack].map {
        entry("CA", $0, .sogc, "Stay on Schedule", "https://www.sexandu.ca/sos/", french: "https://www.sexandu.ca/fr_sos/")
    }

    /// CDC charts for pills only. The patch and ring open the no-link page.
    private static let unitedStates: [Entry] = {
        let combined = "https://stacks.cdc.gov/view/cdc/251909"
        return [
            entry("US", .pill, .cdc, "Combined pill", combined),
            entry("US", .miniPill, .cdc, "Mini pill (progestin only)", "https://stacks.cdc.gov/view/cdc/251910"),
            entry("US", .newPack, .cdc, "Combined pill", combined),
        ]
    }()

    /// The NHS's own names for each page.
    private static let unitedKingdom: [Entry] = {
        let methods = "https://www.nhs.uk/contraception/methods-of-contraception/"
        let combined = methods + "combined-pill/missed-or-extra-pill/"
        return [
            entry("GB", .pill, .nhs, "Combined pill", combined),
            entry("GB", .miniPill, .nhs, "Progestogen-only pill", methods + "progestogen-only-pill/missed-or-extra-pill/"),
            entry("GB", .patch, .nhs, "Contraceptive patch", methods + "contraceptive-patch/how-to-use-it/"),
            entry("GB", .ring, .nhs, "Vaginal ring", methods + "vaginal-ring/how-to-use-it/"),
            entry("GB", .newPack, .nhs, "Combined pill", combined),
        ]
    }()

    /// healthdirect for the pill and ring. The patch opens the no-link page, with the helpline.
    private static let australia: [Entry] = {
        let contraception = "https://www.healthdirect.gov.au/healthy-living/contraception/"
        let combined = contraception + "the-pill-combined-oral-contraceptive-pill"
        return [
            entry("AU", .pill, .healthdirect, "Combined pill", combined),
            entry("AU", .miniPill, .healthdirect, "Mini pill", contraception + "mini-pill-progestogen-only-pill"),
            entry("AU", .ring, .healthdirect, "Contraceptive vaginal ring", contraception + "contraceptive-vaginal-ring"),
            entry("AU", .newPack, .healthdirect, "Combined pill", combined),
        ]
    }()

    /// Healthify for pills. The patch and ring open the no-link page, with Healthline.
    private static let newZealand: [Entry] = {
        let combined = "https://healthify.nz/medicines-a-z/c/combined-oral-contraceptive-pill"
        return [
            entry("NZ", .pill, .healthify, "Combined pill", combined),
            entry("NZ", .miniPill, .healthify, "Mini pill", "https://healthify.nz/medicines-a-z/p/progestogen-only-oral-contraceptive-pill"),
            entry("NZ", .newPack, .healthify, "Combined pill", combined),
        ]
    }()
}
