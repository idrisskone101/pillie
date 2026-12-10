//
//  MissedDoseLinkTableTests.swift
//  PillieTests
//

import CryptoKit
import Foundation
import Testing

@testable import Pillie

/// ENG-314: the country without location, and the link table, called as the page will call them.
@MainActor
struct MissedDoseLinkTableTests {
    private let table = MissedDoseLinkTable.shipped

    private func url(_ country: String?, _ task: MissedDoseTask, language: String? = "en") -> URL? {
        guard case .link(let link) = table.source(country: country, task: task, language: language) else { return nil }
        return link.url
    }

    // MARK: - Country

    @Test func aCanadianStorefrontWinsOverAFrenchRegion() {
        let country = MissedDoseCountry.resolve(storefront: "CAN", region: "FR")
        #expect(country == "CA")
        #expect(url(country, .pill) == URL(string: "https://www.sexandu.ca/sos/"))
    }

    @Test func noStorefrontFallsBackToTheRegion() {
        let country = MissedDoseCountry.resolve(storefront: nil, region: "CA")
        #expect(country == "CA")
        #expect(url(country, .pill) != nil)
        #expect(MissedDoseCountry.resolve(storefront: "", region: "ca") == "CA")
    }

    @Test func aStorefrontOutsideTheTableStillWinsOverTheRegion() {
        let country = MissedDoseCountry.resolve(storefront: "FRA", region: "CA")
        #expect(table.source(country: country, task: .pill, language: "en") == .noLink)
    }

    @Test func neitherStorefrontNorRegionOpensTheNoLinkPage() {
        let country = MissedDoseCountry.resolve(storefront: nil, region: nil)
        #expect(country == nil)
        #expect(table.source(country: country, task: .pill, language: "en") == .noLink)
    }

    @Test(arguments: [("CAN", "CA"), ("USA", "US"), ("GBR", "GB"), ("AUS", "AU"), ("NZL", "NZ")])
    func everyTableStorefrontMapsToItsRow(alpha3: String, alpha2: String) {
        #expect(MissedDoseCountry.resolve(storefront: alpha3, region: "JP") == alpha2)
    }

    // MARK: - Every row

    nonisolated struct Row: Sendable, CustomTestStringConvertible {
        let country: String
        let task: MissedDoseTask
        let url: String?
        var helpline: String? = nil
        var testDescription: String { "\(country) \(task.rawValue)" }
    }

    nonisolated static let rows: [Row] = [
        Row(country: "CA", task: .pill, url: "https://www.sexandu.ca/sos/"),
        Row(country: "CA", task: .miniPill, url: "https://www.sexandu.ca/sos/"),
        Row(country: "CA", task: .patch, url: "https://www.sexandu.ca/sos/"),
        Row(country: "CA", task: .ring, url: "https://www.sexandu.ca/sos/"),
        Row(country: "CA", task: .newPack, url: "https://www.sexandu.ca/sos/"),
        Row(country: "US", task: .pill, url: "https://stacks.cdc.gov/view/cdc/251909"),
        Row(country: "US", task: .miniPill, url: "https://stacks.cdc.gov/view/cdc/251910"),
        Row(country: "US", task: .newPack, url: "https://stacks.cdc.gov/view/cdc/251909"),
        Row(country: "US", task: .patch, url: nil),
        Row(country: "US", task: .ring, url: nil),
        Row(country: "GB", task: .pill, url: "https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/missed-or-extra-pill/"),
        Row(country: "GB", task: .miniPill, url: "https://www.nhs.uk/contraception/methods-of-contraception/progestogen-only-pill/missed-or-extra-pill/"),
        Row(country: "GB", task: .patch, url: "https://www.nhs.uk/contraception/methods-of-contraception/contraceptive-patch/how-to-use-it/"),
        Row(country: "GB", task: .ring, url: "https://www.nhs.uk/contraception/methods-of-contraception/vaginal-ring/how-to-use-it/"),
        Row(country: "GB", task: .newPack, url: "https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/missed-or-extra-pill/"),
        Row(country: "AU", task: .pill, url: "https://www.healthdirect.gov.au/healthy-living/contraception/the-pill-combined-oral-contraceptive-pill", helpline: "1800 022 222"),
        Row(country: "AU", task: .miniPill, url: "https://www.healthdirect.gov.au/healthy-living/contraception/mini-pill-progestogen-only-pill", helpline: "1800 022 222"),
        Row(country: "AU", task: .ring, url: "https://www.healthdirect.gov.au/healthy-living/contraception/contraceptive-vaginal-ring", helpline: "1800 022 222"),
        Row(country: "AU", task: .newPack, url: "https://www.healthdirect.gov.au/healthy-living/contraception/the-pill-combined-oral-contraceptive-pill", helpline: "1800 022 222"),
        Row(country: "AU", task: .patch, url: nil),
        Row(country: "NZ", task: .pill, url: "https://healthify.nz/medicines-a-z/c/combined-oral-contraceptive-pill", helpline: "0800 611 116"),
        Row(country: "NZ", task: .miniPill, url: "https://healthify.nz/medicines-a-z/p/progestogen-only-oral-contraceptive-pill", helpline: "0800 611 116"),
        Row(country: "NZ", task: .newPack, url: "https://healthify.nz/medicines-a-z/c/combined-oral-contraceptive-pill", helpline: "0800 611 116"),
        Row(country: "NZ", task: .patch, url: nil),
        Row(country: "NZ", task: .ring, url: nil),
        Row(country: "FR", task: .pill, url: nil),
        Row(country: "JP", task: .ring, url: nil),
    ]

    @Test(arguments: rows)
    func everyRowOpensItsSource(row: Row) {
        let source = table.source(country: row.country, task: row.task, language: "en")
        guard let expected = row.url else {
            #expect(source == .noLink)
            return
        }
        guard case .link(let link) = source else {
            Issue.record("\(row.testDescription) opened the no-link page")
            return
        }
        #expect(link.url == URL(string: expected))
        #expect(link.helpline?.number == row.helpline)
    }

    @Test func everyShippedURLIsHTTPS() {
        let urls = table.entries.flatMap { [$0.url] + [$0.frenchURL].compactMap { $0 } }
        #expect(urls.allSatisfy { $0.scheme == "https" })
        #expect(table.entries.allSatisfy { $0.on })
    }

    @Test func aHelplineDialsItsDigits() {
        guard case .link(let link) = table.source(country: "AU", task: .pill, language: "en") else {
            Issue.record("AU pill opened the no-link page")
            return
        }
        #expect(link.helpline?.dialable == URL(string: "tel:1800022222"))
    }

    // MARK: - French

    @Test(arguments: ["fr", "fr-CA", "fr_CA"])
    func frenchOnACanadianStorefrontPicksTheFrenchTool(language: String) {
        #expect(url("CA", .ring, language: language) == URL(string: "https://www.sexandu.ca/fr_sos/"))
    }

    @Test func frenchWhereThereIsNoFrenchURLKeepsTheSource() {
        #expect(url("GB", .pill, language: "fr") == URL(string: "https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/missed-or-extra-pill/"))
        #expect(url("CA", .pill, language: "en") == URL(string: "https://www.sexandu.ca/sos/"))
        #expect(url("CA", .pill, language: nil) == URL(string: "https://www.sexandu.ca/sos/"))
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

    private func json(version: Int = 2026_12_11, country: String = "CA", task: String = "pill", url: String = "https://www.sexandu.ca/sos/", on: Bool = true, extra: String = "") -> String {
        """
        {"version":\(version),"entries":[{"country":"\(country)","task":"\(task)","source":"SOGC Stay on Schedule","url":"\(url)","on":\(on)\(extra)}]}
        """
    }

    @Test func aRemoteTableThatSwitchesALinkOffOpensTheNoLinkPage() throws {
        let replaced = try #require(remote(json(on: false)))
        #expect(replaced.source(country: "CA", task: .pill, language: "en") == .noLink)
    }

    @Test func aRemoteTableCanMoveALinkOnAKnownHost() throws {
        let replaced = try #require(remote(json(url: "https://www.sexandu.ca/sos/pill/")))
        let moved = try #require(URL(string: "https://www.sexandu.ca/sos/pill/"))
        let expected = MissedDoseSource.link(MissedDoseLink(source: "SOGC Stay on Schedule", url: moved, helpline: nil))
        let source = replaced.source(country: "CA", task: .pill, language: "en")
        #expect(source == expected)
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
        #expect(remote(json(extra: ",\"helpline\":{\"name\":\"x\",\"number\":\"javascript:1\"}")) == nil)
    }

    @Test func aRemoteFileNamingAnUnknownKeyIsIgnored() {
        #expect(remote(json(task: "implant")) == nil)
        #expect(remote(json(country: "FR")) == nil)
        #expect(remote(json(extra: ",\"script\":\"x\"")) == nil)
        #expect(remote(json(extra: ",\"helpline\":{\"name\":\"x\",\"number\":\"1\",\"sms\":\"1\"}")) == nil)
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
