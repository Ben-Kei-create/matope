import Foundation

/// Read from Resources/Data/monetization.json so product IDs and the ad slot
/// can be changed without touching Swift code.
struct MonetizationConfig: Decodable {
    struct ProductEntry: Decodable, Hashable {
        /// App Store Connect product ID (non-consumable).
        let id: String
        /// Packs this product unlocks. "*" unlocks everything.
        let packIds: [String]
        let headline: String?
        let detail: String?
        /// Small label on the store card, e.g. "Best value".
        let badge: String?
    }

    struct Pack: Decodable, Hashable, Identifiable {
        let id: String
        let name: String
    }

    struct Ads: Decodable {
        /// Show the bottom ad bar at all.
        let enabled: Bool
        /// Draw a placeholder bar while no ad SDK is connected.
        let showPlaceholder: Bool
        /// Hide ads for people who bought any product.
        let hideForPurchasers: Bool
        /// Ad unit ID for the banner, set when an ad SDK is added.
        let bannerUnitID: String
        /// Ask App Tracking Transparency before ads load (only once an ad SDK is connected).
        let requestTrackingAuthorization: Bool?
    }

    let products: [ProductEntry]
    let packs: [Pack]
    let ads: Ads

    static let fallback = MonetizationConfig(
        products: [],
        packs: [],
        ads: Ads(enabled: true, showPlaceholder: true, hideForPurchasers: false, bannerUnitID: "",
                 requestTrackingAuthorization: true)
    )

    var productIDs: [String] { products.map(\.id) }

    func packIDs(forProduct productID: String) -> [String] {
        products.first { $0.id == productID }?.packIds ?? []
    }

    func entry(forProduct productID: String) -> ProductEntry? {
        products.first { $0.id == productID }
    }

    func pack(id: String) -> Pack? { packs.first { $0.id == id } }
}
