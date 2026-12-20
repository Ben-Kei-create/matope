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
    var shareImage: ShareImage?
    var toast: String?
    /// Changes when it's a good moment to ask for a rating (RootView shows the system prompt).
    private(set) var reviewRequest = 0
    @ObservationIgnored private var viewsThisSession = 0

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

        let last = store.lastViewedID.flatMap { id in orderedItems.contains { $0.id == id } ? id : nil }
        currentID = last ?? orderedItems.first?.id
    }

    func start() async {
        store.recordLaunch()
        await purchases.start()
    }

    /// Called once the start screen has gone.
    func didEnterViewer() {
        Task { await TrackingConsent.requestIfNeeded(config: monetization) }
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
              !isPaywallPresented, !isGalleryPresented, !isCollectionPresented else { return }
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
        if purchases.isUnlocked(item) {
            detailItem = item
        } else {
            isPaywallPresented = true
        }
    }

    func randomItem() -> Onomatopoeia? {
        orderedItems.filter { purchases.isUnlocked($0) }.randomElement()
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

    // MARK: Ads

    var showsAdBar: Bool {
        let ads = monetization.ads
        guard ads.enabled else { return false }
        if ads.hideForPurchasers && purchases.hasPurchasedAnything { return false }
        return AdService.provider != nil || ads.showPlaceholder
    }

    var adBarHeight: CGFloat {
        showsAdBar ? (AdService.provider?.bannerHeight ?? 50) : 0
    }

    var lockedCount: Int {
        library.items.filter { !purchases.isUnlocked($0) }.count
    }
}
