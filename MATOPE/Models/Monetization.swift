import Foundation

/// Read from Resources/Data/monetization.json so prices, products, free
/// words and the reward video can be changed without touching Swift code.
struct MonetizationConfig: Decodable {
    enum ProductKind: String, Decodable {
        /// Bought once, kept forever (non-consumable).
        case oneTime
        /// MATOPE Plus (auto-renewable subscription).
        case subscription
    }

    struct ProductEntry: Decodable, Hashable {
        /// App Store Connect product ID.
        let id: String
        /// Packs this product unlocks. "*" unlocks everything.
        let packIds: [String]
        let kind: ProductKind
        /// false hides the product without deleting it from the file.
        let enabled: Bool
        let headline: String?
        let detail: String?
        /// Small label on the store card, e.g. "Best value".
        let badge: String?

        private enum CodingKeys: String, CodingKey {
            case id, packIds, kind, enabled, headline, detail, badge
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(String.self, forKey: .id)
            packIds = try c.decodeIfPresent([String].self, forKey: .packIds) ?? []
            kind = try c.decodeIfPresent(ProductKind.self, forKey: .kind) ?? .oneTime
            enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
            headline = try c.decodeIfPresent(String.self, forKey: .headline)
            detail = try c.decodeIfPresent(String.self, forKey: .detail)
            badge = try c.decodeIfPresent(String.self, forKey: .badge)
        }

        var unlocksEverything: Bool { packIds.contains("*") }
    }

    struct Pack: Decodable, Hashable, Identifiable {
        let id: String
        let name: String
    }

    /// Words that open up without paying.
    struct FreeWords: Decodable {
        /// New words that open each calendar day, counted from the first launch.
        /// The app doesn't have to be opened on a day for its words to count.
        let dailyUnlocks: Int

        static let fallback = FreeWords(dailyUnlocks: 3)
    }

    /// The opt-in reward video (Google AdMob). Nothing plays unless the person taps it.
    struct Rewarded: Decodable {
        let enabled: Bool
        /// Words that open for good after one video.
        let wordsPerVideo: Int
        /// true: always use Google's test ads. Set false once adUnitID is your real ID.
        let useTestAds: Bool
        /// Rewarded ad unit ID from AdMob, "ca-app-pub-…/…".
        let adUnitID: String
        /// Ask App Tracking Transparency before the first ad request.
        let requestTrackingAuthorization: Bool

        private enum CodingKeys: String, CodingKey {
            case enabled, wordsPerVideo, useTestAds, adUnitID, requestTrackingAuthorization
        }

        init(enabled: Bool, wordsPerVideo: Int, useTestAds: Bool, adUnitID: String, requestTrackingAuthorization: Bool) {
            self.enabled = enabled
            self.wordsPerVideo = wordsPerVideo
            self.useTestAds = useTestAds
            self.adUnitID = adUnitID
            self.requestTrackingAuthorization = requestTrackingAuthorization
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
            wordsPerVideo = try c.decodeIfPresent(Int.self, forKey: .wordsPerVideo) ?? 10
            useTestAds = try c.decodeIfPresent(Bool.self, forKey: .useTestAds) ?? true
            adUnitID = try c.decodeIfPresent(String.self, forKey: .adUnitID) ?? ""
            requestTrackingAuthorization = try c.decodeIfPresent(Bool.self, forKey: .requestTrackingAuthorization) ?? true
        }

        static let fallback = Rewarded(enabled: true, wordsPerVideo: 10, useTestAds: true, adUnitID: "",
                                       requestTrackingAuthorization: true)

        /// Google's public test unit for rewarded ads on iOS.
        static let testAdUnitID = "ca-app-pub-3940256099942544/1712485313"

        /// The unit to load, or nil when there is no usable one.
        var effectiveAdUnitID: String? {
            #if DEBUG
            return Self.testAdUnitID
            #else
            if useTestAds { return Self.testAdUnitID }
            let id = adUnitID.trimmingCharacters(in: .whitespaces)
            return id.hasPrefix("ca-app-pub-") && id.contains("/") ? id : nil
            #endif
        }
    }

    let products: [ProductEntry]
    let packs: [Pack]
    let freeWords: FreeWords
    let rewarded: Rewarded
    /// MATOPE Plus (monthly / yearly). Off until there are enough words to make it worth it.
    let subscriptionsEnabled: Bool

    private enum CodingKeys: String, CodingKey {
        case products, packs, freeWords, rewarded, subscriptionsEnabled
    }

    init(products: [ProductEntry], packs: [Pack], freeWords: FreeWords, rewarded: Rewarded, subscriptionsEnabled: Bool) {
        self.products = products
        self.packs = packs
        self.freeWords = freeWords
        self.rewarded = rewarded
        self.subscriptionsEnabled = subscriptionsEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        products = try c.decodeIfPresent([ProductEntry].self, forKey: .products) ?? []
        packs = try c.decodeIfPresent([Pack].self, forKey: .packs) ?? []
        freeWords = try c.decodeIfPresent(FreeWords.self, forKey: .freeWords) ?? .fallback
        rewarded = try c.decodeIfPresent(Rewarded.self, forKey: .rewarded) ?? .fallback
        subscriptionsEnabled = try c.decodeIfPresent(Bool.self, forKey: .subscriptionsEnabled) ?? false
    }

    static let fallback = MonetizationConfig(products: [], packs: [], freeWords: .fallback,
                                             rewarded: .fallback, subscriptionsEnabled: false)

    /// Products the store should offer: enabled, and subscriptions only when switched on.
    var activeProducts: [ProductEntry] {
        products.filter { $0.enabled && ($0.kind == .oneTime || subscriptionsEnabled) }
    }

    /// Every configured product, so an old purchase still counts after a product is hidden.
    var productIDs: [String] { products.map(\.id) }

    func packIDs(forProduct productID: String) -> [String] {
        products.first { $0.id == productID }?.packIds ?? []
    }

    func entry(forProduct productID: String) -> ProductEntry? {
        products.first { $0.id == productID }
    }

    func pack(id: String) -> Pack? { packs.first { $0.id == id } }
}
