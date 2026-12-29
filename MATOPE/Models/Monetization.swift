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

        /// Headline, detail and badge in other app languages:
        /// `"localized": { "es": { "headline": ..., "detail": ..., "badge": ... } }`.
        private struct Texts: Decodable {
            let headline: String?
            let detail: String?
            let badge: String?
        }

        private enum CodingKeys: String, CodingKey {
            case id, packIds, kind, enabled, headline, detail, badge, localized
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(String.self, forKey: .id)
            packIds = try c.decodeIfPresent([String].self, forKey: .packIds) ?? []
            kind = try c.decodeIfPresent(ProductKind.self, forKey: .kind) ?? .oneTime
            enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
            let localized = try c.decodeIfPresent([String: Texts].self, forKey: .localized) ?? [:]
            func text(_ english: String?, _ key: KeyPath<Texts, String?>) -> String? {
                guard let english else { return nil }
                let table = localized.compactMapValues { $0[keyPath: key] }
                return AppLanguage.pick(table, fallback: english)
            }
            let englishHeadline = try c.decodeIfPresent(String.self, forKey: .headline)
            let englishDetail = try c.decodeIfPresent(String.self, forKey: .detail)
            let englishBadge = try c.decodeIfPresent(String.self, forKey: .badge)
            headline = text(englishHeadline, \.headline)
            detail = text(englishDetail, \.detail)
            badge = text(englishBadge, \.badge)
        }

        var unlocksEverything: Bool { packIds.contains("*") }
    }

    struct Pack: Decodable, Hashable, Identifiable {
        let id: String
        let name: String

        /// "Words 101–200" in the app's language.
        var displayName: String {
            switch id {
            case "dialect": return String(localized: "Dialect Pack")
            case "kango": return String(localized: "Kango Pack")
            default: break
            }
            let numbers = name.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
            guard name.hasPrefix("Words"), numbers.count == 2 else { return name }
            let first = numbers[0], last = numbers[1]
            return String(localized: "Words \(first)–\(last)")
        }
    }

    /// Words that open up without paying.
    struct FreeWords: Decodable {
        /// New words that open each calendar day, counted from the first launch.
        /// The app doesn't have to be opened on a day for its words to count.
        let dailyUnlocks: Int

        static let fallback = FreeWords(dailyUnlocks: 0)
    }

    /// The opt-in reward video (Google AdMob). Nothing plays unless the person taps it.
    struct Rewarded: Decodable {
        let enabled: Bool
        /// Words that open for good after one video.
        let wordsPerVideo: Int
        /// Videos that can be watched per calendar day (0 = no limit).
        let maxVideosPerDay: Int
        /// true: always use Google's test ads. Set false once adUnitID is your real ID.
        let useTestAds: Bool
        /// Rewarded ad unit ID from AdMob, "ca-app-pub-…/…".
        let adUnitID: String
        /// Ask App Tracking Transparency before the first ad request.
        let requestTrackingAuthorization: Bool

        private enum CodingKeys: String, CodingKey {
            case enabled, wordsPerVideo, maxVideosPerDay, useTestAds, adUnitID, requestTrackingAuthorization
        }

        init(enabled: Bool, wordsPerVideo: Int, maxVideosPerDay: Int = 5, useTestAds: Bool, adUnitID: String,
             requestTrackingAuthorization: Bool) {
            self.enabled = enabled
            self.wordsPerVideo = wordsPerVideo
            self.maxVideosPerDay = maxVideosPerDay
            self.useTestAds = useTestAds
            self.adUnitID = adUnitID
            self.requestTrackingAuthorization = requestTrackingAuthorization
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
            wordsPerVideo = try c.decodeIfPresent(Int.self, forKey: .wordsPerVideo) ?? 2
            maxVideosPerDay = try c.decodeIfPresent(Int.self, forKey: .maxVideosPerDay) ?? 5
            useTestAds = try c.decodeIfPresent(Bool.self, forKey: .useTestAds) ?? true
            adUnitID = try c.decodeIfPresent(String.self, forKey: .adUnitID) ?? ""
            requestTrackingAuthorization = try c.decodeIfPresent(Bool.self, forKey: .requestTrackingAuthorization) ?? true
        }

        static let fallback = Rewarded(enabled: true, wordsPerVideo: 2, maxVideosPerDay: 5, useTestAds: true, adUnitID: "",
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

    /// The ad bar at the bottom of the viewer (Google AdMob adaptive banner).
    struct Banner: Decodable {
        let enabled: Bool
        /// true: always use Google's test ads. Debug builds use them anyway.
        let useTestAds: Bool
        /// Banner ad unit ID from AdMob, "ca-app-pub-…/…".
        let adUnitID: String
        /// Hide the bar for anyone who has bought anything (packs, lifetime, Plus).
        let hideForPurchasers: Bool

        private enum CodingKeys: String, CodingKey {
            case enabled, useTestAds, adUnitID, hideForPurchasers
        }

        init(enabled: Bool, useTestAds: Bool, adUnitID: String, hideForPurchasers: Bool) {
            self.enabled = enabled
            self.useTestAds = useTestAds
            self.adUnitID = adUnitID
            self.hideForPurchasers = hideForPurchasers
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
            useTestAds = try c.decodeIfPresent(Bool.self, forKey: .useTestAds) ?? true
            adUnitID = try c.decodeIfPresent(String.self, forKey: .adUnitID) ?? ""
            hideForPurchasers = try c.decodeIfPresent(Bool.self, forKey: .hideForPurchasers) ?? true
        }

        static let off = Banner(enabled: false, useTestAds: true, adUnitID: "", hideForPurchasers: true)

        /// Google's public test unit for adaptive banners on iOS.
        static let testAdUnitID = "ca-app-pub-3940256099942544/2435281174"

        var effectiveAdUnitID: String? {
            guard enabled else { return nil }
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
    let banner: Banner
    /// MATOPE Plus (monthly / yearly). Off until there are enough words to make it worth it.
    let subscriptionsEnabled: Bool

    private enum CodingKeys: String, CodingKey {
        case products, packs, freeWords, rewarded, banner, subscriptionsEnabled
    }

    init(products: [ProductEntry], packs: [Pack], freeWords: FreeWords, rewarded: Rewarded,
         banner: Banner, subscriptionsEnabled: Bool) {
        self.products = products
        self.packs = packs
        self.freeWords = freeWords
        self.rewarded = rewarded
        self.banner = banner
        self.subscriptionsEnabled = subscriptionsEnabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        products = try c.decodeIfPresent([ProductEntry].self, forKey: .products) ?? []
        packs = try c.decodeIfPresent([Pack].self, forKey: .packs) ?? []
        freeWords = try c.decodeIfPresent(FreeWords.self, forKey: .freeWords) ?? .fallback
        rewarded = try c.decodeIfPresent(Rewarded.self, forKey: .rewarded) ?? .fallback
        banner = try c.decodeIfPresent(Banner.self, forKey: .banner) ?? .off
        subscriptionsEnabled = try c.decodeIfPresent(Bool.self, forKey: .subscriptionsEnabled) ?? false
    }

    static let fallback = MonetizationConfig(products: [], packs: [], freeWords: .fallback,
                                             rewarded: .fallback, banner: .off, subscriptionsEnabled: false)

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
