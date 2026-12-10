import CryptoKit
import Foundation

/// Where the missed dose page sends her, by country and task. The table ships in the app and
/// always works offline. A signed remote file may replace it once a host is chosen; until then
/// the shipped table is the only source.
struct MissedDoseLinkTable: Codable, Equatable, Sendable {
    /// A remote file replaces the shipped table only when its version is newer.
    let version: Int
    let entries: [Entry]

    struct Entry: Codable, Equatable, Sendable {
        /// ISO 3166-1 alpha-2, as `MissedDoseCountry` resolves it.
        let country: String
        let task: MissedDoseTask
        let source: String
        let url: URL
        let frenchURL: URL?
        let helpline: MissedDoseHelpline?
        /// Off means the no-link page, as if the row were missing.
        let on: Bool
    }

    /// The source for `task` in `country`, or the no-link page. A mini pill with no row of its
    /// own shares the pill's. French opens the French URL where there is one.
    func source(country: String?, task: MissedDoseTask, language: String?) -> MissedDoseSource {
        guard let country,
              let entry = entry(country: country, task: task) ?? (task == .miniPill ? entry(country: country, task: .pill) : nil),
              entry.on else { return .noLink }
        let french = language.map { $0 == "fr" || $0.hasPrefix("fr-") || $0.hasPrefix("fr_") } ?? false
        return .link(MissedDoseLink(
            source: entry.source,
            url: french ? entry.frenchURL ?? entry.url : entry.url,
            helpline: entry.helpline
        ))
    }

    private func entry(country: String, task: MissedDoseTask) -> Entry? {
        entries.first { $0.country == country.uppercased() && $0.task == task }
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
}

struct MissedDoseHelpline: Codable, Equatable, Sendable {
    let name: String
    /// As the source prints it, for the row. Dial `dialable`.
    let number: String

    var dialable: URL? { URL(string: "tel:" + number.filter(\.isNumber)) }
}

enum MissedDoseSource: Equatable, Sendable {
    case link(MissedDoseLink)
    /// The leaflet and pharmacist rows only.
    case noLink
}

struct MissedDoseLink: Equatable, Sendable {
    let source: String
    let url: URL
    let helpline: MissedDoseHelpline?
}

// MARK: - Remote replacement

private extension MissedDoseLinkTable.Entry {
    func isAllowed(countries: Set<String>, hosts: Set<String>) -> Bool {
        guard countries.contains(country) else { return false }
        let urls = [url] + [frenchURL].compactMap { $0 }
        guard urls.allSatisfy({ Self.isAllowed($0, hosts: hosts) }) else { return false }
        guard let helpline else { return true }
        return !helpline.number.isEmpty && helpline.number.allSatisfy { $0.isNumber || $0 == " " }
    }

    static func isAllowed(_ url: URL, hosts: Set<String>) -> Bool {
        guard url.scheme == "https", url.user() == nil, url.port == nil, let host = url.host() else { return false }
        return hosts.contains(host)
    }
}

extension MissedDoseLinkTable {
    /// The table a remote file stands for, or nil to keep `base`. A file that fails its
    /// signature or to parse, is not newer, names an unknown field, task or country, or holds
    /// a URL that is not https on a host `base` already uses, is ignored whole.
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
        let valid = table.entries.allSatisfy { $0.isAllowed(countries: countries, hosts: hosts) }
        return valid ? table : nil
    }

    var allowedHosts: Set<String> {
        Set(entries.flatMap { [$0.url.host(), $0.frenchURL?.host()].compactMap { $0 } })
    }

    /// The public key a remote file must be signed with. Nil until a host is chosen, so every
    /// remote file is ignored and the shipped table is the only source.
    static let remotePublicKey: Curve25519.Signing.PublicKey? = nil
}

/// The exact field names a table file may hold. `JSONDecoder` ignores extra keys, so they are
/// checked here.
private enum RemoteShape {
    static let tableKeys: Set<String> = ["version", "entries"]
    static let entryKeys: Set<String> = ["country", "task", "source", "url", "frenchURL", "helpline", "on"]
    static let helplineKeys: Set<String> = ["name", "number"]

    static func isExact(_ data: Data) -> Bool {
        guard let table = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(table.keys).isSubset(of: tableKeys),
              let entries = table["entries"] as? [[String: Any]] else { return false }
        return entries.allSatisfy { entry in
            guard Set(entry.keys).isSubset(of: entryKeys) else { return false }
            guard let helpline = entry["helpline"] else { return true }
            if helpline is NSNull { return true }
            return (helpline as? [String: Any]).map { Set($0.keys).isSubset(of: helplineKeys) } ?? false
        }
    }
}
