import CryptoKit
import Foundation

/// Where the missed dose page sends her, by country and task. The table ships in the app and
/// always works offline. A signed remote file may replace it once a host is chosen; until then
/// the shipped table is the only source.
struct MissedDoseLinkTable: Codable, Equatable, Sendable {
    /// A remote file replaces the shipped table only when its version is newer.
    let version: Int
    let entries: [Entry]
    /// A public helpline shows on every page for its country, with or without a link.
    let helplines: [Helpline]

    struct Entry: Codable, Equatable, Sendable {
        /// ISO 3166-1 alpha-2, as `MissedDoseCountry` resolves it.
        let country: String
        let task: MissedDoseTask
        let publisher: MissedDosePublisher
        /// The page's name as the source publishes it. Shown as is, in every app language.
        let title: String
        let url: URL
        let frenchURL: URL?
        /// Off means the row is missing.
        let on: Bool
    }

    struct Helpline: Codable, Equatable, Sendable {
        let country: String
        let name: String
        /// As the source prints it.
        let number: String
    }

    /// What the page shows for `task` in `country`. Pillie can't tell a combined pill from a
    /// mini pill, so a pill page lists both where the source splits them, and the leaflet in
    /// the pack settles which. French opens the French URL where there is one.
    func sources(country: String?, task: MissedDoseTask, language: String?) -> MissedDoseSources {
        guard let country = country?.uppercased() else { return MissedDoseSources(links: [], helpline: nil) }
        let french = language.map { $0 == "fr" || $0.hasPrefix("fr-") || $0.hasPrefix("fr_") } ?? false
        var links: [MissedDoseLink] = []
        for rowTask in task.rowTasks {
            guard let entry = entries.first(where: { $0.country == country && $0.task == rowTask && $0.on }) else { continue }
            let link = MissedDoseLink(
                publisher: entry.publisher,
                title: entry.title,
                url: french ? entry.frenchURL ?? entry.url : entry.url
            )
            if !links.contains(where: { $0.url == link.url }) { links.append(link) }
        }
        let helpline = helplines.first { $0.country == country }.map { MissedDoseHelpline(name: $0.name, number: $0.number) }
        return MissedDoseSources(links: links, helpline: helpline)
    }
}

/// What the page asks about. A new pill pack started late has its own row; a patch or ring
/// cycle started late uses its method's row.
enum MissedDoseTask: String, Codable, CaseIterable, Sendable {
    /// The combined pill, and any pill when Pillie cannot tell which kind she takes.
    case pill
    /// The progestogen-only pill, where a source splits it from the combined pill.
    case miniPill
    case patch
    case ring
    case newPack

    /// The rows a page for this task lists, in order.
    fileprivate var rowTasks: [MissedDoseTask] {
        switch self {
        case .pill: [.pill, .miniPill]
        case .newPack: [.newPack, .miniPill]
        case .miniPill: [.miniPill, .pill]
        case .patch: [.patch]
        case .ring: [.ring]
        }
    }
}

/// Who publishes a source. The page's copy (who they are, the fine print) is keyed by it, so a
/// remote file can only name publishers the app has words for.
enum MissedDosePublisher: String, Codable, CaseIterable, Sendable {
    case sogc, cdc, nhs, healthdirect, healthify

    /// As the publisher writes its own name, in every language.
    var name: String {
        switch self {
        case .sogc: "SOGC"
        case .cdc: "CDC"
        case .nhs: "NHS"
        case .healthdirect: "healthdirect"
        case .healthify: "Healthify"
        }
    }
}

struct MissedDoseSources: Equatable, Sendable {
    /// Empty means the page with no link: the leaflet and pharmacist rows only.
    let links: [MissedDoseLink]
    let helpline: MissedDoseHelpline?

    var publisher: MissedDosePublisher? { links.first?.publisher }
}

struct MissedDoseLink: Equatable, Sendable {
    let publisher: MissedDosePublisher
    let title: String
    let url: URL

    /// "sexandu.ca", for the small line over the title.
    var domain: String {
        let host = url.host() ?? ""
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

struct MissedDoseHelpline: Equatable, Sendable {
    let name: String
    /// As the source prints it, for the row. Dial `dialable`.
    let number: String

    var dialable: URL? { URL(string: "tel:" + number.filter(\.isNumber)) }
}

// MARK: - Remote replacement

extension MissedDoseLinkTable {
    /// The table a remote file stands for, or nil to keep `base`. A file that fails its
    /// signature or to parse, is not newer, names an unknown field, task, publisher or country,
    /// or holds a URL that is not https on a host `base` already uses, is ignored whole.
    static func replacement(
        data: Data,
        signature: Data,
        publicKey: Curve25519.Signing.PublicKey?,
        over base: MissedDoseLinkTable
    ) -> MissedDoseLinkTable? {
        guard let publicKey, publicKey.isValidSignature(signature, for: data),
              RemoteShape.isExact(data),
              let table = try? JSONDecoder().decode(MissedDoseLinkTable.self, from: data),
              table.version > base.version else { return nil }
        let countries = Set(base.entries.map(\.country))
        let hosts = base.allowedHosts
        let entriesValid = table.entries.allSatisfy { $0.isAllowed(countries: countries, hosts: hosts) }
        let helplinesValid = table.helplines.allSatisfy { $0.isAllowed(countries: countries) }
        return entriesValid && helplinesValid ? table : nil
    }

    var allowedHosts: Set<String> {
        Set(entries.flatMap { [$0.url.host(), $0.frenchURL?.host()].compactMap { $0 } })
    }

    /// The public key a remote file must be signed with. Nil until a host is chosen, so every
    /// remote file is ignored and the shipped table is the only source.
    static let remotePublicKey: Curve25519.Signing.PublicKey? = nil
}

private extension MissedDoseLinkTable.Entry {
    func isAllowed(countries: Set<String>, hosts: Set<String>) -> Bool {
        guard countries.contains(country), RemoteShape.isShortText(title) else { return false }
        let urls = [url] + [frenchURL].compactMap { $0 }
        return urls.allSatisfy { Self.isAllowed($0, hosts: hosts) }
    }

    static func isAllowed(_ url: URL, hosts: Set<String>) -> Bool {
        guard url.scheme == "https", url.user() == nil, url.port == nil, let host = url.host() else { return false }
        return hosts.contains(host)
    }
}

private extension MissedDoseLinkTable.Helpline {
    func isAllowed(countries: Set<String>) -> Bool {
        countries.contains(country) && RemoteShape.isShortText(name)
            && number.contains(where: \.isNumber) && number.allSatisfy { $0.isNumber || $0 == " " }
    }
}

/// The exact field names a table file may hold. `JSONDecoder` ignores extra keys, so they are
/// checked here.
private enum RemoteShape {
    static let tableKeys: Set<String> = ["version", "entries", "helplines"]
    static let entryKeys: Set<String> = ["country", "task", "publisher", "title", "url", "frenchURL", "on"]
    static let helplineKeys: Set<String> = ["country", "name", "number"]

    static func isExact(_ data: Data) -> Bool {
        guard let table = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(table.keys).isSubset(of: tableKeys),
              let entries = table["entries"] as? [[String: Any]],
              let helplines = table["helplines"] as? [[String: Any]] else { return false }
        return entries.allSatisfy { Set($0.keys).isSubset(of: entryKeys) }
            && helplines.allSatisfy { Set($0.keys).isSubset(of: helplineKeys) }
    }

    /// A name shown on the page: present, one line, not a paragraph.
    static func isShortText(_ text: String) -> Bool {
        !text.isEmpty && text.count <= 60 && !text.contains(where: \.isNewline)
    }
}
