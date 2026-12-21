import Observation
import StoreKit
import SwiftUI

/// App-wide state: content, order, current word and what is presented.
@MainActor
@Observable
final class AppModel {
    struct JumpRequest: Equatable {
        let id: String
        let token = UUID()
    }

    let library: ContentLibrary
    let monetization: MonetizationConfig
    let appInfo: AppInfo
    let store: UserLibraryStore
    let purchases: PurchaseManager
    let pronunciation = PronunciationService()
    let rewardedAds = RewardedAdService()
    /// Study mode progress (spaced repetition), on the device only.
    let study = StudyStore()
    let loadError: String?

    /// Words in viewer order.
    private(set) var orderedItems: [Onomatopoeia] = []
    /// Bound to the viewer's scroll position.
    var currentID: String?
    /// Programmatic jump (gallery, collection, related words).
    var jumpRequest: JumpRequest?

    var detailItem: Onomatopoeia?
    var isGalleryPresented = false
    var isCollectionPresented = false
    var isPaywallPresented = false
    var isStudyPresented = false
    var shareImage: ShareImage?
    var toast: String?
    /// Changes when it's a good moment to ask for a rating (RootView shows the system prompt).
    private(set) var reviewRequest = 0
    @ObservationIgnored private var viewsThisSession = 0
    /// Days since the first launch; refreshed when the app comes to the front.
    private(set) var freeDay = 0
    @ObservationIgnored private var earnedCache: (key: EarnedKey, ids: Set<String>)?

    init(source: ContentSource = BundleContentSource()) {
        var error: String?
        let library: ContentLibrary
        do {
            library = try source.loadLibrary()
        } catch let thrown {
            library = .empty
            error = thrown.localizedDescription
        }
        let monetization = source.loadMonetization()
        self.library = library
        self.loadError = error
        self.monetization = monetization
        self.appInfo = AppInfo.load()
        self.store = UserLibraryStore()
        self.purchases = PurchaseManager(config: monetization)

        applyOrder()
        pronunciation.speed = store.speechSpeed
        pronunciation.preferRecordedAudio = store.preferRecordedAudio

        freeDay = store.freeDayIndex()

        let last = store.lastViewedID.flatMap { id in orderedItems.contains { $0.id == id } ? id : nil }
        currentID = last ?? orderedItems.first?.id
    }

    func start() async {
        store.recordLaunch()
        await purchases.start()
    }

    /// Called once the start screen has gone.
    func didEnterViewer() {
        announceFreeWordsIfNew()
        Task {
            await rewardedAds.prepare(config: monetization.rewarded,
                                      bannerWanted: monetization.banner.effectiveAdUnitID != nil)
        }
    }

    /// Called whenever the app comes back to the front (a new day may have started).
    func didBecomeActive() {
        let day = store.freeDayIndex()
        guard day != freeDay else { return }
        freeDay = day
        announceFreeWordsIfNew()
    }

    var currentItem: Onomatopoeia? {
        currentID.flatMap { library.item(id: $0) } ?? orderedItems.first
    }

    // MARK: Order

    func applyOrder() {
        switch store.displayOrder {
        case .curated:
            orderedItems = library.items
        case .byID:
            orderedItems = library.items.sorted { $0.id < $1.id }
        case .shuffled:
            orderedItems = library.items.shuffled(seed: store.shuffleSeed)
        }
    }

    func setDisplayOrder(_ order: DisplayOrder) {
        let keep = currentID
        store.setDisplayOrder(order)
        applyOrder()
        if let keep { jump(to: keep) }
    }

    func reshuffle() {
        let keep = currentID
        store.reshuffle()
        applyOrder()
        if let keep { jump(to: keep) }
    }

    // MARK: Navigation

    func jump(to id: String) {
        currentID = id
        jumpRequest = JumpRequest(id: id)
    }

    func open(_ item: Onomatopoeia) {
        isGalleryPresented = false
        isCollectionPresented = false
        isStudyPresented = false
        jump(to: item.id)
    }

    func didShow(_ id: String?) {
        guard let id else { return }
        store.markViewed(id)
        prefetchNeighbours(of: id)
        viewsThisSession += 1
        considerReviewPrompt()
    }

    // MARK: Rating prompt

    /// Asks for a rating at most once per version, and only for someone who
    /// clearly enjoys the app: a few launches over two days, 20+ words seen,
    /// browsing right now, nothing else on screen. iOS also limits how often
    /// the prompt can appear.
    private func considerReviewPrompt() {
        let version = AppInfo.shortVersion
        guard store.lastReviewPromptVersion != version,
              store.launchCount >= 3,
              Date().timeIntervalSince(store.firstLaunchDate) > 2 * 24 * 60 * 60,
              store.viewedIDs.count >= 20,
              viewsThisSession >= 8,
              detailItem == nil, shareImage == nil,
              !isPaywallPresented, !isGalleryPresented, !isCollectionPresented,
              !isStudyPresented else { return }
        store.markReviewPrompted(version: version)
        reviewRequest += 1
    }

    // MARK: Purchases

    func buy(_ product: Product) async -> Bool {
        let outcome = await purchases.purchase(product)
        if outcome == .purchased {
            showToast("Unlocked. Thank you.")
            return true
        }
        return false
    }

    func restorePurchases() async {
        switch await purchases.restore() {
        case .restored: showToast("Purchases restored")
        case .nothingToRestore: showToast("No purchases to restore")
        case .failed: showToast("Purchases couldn't be restored right now")
        }
    }

    func showDetail() {
        guard let item = currentItem else { return }
        store.markGesturesLearned()
        if isUnlocked(item) {
            detailItem = item
        } else {
            isPaywallPresented = true
        }
    }

    func randomItem() -> Onomatopoeia? {
        orderedItems.filter { isUnlocked($0) }.randomElement()
    }

    private func prefetchNeighbours(of id: String) {
        guard let index = orderedItems.firstIndex(where: { $0.id == id }) else { return }
        let range = max(0, index - 2)...min(orderedItems.count - 1, index + 2)
        let names = orderedItems[range].compactMap(\.primaryArtworkName)
        ArtworkProvider.shared.prefetch(names: names, maxPixel: ArtworkProvider.Size.page)
    }

    // MARK: Actions

    func speak(_ item: Onomatopoeia) {
        pronunciation.speed = store.speechSpeed
        pronunciation.preferRecordedAudio = store.preferRecordedAudio
        pronunciation.playsInSilentMode = store.playsInSilentMode
        pronunciation.play(item)
    }

    func toggleFavorite(_ item: Onomatopoeia) {
        let wasFavorite = store.isFavorite(item.id)
        store.toggleFavorite(item.id)
        showToast(wasFavorite ? "Removed from your collection" : "Added to your collection")
    }

    func share(_ item: Onomatopoeia, format: ShareFormat) {
        guard let image = ShareImageService.render(item, format: format) else {
            showToast("The image couldn't be created")
            return
        }
        shareImage = ShareImage(image: image, title: "\(item.japanese) \(item.romaji)")
    }

    func save(_ item: Onomatopoeia, format: ShareFormat) {
        guard let image = ShareImageService.render(item, format: format) else {
            showToast("The image couldn't be created")
            return
        }
        Task {
            do {
                try await PhotoSaver.save(image)
                showToast("Saved to Photos")
            } catch {
                showToast(error.localizedDescription)
            }
        }
    }

    func showToast(_ message: String) {
        toast = message
        let shown = message
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toast == shown { toast = nil }
        }
    }

    // MARK: Access

    /// Open to read: free, bought, or opened for free (a day's words or a video).
    func isUnlocked(_ item: Onomatopoeia) -> Bool {
        purchases.isUnlocked(item) || earnedIDs.contains(item.id)
    }

    var lockedCount: Int {
        library.items.filter { !isUnlocked($0) }.count
    }

    /// A product is offered when it is switched on and unlocks words that are in this version.
    /// (The 500-word pack, for example, stays hidden until those words ship.)
    func offersSomething(_ entry: MonetizationConfig.ProductEntry) -> Bool {
        guard monetization.activeProducts.contains(entry) else { return false }
        let paidPacks = Set(library.items.compactMap(\.packId).filter { !$0.isEmpty })
        if entry.unlocksEverything { return !paidPacks.isEmpty }
        return !paidPacks.isDisjoint(with: entry.packIds)
    }

    /// Words opened without paying: so many per day since the first launch,
    /// plus so many per reward video. They are the next locked words in
    /// curated order, and stay open for good.
    var freeWordAllowance: Int {
        let daily = max(monetization.freeWords.dailyUnlocks, 0) * (freeDay + 1)
        let videos = max(monetization.rewarded.wordsPerVideo, 0) * store.rewardedVideoCount
        return daily + videos
    }

    private struct EarnedKey: Equatable {
        let packs: Set<String>
        let allowance: Int
    }

    private var earnedIDs: Set<String> {
        let key = EarnedKey(packs: purchases.unlockedPackIDs, allowance: freeWordAllowance)
        if let cache = earnedCache, cache.key == key { return cache.ids }
        var ids = Set<String>()
        if key.allowance > 0 {
            for item in library.items where !purchases.isUnlocked(item) {
                ids.insert(item.id)
                if ids.count >= key.allowance { break }
            }
        }
        earnedCache = (key, ids)
        return ids
    }

    private func announceFreeWordsIfNew() {
        let day = freeDay
        guard day > store.announcedFreeDay else { return }
        store.markFreeDayAnnounced(day)
        let daily = monetization.freeWords.dailyUnlocks
        guard daily > 0, hasLockedContentBeforeToday(daily: daily) else { return }
        showToast(daily == 1 ? "A new word opened today" : "\(daily) new words opened today")
    }

    /// True when today's words opened something that was locked yesterday.
    private func hasLockedContentBeforeToday(daily: Int) -> Bool {
        let lockedByPurchase = library.items.filter { !purchases.isUnlocked($0) }.count
        return lockedByPurchase > freeWordAllowance - daily
    }

    // MARK: Banner

    /// The ad bar shows once Google's SDK has started, unless it is switched off
    /// in monetization.json or the person has bought anything.
    var showsBanner: Bool {
        let banner = monetization.banner
        guard banner.effectiveAdUnitID != nil, rewardedAds.sdkReady else { return false }
        if banner.hideForPurchasers && purchases.hasPurchasedAnything { return false }
        return BannerAdSize.height > 0
    }

    var adBarHeight: CGFloat { showsBanner ? BannerAdSize.height : 0 }

    // MARK: Reward video

    var canWatchRewardedVideo: Bool {
        rewardedAds.isAvailable && lockedCount > 0
    }

    /// Plays a reward video; when watched to the end, the next words open for good.
    func watchRewardedVideo(completion: ((Bool) -> Void)? = nil) {
        let words = monetization.rewarded.wordsPerVideo
        guard rewardedAds.isReady else {
            showToast("No video right now. Please try again in a moment.")
            completion?(false)
            return
        }
        rewardedAds.show(onReward: { [weak self] in
            self?.store.recordRewardedVideo()
        }, onFinish: { [weak self] earned in
            if earned { self?.showToast("\(words) words unlocked") }
            completion?(earned)
        })
    }
}
