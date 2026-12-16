//
//  MissedDosePageContentTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

/// ENG-315: what the missed dose page says for each country, method, label and language.
@MainActor
struct MissedDosePageContentTests {
    private let english = Locale(identifier: "en_US")
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    /// Wednesday 9 December 2026, noon in Toronto.
    private var now: Date { date(9, hour: 12) }

    private func date(_ day: Int, month: Int = 12, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func page(_ label: MissedDosePageLabel, country: String?, locale: Locale? = nil) -> MissedDosePageContent {
        let locale = locale ?? english
        let sources = MissedDoseLinkTable.shipped.sources(
            country: country,
            task: label.task,
            language: locale.language.languageCode?.identifier
        )
        return MissedDosePageContent(label: label, sources: sources, now: now, calendar: calendar, locale: locale)
    }

    // MARK: - Labels

    @Test func everyLabelReadsAsTheBoardWritesIt() {
        let tuesday = date(8)
        let sunday = date(6)
        let monday = date(7)
        let cases: [(MissedDosePageLabel, String)] = [
            (.pill(number: 17, day: tuesday), "Pill 17 · Tuesday"),
            (.pills(first: 16, last: 17), "Pills 16 and 17"),
            (.pills(first: 14, last: 17), "Pills 14 to 17"),
            (.newPack(due: sunday), "New pack · due Sunday"),
            (.patch(number: 3, due: monday), "Patch 3 · due Monday"),
            (.patchOff(due: monday), "Patch off · due Monday"),
            (.newPatch(due: sunday), "New patch · due Sunday"),
            (.ringOut(due: monday), "Ring out · due Monday"),
            (.newRing(due: sunday), "New ring · due Sunday"),
            (.yourPill, "Your pill"),
            (.yourPatch, "Your patch"),
            (.yourRing, "Your ring"),
        ]
        for (label, expected) in cases {
            #expect(label.text(now: now, calendar: calendar, locale: english) == expected)
        }
    }

    @Test func aDayMoreThanSixDaysBackReadsAsADate() {
        #expect(MissedDosePageLabel.pill(number: 3, day: date(3)).text(now: now, calendar: calendar, locale: english) == "Pill 3 · Thursday")
        #expect(MissedDosePageLabel.pill(number: 2, day: date(2)).text(now: now, calendar: calendar, locale: english) == "Pill 2 · Dec 2")
        #expect(MissedDosePageLabel.newRing(due: date(30, month: 11)).text(now: now, calendar: calendar, locale: english) == "New ring · due Nov 30")
    }

    @Test func theFrenchLabelUsesTheFrenchWeekday() {
        let label = MissedDosePageLabel.pill(number: 17, day: date(8))
        #expect(label.text(now: now, calendar: calendar, locale: Locale(identifier: "fr_CA")) == "Pilule 17 · mardi")
    }

    @Test func eachLabelPicksItsHeroAndMethod() {
        #expect(MissedDosePageLabel.pills(first: 1, last: 2).hero == .pills)
        #expect(MissedDosePageLabel.newPack(due: now).hero == .pack)
        #expect(MissedDosePageLabel.newPack(due: now).task == .newPack)
        #expect(MissedDosePageLabel.patchOff(due: now).hero == .patch)
        #expect(MissedDosePageLabel.ringOut(due: now).hero == .ringOut)
        #expect(MissedDosePageLabel.yourRing.hero == .ring)
        #expect(MissedDosePageLabel.yourRing.task == .ring)
    }

    // MARK: - The page, by country

    @Test func canadaNamesTheToolAndItsSociety() {
        let content = page(.pill(number: 17, day: date(8)), country: "CA")
        #expect(content.headline == "It happens. Here’s where to check.")
        #expect(content.intro.hasPrefix("Stay on Schedule is a free tool from the Society of Obstetricians"))
        #expect(content.links.map(\.title) == ["Stay on Schedule"])
        #expect(content.leaflet == nil)
        #expect(content.pharmacist == .init(title: "Ask a pharmacist", detail: "Bring your pack."))
        #expect(content.helpline == nil)
        #expect(content.finePrint == "Opens in Safari. Pillie isn’t affiliated with the SOGC.")
    }

    @Test func theUnitedStatesListsBothKindsOfPill() {
        let content = page(.pills(first: 16, last: 17), country: "US")
        #expect(content.intro == "The CDC has one chart for each kind of pill. The leaflet in your pack says which kind you take.")
        #expect(content.links.map(\.title) == ["Combined pill", "Mini pill (progestin only)"])
        #expect(content.finePrint == "Opens in Safari. Pillie isn’t affiliated with the CDC.")
    }

    @Test func theUKRingGetsTheHowToUsePage() {
        let content = page(.ringOut(due: date(7)), country: "GB")
        #expect(content.intro == "The NHS has a page on how to use it.")
        #expect(content.links.map(\.title) == ["Vaginal ring"])
        #expect(content.finePrint == "Opens in Safari. Pillie isn’t affiliated with the NHS.")
    }

    @Test func australiaPutsTheHelplineUnderThePharmacist() {
        let content = page(.pill(number: 5, day: date(8)), country: "AU")
        #expect(content.intro == "healthdirect has a page for each kind of pill. Its free helpline has registered nurses, day and night.")
        #expect(content.callTitle == "Call 1800 022 222")
        #expect(content.helpline?.name == "healthdirect helpline")
        #expect(content.finePrint == "Opens in Safari. Pillie isn’t affiliated with healthdirect.")
        let ring = page(.newRing(due: date(6)), country: "AU")
        #expect(ring.intro == "healthdirect has a page on the vaginal ring. Its free helpline has registered nurses, day and night.")
    }

    @Test func anAustralianPatchHasNoLinkButKeepsTheHelpline() {
        let content = page(.patch(number: 2, due: date(7)), country: "AU")
        #expect(content.isNoLink)
        #expect(content.intro == "Pillie doesn’t have a page to point to where you are. These can help.")
        #expect(content.leaflet == .init(title: "The leaflet in your pack", detail: "Most cover a late or missed dose."))
        #expect(content.pharmacist.detail == "Bring your pack.")
        #expect(content.callTitle == "Call 1800 022 222")
        #expect(content.finePrint == "Pillie is a reminder app and can’t advise on missed pills.")
    }

    @Test func newZealandNamesHealthline() {
        let content = page(.yourPill, country: "NZ")
        #expect(content.intro == "Healthify has a page for each kind of pill. Healthline is free to call, day and night.")
        #expect(content.callTitle == "Call 0800 611 116")
        #expect(content.finePrint == "Opens in Safari. Pillie isn’t affiliated with Healthify.")
    }

    @Test func noCountryGetsTheLeafletAndAPharmacist() {
        let content = page(.pill(number: 17, day: date(8)), country: nil)
        #expect(content.isNoLink)
        #expect(content.intro == "Pillie doesn’t have a page to point to where you are. These two can help.")
        #expect(content.pharmacist.detail == "Bring your pack. They can tell you which pill you take.")
        #expect(content.helpline == nil)
        #expect(content.callTitle == nil)
    }

    @Test func frenchCanadaReadsInFrenchAndOpensTheFrenchTool() {
        let content = page(.pill(number: 17, day: date(8)), country: "CA", locale: Locale(identifier: "fr_CA"))
        #expect(content.label == "Pilule 17 · mardi")
        #expect(content.headline == "Ça arrive. Voici où vérifier.")
        #expect(content.links.map(\.url.absoluteString) == ["https://www.sexandu.ca/fr_sos/"])
        #expect(content.finePrint == "S’ouvre dans Safari. Pillie n’est pas affiliée à la SOGC.")
        #expect(content.pharmacist == .init(title: "Demandez à un pharmacien", detail: "Apportez votre plaquette."))
    }

    @Test func theCountryIsReadEachTimeThePageOpens() {
        let first = page(.yourPill, country: "CA")
        let afterMove = page(.yourPill, country: "GB")
        #expect(first.links.map(\.publisher) == [.sogc])
        #expect(afterMove.links.map(\.publisher) == [.nhs, .nhs])
    }
}
