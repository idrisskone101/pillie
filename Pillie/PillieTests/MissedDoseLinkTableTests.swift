//
//  MissedDoseLinkTableTests.swift
//  PillieTests
//

import CryptoKit
import Foundation
import Testing

@testable import Pillie

/// ENG-314 and ENG-315: the country without location, and the link table, called as the page calls them.
@MainActor
struct MissedDoseLinkTableTests {
    private let table = MissedDoseLinkTable.shipped

    private func urls(_ country: String?, _ task: MissedDoseTask, language: String? = "en") -> [String] {
        table.sources(country: country, task: task, language: language).links.map(\.url.absoluteString)
    }

    // MARK: - Country

    @Test func aCanadianStorefrontWinsOverAFrenchRegion() {
        let country = MissedDoseCountry.resolve(storefront: "CAN", region: "FR")
        #expect(country == "CA")
        #expect(urls(country, .pill) == ["https://www.sexandu.ca/sos/"])
    }

    @Test func noStorefrontFallsBackToTheRegion() {
        let country = MissedDoseCountry.resolve(storefront: nil, region: "CA")
        #expect(country == "CA")
        #expect(urls(country, .pill).count == 1)
        #expect(MissedDoseCountry.resolve(storefront: "", region: "ca") == "CA")
    }

    @Test func aStorefrontOutsideTheTableStillWinsOverTheRegion() {
        let country = MissedDoseCountry.resolve(storefront: "FRA", region: "CA")
        #expect(table.sources(country: country, task: .pill, language: "en") == MissedDoseSources(links: [], helpline: nil))
    }

    @Test func neitherStorefrontNorRegionOpensTheNoLinkPage() {
        let country = MissedDoseCountry.resolve(storefront: nil, region: nil)
        #expect(country == nil)
        #expect(table.sources(country: country, task: .pill, language: "en") == MissedDoseSources(links: [], helpline: nil))
    }

    @Test(arguments: [("CAN", "CA"), ("USA", "US"), ("GBR", "GB"), ("AUS", "AU"), ("NZL", "NZ")])
    func everyTableStorefrontMapsToItsRow(alpha3: String, alpha2: String) {
        #expect(MissedDoseCountry.resolve(storefront: alpha3, region: "JP") == alpha2)
    }

    // MARK: - Every page

    nonisolated struct Page: Sendable, CustomTestStringConvertible {
        let country: String
        let task: MissedDoseTask
        /// Title and URL of each link, in order. Empty for the page with no link.
        let links: [String]
        var helpline: String? = nil
        var testDescription: String { "\(country) \(task.rawValue)" }
    }

    nonisolated static let pages: [Page] = {
        let sos = "Stay on Schedule https://www.sexandu.ca/sos/"
        let cdcCombined = "Combined pill https://stacks.cdc.gov/view/cdc/251909"
        let cdcMini = "Mini pill (progestin only) https://stacks.cdc.gov/view/cdc/251910"
        let nhs = "https://www.nhs.uk/contraception/methods-of-contraception/"
        let nhsPills = ["Combined pill \(nhs)combined-pill/missed-or-extra-pill/", "Progestogen-only pill \(nhs)progestogen-only-pill/missed-or-extra-pill/"]
        let hd = "https://www.healthdirect.gov.au/healthy-living/contraception/"
        let hdPills = ["Combined pill \(hd)the-pill-combined-oral-contraceptive-pill", "Mini pill \(hd)mini-pill-progestogen-only-pill"]
        let nzPills = ["Combined pill https://healthify.nz/medicines-a-z/c/combined-oral-contraceptive-pill", "Mini pill https://healthify.nz/medicines-a-z/p/progestogen-only-oral-contraceptive-pill"]
        return [
            Page(country: "CA", task: .pill, links: [sos]),
            Page(country: "CA", task: .patch, links: [sos]),
            Page(country: "CA", task: .ring, links: [sos]),
            Page(country: "CA", task: .newPack, links: [sos]),
            Page(country: "US", task: .pill, links: [cdcCombined, cdcMini]),
            Page(country: "US", task: .newPack, links: [cdcCombined, cdcMini]),
            Page(country: "US", task: .patch, links: []),
            Page(country: "US", task: .ring, links: []),
            Page(country: "GB", task: .pill, links: nhsPills),
            Page(country: "GB", task: .newPack, links: nhsPills),
            Page(country: "GB", task: .patch, links: ["Contraceptive patch \(nhs)contraceptive-patch/how-to-use-it/"]),
            Page(country: "GB", task: .ring, links: ["Vaginal ring \(nhs)vaginal-ring/how-to-use-it/"]),
            Page(country: "AU", task: .pill, links: hdPills, helpline: "1800 022 222"),
            Page(country: "AU", task: .newPack, links: hdPills, helpline: "1800 022 222"),
            Page(country: "AU", task: .ring, links: ["Contraceptive vaginal ring \(hd)contraceptive-vaginal-ring"], helpline: "1800 022 222"),
            Page(country: "AU", task: .patch, links: [], helpline: "1800 022 222"),
            Page(country: "NZ", task: .pill, links: nzPills, helpline: "0800 611 116"),
            Page(country: "NZ", task: .newPack, links: nzPills, helpline: "0800 611 116"),
            Page(country: "NZ", task: .patch, links: [], helpline: "0800 611 116"),
            Page(country: "NZ", task: .ring, links: [], helpline: "0800 611 116"),
            Page(country: "FR", task: .pill, links: []),
            Page(country: "JP", task: .ring, links: []),
        ]
    }()

    @Test(arguments: pages)
    func everyPageListsItsSources(page: Page) {
        let sources = table.sources(country: page.country, task: page.task, language: "en")
        #expect(sources.links.map { "\($0.title) \($0.url.absoluteString)" } == page.links)
        #expect(sources.helpline?.number == page.helpline)
    }

    @Test func everyShippedURLIsHTTPS() {
        let urls = table.entries.flatMap { [$0.url] + [$0.frenchURL].compactMap { $0 } }
        #expect(urls.allSatisfy { $0.scheme == "https" })
        #expect(table.entries.allSatisfy { $0.on })
    }

    @Test func aHelplineDialsItsDigits() {
        let helpline = table.sources(country: "AU", task: .patch, language: "en").helpline
        #expect(helpline?.dialable == URL(string: "tel:1800022222"))
        #expect(helpline?.name == "healthdirect helpline")
    }

    @Test func theSourceLineDropsWWW() {
        let links = table.sources(country: "CA", task: .pill, language: "en").links
        #expect(links.map(\.domain) == ["sexandu.ca"])
        #expect(table.sources(country: "US", task: .pill, language: "en").links.map(\.domain) == ["stacks.cdc.gov", "stacks.cdc.gov"])
    }

    // MARK: - French

    @Test(arguments: ["fr", "fr-CA", "fr_CA"])
    func frenchOnACanadianStorefrontPicksTheFrenchTool(language: String) {
        #expect(urls("CA", .ring, language: language) == ["https://www.sexandu.ca/fr_sos/"])
    }

    @Test func frenchWhereThereIsNoFrenchURLKeepsTheSource() {
        #expect(urls("GB", .ring, language: "fr") == ["https://www.nhs.uk/contraception/methods-of-contraception/vaginal-ring/how-to-use-it/"])
        #expect(urls("CA", .pill, language: "en") == ["https://www.sexandu.ca/sos/"])
        #expect(urls("CA", .pill, language: nil) == ["https://www.sexandu.ca/sos/"])
    }

    // MARK: - Remote replacement

    private nonisolated struct Signed {
        let key = Curve25519.Signing.PrivateKey()
        func data(_ json: String) -> (Data, Data) {
            let data = Data(json.utf8)
            return (data, try! key.signature(for: data))
        }
    }

    private func remote(_ json: String, signer: Signed = Signed(), key: Curve25519.Signing.PublicKey? = nil) -> MissedDoseLinkTable? {
        let (data, signature) = signer.data(json)
        return MissedDoseLinkTable.replacement(data: data, signature: signature, publicKey: key ?? signer.key.publicKey, over: table)
    }

    private func json(
        version: Int = 2026_12_11,
        country: String = "CA",
        task: String = "pill",
        publisher: String = "sogc",
        title: String = "Stay on Schedule",
        url: String = "https://www.sexandu.ca/sos/",
        on: Bool = true,
        extra: String = "",
        helplines: String = "[]"
    ) -> String {
        """
        {"version":\(version),"entries":[{"country":"\(country)","task":"\(task)","publisher":"\(publisher)","title":"\(title)","url":"\(url)","on":\(on)\(extra)}],"helplines":\(helplines)}
        """
    }

    @Test func aRemoteTableThatSwitchesALinkOffOpensTheNoLinkPage() throws {
        let replaced = try #require(remote(json(on: false)))
        #expect(replaced.sources(country: "CA", task: .pill, language: "en").links.isEmpty)
    }

    @Test func aRemoteTableCanMoveALinkOnAKnownHost() throws {
        let replaced = try #require(remote(json(url: "https://www.sexandu.ca/sos/pill/")))
        let moved = try #require(URL(string: "https://www.sexandu.ca/sos/pill/"))
        let links = replaced.sources(country: "CA", task: .pill, language: "en").links
        #expect(links == [MissedDoseLink(publisher: .sogc, title: "Stay on Schedule", url: moved)])
    }

    @Test func aRemoteTableCanAddAHelpline() throws {
        let replaced = try #require(remote(json(helplines: #"[{"country":"CA","name":"Line","number":"811"}]"#)))
        let helpline = replaced.sources(country: "CA", task: .patch, language: "en").helpline
        #expect(helpline == MissedDoseHelpline(name: "Line", number: "811"))
    }

    @Test func aBrokenOrHostileRemoteFileIsIgnored() {
        #expect(remote("{\"version\":2026121") == nil)
        #expect(remote("[]") == nil)
        #expect(remote(json(url: "javascript:alert(1)")) == nil)
        #expect(remote(json(url: "http://www.sexandu.ca/sos/")) == nil)
        #expect(remote(json(url: "https://evil.example/sos/")) == nil)
        #expect(remote(json(url: "https://user@www.sexandu.ca/sos/")) == nil)
        #expect(remote(json(url: "https://www.sexandu.ca:8443/sos/")) == nil)
        #expect(remote(json(extra: ",\"frenchURL\":\"https://evil.example/fr/\"")) == nil)
        #expect(remote(json(title: "")) == nil)
        #expect(remote(json(title: String(repeating: "x", count: 61))) == nil)
        #expect(remote(json(helplines: #"[{"country":"CA","name":"x","number":"javascript:1"}]"#)) == nil)
        #expect(remote(json(helplines: #"[{"country":"CA","name":"x","number":" "}]"#)) == nil)
    }

    @Test func aRemoteFileNamingAnUnknownKeyIsIgnored() {
        #expect(remote(json(task: "implant")) == nil)
        #expect(remote(json(country: "FR")) == nil)
        #expect(remote(json(publisher: "who")) == nil)
        #expect(remote(json(extra: ",\"script\":\"x\"")) == nil)
        #expect(remote(json(helplines: #"[{"country":"CA","name":"x","number":"1","sms":"1"}]"#)) == nil)
        #expect(remote(json(helplines: #"[{"country":"FR","name":"x","number":"1"}]"#)) == nil)
    }

    @Test func aRemoteFileNoNewerThanTheShippedOneIsIgnored() {
        #expect(remote(json(version: MissedDoseLinkTable.shipped.version)) == nil)
        #expect(remote(json(version: 2025_01_01)) == nil)
    }

    @Test func aRemoteFileWithoutAValidSignatureIsIgnored() throws {
        let signer = Signed()
        let (data, _) = signer.data(json(on: false))
        let otherSignature = try Curve25519.Signing.PrivateKey().signature(for: data)
        let forged = MissedDoseLinkTable.replacement(data: data, signature: otherSignature, publicKey: signer.key.publicKey, over: table)
        #expect(forged == nil)
        // No host is chosen yet, so the app holds no key and keeps the shipped table.
        let (signed, signature) = signer.data(json(on: false))
        let keyless = MissedDoseLinkTable.replacement(data: signed, signature: signature, publicKey: MissedDoseLinkTable.remotePublicKey, over: table)
        #expect(keyless == nil)
    }
}
