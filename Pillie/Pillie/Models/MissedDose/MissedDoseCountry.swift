import Foundation

/// The country the missed dose page picks a source for: the App Store storefront first, then
/// the phone's region setting, then none. Never location, never IP, never asking her. Read
/// fresh each time the page opens, so a move or a region change is picked up.
enum MissedDoseCountry {
    /// ISO 3166-1 alpha-2, or nil for the no-link page.
    static var current: String? {
        resolve(
            storefront: SubscriptionManager.shared.storefrontCountryCode,
            region: Locale.autoupdatingCurrent.region?.identifier
        )
    }

    /// `storefront` is StoreKit's alpha-3 code ("CAN"); `region` is alpha-2 ("CA"). A storefront
    /// outside the link table resolves to itself, which no row names: it still wins over the region.
    static func resolve(storefront: String?, region: String?) -> String? {
        if let storefront = storefront?.uppercased(), !storefront.isEmpty {
            return alpha2ByAlpha3[storefront] ?? storefront
        }
        guard let region = region?.uppercased(), region.count == 2 else { return nil }
        return region
    }

    /// The storefronts the link table has rows for.
    private static let alpha2ByAlpha3 = ["CAN": "CA", "USA": "US", "GBR": "GB", "AUS": "AU", "NZL": "NZ"]
}
