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

    /// What to open once the meaning sheet has finished closing.
    /// (Two sheets can't be on screen at once, so the next one waits for the dismissal.)
    enum AfterDetail: Equatable {
        case paywall
        case gallery(categoryID: String?)
    }

    /// The words with their meanings in the meaning language.
    private(set) var library: ContentLibrary
    /// The words as stored, with English meanings.
    private let englishLibrary: ContentLibrary
    /// The language meanings and example translations are shown in.
    private(set) var meaningLanguage: MeaningLanguage
    /// Shows the one-time "Meanings in Español · Change" card on the viewer.
    var isMeaningLanguageNoticeVisible = false
    /// Where each word sits on the Sense Map.
    let senseMap: SenseMap
    /// Words that differ only by ゛ or ゜ (キラキラ / ギラギラ), for side-by-side listening.
    private(set) var soundPairs: [SoundPair]
    let monetization: MonetizationConfig
    let appInfo: AppInfo
    let store: UserLibraryStore
    let purchases: PurchaseManager
    let pronunciation = PronunciationService()
    let rewardedAds = RewardedAdService()
    /// Study mode progress (spaced repetition), on the device only.
    let study: StudyStore
    /// Writes today's words for the widget and the sticker images for Messages.
    private let sharedExporter = SharedContentExporter()
    @ObservationIgnored private var sharedRefreshToken = 0
    let loadError: String?

    /// Slow drifting onomatopoeia behind the Home viewer. Reshuffled on each open.
    let ambient = AmbientOnomatopoeiaSession()
    /// True after the app has left the foreground, so the next activation can
    /// pick a fresh ambient flow without reshuffling on the first launch tick.
    @ObservationIgnored private var ambientWasBackgrounded = false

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
    var isSenseMapPresented = false
    var isPackPickerPresented = false
    /// When the store is opened from a specialty pack, that pack's product is shown first.
    var paywallPackID: String?
    /// The word whose related words are showing (pulled down from the top of the viewer).
    var relatedItem: Onomatopoeia?
    /// A faint line at the top of the viewer, e.g. when a word has no related words.
    private(set) var faintNotice: String?
    var shareImage: ShareImage?
    var toast: String?
    /// Changes when it's a good moment to ask for a rating (RootView shows the system prompt).
    private(set) var reviewRequest = 0
    @ObservationIgnored private var viewsThisSession = 0
    @ObservationIgnored private var pagesThisSession = 0
    /// Days since the first launch; refreshed when the app comes to the front.
    private(set) var freeDay = 0
    @ObservationIgnored private var earnedCache: (key: EarnedKey, ids: Set<String>)?

    /// Set by the meaning sheet; run by RootView when the sheet has gone.
    @ObservationIgnored private var pendingAfterDetail: AfterDetail?
    /// Category the gallery should open on (from a tapped category chip).
    var galleryCategoryRequest: String?
    /// The locked word the store was opened for from the gallery; a video opens it first.
    /// (From the viewer, the word on screen is used.)
    var unlockFocusID: String?
    @ObservationIgnored private var adsPrepared = false
    /// Bumped after each watched video so views re-read the daily count.
    private var rewardedVideoTick = 0

    /// `store` defaults to nil and is created inside the initialiser: a default argument
    /// would be evaluated outside the main actor, where UserLibraryStore can't be built.
    init(source: ContentSource = BundleContentSource(), store: UserLibraryStore? = nil, study: StudyStore? = nil) {
        let store = store ?? UserLibraryStore()
        var error: String?
        let library: ContentLibrary
        do {
            library = try source.loadLibrary()
        } catch let thrown {
            library = .empty
            error = thrown.localizedDescription
        }
        let monetization = source.loadMonetization()
        let language = store.meaningLanguage ?? MeaningLanguage.fromDevice()
        let shown = MeaningTranslations.load(language).apply(to: library)
        self.englishLibrary = library
        self.meaningLanguage = language
        self.library = shown
        self.senseMap = SenseMap.load()
        self.soundPairs = SoundPairFinder.pairs(in: shown.items(in: store.selectedCollection))
        self.loadError = error
        self.monetization = monetization
        self.appInfo = AppInfo.load()
        self.store = store
        self.study = study ?? StudyStore()
        self.purchases = PurchaseManager(config: monetization)

        applyOrder()
        pronunciation.speed = store.speechSpeed
        pronunciation.preferRecordedAudio = store.preferRecordedAudio

        freeDay = store.freeDayIndex()

        let lastInRoom = store.lastViewedID(in: store.selectedCollection)
            ?? store.lastViewedID
        let last = lastInRoom.flatMap { id in orderedItems.contains { $0.id == id } ? id : nil }
        currentID = last ?? orderedItems.first?.id
        ambient.reshuffle(words: collectionItems)
    }

    func start() async {
        store.recordLaunch()
        await purchases.start()
        refreshSharedContent(after: 1.5)
    }

    /// Updates the widget's words and the sticker drawer a moment from now
    /// (several changes in a row cause one update).
    func refreshSharedContent(after delay: TimeInterval = 0.8) {
        sharedRefreshToken += 1
        let token = sharedRefreshToken
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard token == sharedRefreshToken else { return }
            await sharedExporter.update(model: self)
        }
    }

    // MARK: Links

    /// matope://word/00001 (from the widget) opens that word; matope://map opens the Sense Map.
    func handle(_ url: URL) {
        guard url.scheme?.lowercased() == "matope" else { return }
        switch url.host?.lowercased() {
        case "word":
            let id = url.pathComponents.first { $0 != "/" } ?? ""
            guard let item = library.item(id: id) else { return }
            detailItem = nil
            isPaywallPresented = false
            isPackPickerPresented = false
            open(item)
        case "map":
            detailItem = nil
            isGalleryPresented = false
            isCollectionPresented = false
            isStudyPresented = false
            isSenseMapPresented = true
        default:
            break
        }
    }

    /// Called once the start screen has gone.
    func didEnterViewer() {
        // Home opens with a fresh flow, even if the start screen already showed one.
        reshuffleAmbientBackground()
        announceFreeWordsIfNew()
        if !store.hasSeenMeaningLanguageNotice {
            store.markMeaningLanguageNoticeSeen()
            isMeaningLanguageNoticeVisible = true
        }
    }

    // MARK: Meaning language

    /// Shows meanings, explanations and example translations in another language.
    func setMeaningLanguage(_ language: MeaningLanguage) {
        store.setMeaningLanguage(language)
        guard language != meaningLanguage else { return }
        meaningLanguage = language
        library = MeaningTranslations.load(language).apply(to: englishLibrary)
        soundPairs = SoundPairFinder.pairs(in: collectionItems)
        applyOrder()
        // Sheets and panels hold copies of words; give them the new text.
        if let id = detailItem?.id { detailItem = library.item(id: id) }
        if let id = relatedItem?.id { relatedItem = library.item(id: id) }
        refreshSharedContent()
    }

    /// Starts Google's consent message, the tracking question and the ad SDK.
    /// Not at launch: only after a few words have been seen, or as soon as the
    /// person reaches for something ads pay for (a locked word, the store, a video).
    func ensureAdsPrepared() {
        guard !adsPrepared else { return }
        adsPrepared = true
        Task {
            await rewardedAds.prepare(config: monetization.rewarded,
                                      bannerWanted: monetization.banner.effectiveAdUnitID != nil)
        }
    }

    /// Words seen in a session before the consent message may appear.
    static let wordsBeforeAdConsent = 4

    /// Called whenever the app comes back to the front (a new day may have started).
    func didBecomeActive() {
        rewardedVideoTick += 1  // a new day may have reset the video limit
        refreshSharedContent()
        if ambientWasBackgrounded {
            ambientWasBackgrounded = false
            reshuffleAmbientBackground()
        }
        let day = store.freeDayIndex()
        guard day != freeDay else { return }
        freeDay = day
        announceFreeWordsIfNew()
    }

    /// Marks that the next activation should pick a new ambient flow.
    func didEnterBackground() {
        ambientWasBackgrounded = true
    }

    /// New mode + resampled words for the Home ambient field.
    func reshuffleAmbientBackground() {
        ambient.reshuffle(words: collectionItems)
    }

    var currentItem: Onomatopoeia? {
        currentID.flatMap { library.item(id: $0) } ?? orderedItems.first
    }

    /// Words in the room currently on screen.
    var collectionItems: [Onomatopoeia] {
        library.items(in: store.selectedCollection)
    }

    var selectedCollection: WordCollection { store.selectedCollection }

    // MARK: Order

    func applyOrder() {
        let items = collectionItems
        switch store.displayOrder {
        case .curated:
            orderedItems = items
        case .byID:
            orderedItems = items.sorted { $0.id < $1.id }
        case .shuffled:
            orderedItems = items.shuffled(seed: store.shuffleSeed)
        }
    }

    /// Switches Main / Dialects / Kango and returns to the last word seen there.
    func setCollection(_ collection: WordCollection) {
        guard collection != store.selectedCollection else { return }
        store.setSelectedCollection(collection)
        applyOrder()
        soundPairs = SoundPairFinder.pairs(in: collectionItems)
        ambient.reshuffle(words: collectionItems)
        let last = store.lastViewedID(in: collection).flatMap { id in
            orderedItems.contains { $0.id == id } ? id : nil
        }
        currentID = last ?? orderedItems.first?.id
        if let currentID { jump(to: currentID) }
        relatedItem = nil
        detailItem = nil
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
        isSenseMapPresented = false
        isPackPickerPresented = false
        relatedItem = nil
        if item.collection != store.selectedCollection {
            store.setSelectedCollection(item.collection)
            applyOrder()
            soundPairs = SoundPairFinder.pairs(in: collectionItems)
            ambient.reshuffle(words: collectionItems)
        }
        jump(to: item.id)
    }

    func didShow(_ id: String?) {
        guard let id else { return }
        store.markViewed(id)
        prefetchNeighbours(of: id)
        pagesThisSession += 1
        if pagesThisSession >= Self.wordsBeforeAdConsent { ensureAdsPrepared() }
        // Only words the person can actually read count towards the rating prompt.
        guard let item = library.item(id: id), isUnlocked(item) else { return }
        viewsThisSession += 1
        considerReviewPrompt()
    }

    // MARK: Meaning sheet

    /// Closes the meaning sheet, then opens `next` once it has gone.
    func dismissDetail(then next: AfterDetail) {
        pendingAfterDetail = next
        detailItem = nil
    }

    /// RootView calls this from the sheet's onDismiss.
    func detailDidDismiss() {
        guard let next = pendingAfterDetail else { return }
        pendingAfterDetail = nil
        switch next {
        case .paywall:
            isPaywallPresented = true
        case .gallery(let categoryID):
            galleryCategoryRequest = categoryID
            isGalleryPresented = true
        }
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
              !isStudyPresented, !isSenseMapPresented, !isPackPickerPresented, relatedItem == nil else { return }
        store.markReviewPrompted(version: version)
        reviewRequest += 1
    }

    // MARK: Purchases

    func buy(_ product: Product) async -> Bool {
        let outcome = await purchases.purchase(product)
        if outcome == .purchased {
            showToast(String(localized: "Unlocked. Thank you."))
            refreshSharedContent()
            return true
        }
        return false
    }

    func restorePurchases() async {
        switch await purchases.restore() {
        case .restored: showToast(String(localized: "Purchases restored"))
        case .nothingToRestore: showToast(String(localized: "No purchases to restore"))
        case .failed: showToast(String(localized: "Purchases couldn't be restored right now"))
        }
    }

    func showDetail() {
        guard let item = currentItem else { return }
        store.markGesturesLearned()
        if isUnlocked(item) {
            detailItem = item
        } else {
            presentPaywall(for: item)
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
        pronunciation.voice = activeVoice
        pronunciation.play(item)
    }

    /// The word's own vibration (Core Haptics). `force` plays it even when
    /// "Feel each word" is off, for the moment the setting is switched on.
    func feel(_ item: Onomatopoeia, force: Bool = false) {
        guard store.hapticsEnabled, force || store.wordHapticsEnabled else { return }
        WordHaptics.shared.play(item)
    }

    /// True when a tap should play the word's own vibration rather than the plain tap.
    var playsWordHaptics: Bool {
        WordHaptics.isSupported && store.hapticsEnabled && store.wordHapticsEnabled
    }

    // MARK: Related words

    /// Words linked to this one: its sound pairs first (キラキラ → ギラギラ), then
    /// the related words from the data. Each word once, never the word itself.
    func relatedWords(for item: Onomatopoeia) -> [Onomatopoeia] {
        var seen: Set<String> = [item.id]
        var words: [Onomatopoeia] = []
        for pair in pairs(for: item) {
            let other = pair.other(than: item)
            if seen.insert(other.id).inserted { words.append(other) }
        }
        for id in item.relatedIds {
            if let other = library.item(id: id), seen.insert(other.id).inserted { words.append(other) }
        }
        return words
    }

    /// Pull down on the viewer: shows the word's related words, or says faintly that it has none.
    func showRelated() {
        guard let item = currentItem else { return }
        store.markGesturesLearned()
        if relatedWords(for: item).isEmpty {
            showFaintNotice(String(localized: "No related words for \(item.japanese) yet"))
        } else {
            relatedItem = item
        }
    }

    /// Opens a word from the related panel: the word itself, or the store if it is locked.
    func openRelated(_ other: Onomatopoeia) {
        relatedItem = nil
        if isUnlocked(other) {
            open(other)
        } else {
            unlockFocusID = other.id
            presentPaywall(for: other)
        }
    }

    /// Opens the store, focused on a specialty pack when the locked word belongs to one.
    func presentPaywall(for item: Onomatopoeia? = nil) {
        if let item, item.collection.isSpecialty {
            paywallPackID = item.packId ?? item.collection.specialtyPackID
        } else if let item {
            paywallPackID = nil
            unlockFocusID = item.id
        }
        ensureAdsPrepared()
        isPaywallPresented = true
    }

    func showFaintNotice(_ message: String) {
        faintNotice = message
        let shown = message
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if faintNotice == shown { faintNotice = nil }
        }
    }

    /// The pairs this word belongs to.
    func pairs(for item: Onomatopoeia) -> [SoundPair] {
        soundPairs.filter { $0.light.id == item.id || $0.marked.id == item.id }
    }

    @ObservationIgnored private var compareToken = 0

    /// Plays one word of a pair: its sound and its vibration.
    func hearAndFeel(_ item: Onomatopoeia) {
        compareToken += 1
        speak(item)
        feel(item)
    }

    /// Plays the lighter word, then the marked one, so the difference is easy to hear.
    func playBoth(_ pair: SoundPair) {
        compareToken += 1
        let token = compareToken
        speak(pair.light)
        feel(pair.light)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard token == compareToken else { return }
            speak(pair.marked)
            feel(pair.marked)
        }
    }

    // MARK: Voice

    /// Barney and Carla come with any purchase; Trencherd is free for everyone.
    var canChoosePaidVoices: Bool { purchases.hasPurchasedAnything }

    /// The voice that actually plays: the chosen one, or the free voice when
    /// a paid voice was chosen but no purchase is active (e.g. after a refund).
    var activeVoice: PronunciationVoice {
        store.voice.isFree || canChoosePaidVoices ? store.voice : .free
    }

    /// Switches voice and plays the current word so the person hears it.
    func chooseVoice(_ voice: PronunciationVoice) {
        guard voice.isFree || canChoosePaidVoices else { return }
        store.setVoice(voice)
        if let item = currentItem { speak(item) }
    }

    /// Plays a meaning's example sentence: the recording when there is one,
    /// otherwise the system voice reads the text.
    func speakExample(of item: Onomatopoeia, meaningIndex: Int) {
        guard item.meanings.indices.contains(meaningIndex) else { return }
        pronunciation.speed = store.speechSpeed
        pronunciation.preferRecordedAudio = store.preferRecordedAudio
        pronunciation.playsInSilentMode = store.playsInSilentMode
        pronunciation.voice = activeVoice
        pronunciation.playExample(of: item, meaningIndex: meaningIndex)
    }

    func toggleFavorite(_ item: Onomatopoeia) {
        let wasFavorite = store.isFavorite(item.id)
        store.toggleFavorite(item.id)
        showToast(wasFavorite ? String(localized: "Removed from your collection") : String(localized: "Added to your collection"))
        refreshSharedContent(after: 2)
    }

    /// Double-tap on an artwork: keeps it (never removes, so a stray double-tap is harmless).
    func favoriteByDoubleTap(_ item: Onomatopoeia) {
        store.markGesturesLearned()
        guard !store.isFavorite(item.id) else { return }
        store.toggleFavorite(item.id)
        showToast(String(localized: "Added to your collection"))
        refreshSharedContent(after: 2)
    }

    /// The image plus a caption and link, ready for the share sheet.
    func makeShareImage(_ item: Onomatopoeia, format: ShareFormat) -> ShareImage? {
        guard let image = ShareImageService.render(item, format: format) else {
            showToast(String(localized: "The image couldn't be created"))
            return nil
        }
        return ShareImage(image: image,
                          title: shareCaption(for: item),
                          link: appInfo.appStorePage ?? appInfo.website)
    }

    /// "ゴロゴロ (goro goro): Thunder rumbling. Found in MATOPE"
    func shareCaption(for item: Onomatopoeia) -> String {
        var caption = "\(item.japanese) (\(item.romaji.lowercased()))"
        if !item.primaryTranslation.isEmpty { caption += ": \(item.primaryTranslation)" }
        return caption + String(localized: ". Found in MATOPE")
    }

    func share(_ item: Onomatopoeia, format: ShareFormat) {
        if let share = makeShareImage(item, format: format) { shareImage = share }
    }

    func save(_ item: Onomatopoeia, format: ShareFormat) {
        guard let image = ShareImageService.render(item, format: format) else {
            showToast(String(localized: "The image couldn't be created"))
            return
        }
        Task {
            do {
                try await PhotoSaver.save(image)
                showToast(String(localized: "Saved to Photos"))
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

    /// Open to read: free, bought, a specialty-pack sample, or opened for free
    /// (a day's words or a video).
    func isUnlocked(_ item: Onomatopoeia) -> Bool {
        isPreviewSample(item) || purchases.isUnlocked(item) || earnedIDs.contains(item.id)
    }

    /// First few words of a locked specialty pack, open so the room can be tasted.
    func isPreviewSample(_ item: Onomatopoeia) -> Bool {
        guard item.collection.isSpecialty, !purchases.isUnlocked(item) else { return false }
        let samples = library.items(in: item.collection).prefix(WordCollection.previewCount)
        return samples.contains { $0.id == item.id }
    }

    var lockedCount: Int {
        library.items.filter { !isUnlocked($0) }.count
    }

    /// Locked words in the main collection: the ones a video or the lifetime purchase can open.
    var lockedMainCount: Int {
        library.items(in: .main).filter { !isUnlocked($0) }.count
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
        let priority: [String]
    }

    /// The free allowance goes first to words the person chose with a video
    /// (the locked word they were looking at), then to the next locked words
    /// in curated order.
    private var earnedIDs: Set<String> {
        let key = EarnedKey(packs: purchases.unlockedPackIDs, allowance: freeWordAllowance,
                            priority: store.priorityUnlockIDs)
        if let cache = earnedCache, cache.key == key { return cache.ids }
        let ids = Self.earnedIDs(items: library.items(in: .main), allowance: key.allowance, priority: key.priority,
                                 isPurchased: { [purchases] in purchases.isUnlocked($0) })
        earnedCache = (key, ids)
        return ids
    }

    /// Pure version of the rule above, so it can be tested.
    static func earnedIDs(items: [Onomatopoeia], allowance: Int, priority: [String],
                          isPurchased: (Onomatopoeia) -> Bool) -> Set<String> {
        guard allowance > 0 else { return [] }
        var ids = Set<String>()
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for id in priority where ids.count < allowance {
            if let item = byID[id], !isPurchased(item) { ids.insert(id) }
        }
        for item in items where ids.count < allowance && !isPurchased(item) {
            ids.insert(item.id)
        }
        return ids
    }

    private func announceFreeWordsIfNew() {
        let day = freeDay
        guard day > store.announcedFreeDay else { return }
        store.markFreeDayAnnounced(day)
        let daily = monetization.freeWords.dailyUnlocks
        guard daily > 0, hasLockedContentBeforeToday(daily: daily) else { return }
        showToast(daily == 1 ? String(localized: "A new word opened today") : String(localized: "\(daily) new words opened today"))
    }

    /// True when today's words opened something that was locked yesterday.
    private func hasLockedContentBeforeToday(daily: Int) -> Bool {
        let lockedByPurchase = library.items(in: .main).filter { !purchases.isUnlocked($0) }.count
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

    /// A purchase also takes the ad bar away (when the bar is in use).
    var purchaseRemovesAds: Bool {
        let banner = monetization.banner
        return banner.effectiveAdUnitID != nil && banner.hideForPurchasers
    }

    /// Label for the way into the store, kept visible for anyone who hasn't bought anything.
    var paywallEntryTitle: String {
        purchaseRemovesAds && !purchases.hasPurchasedAnything ? String(localized: "All Words & No Ads") : String(localized: "All Words")
    }

    /// True when this locked word belongs to a specialty pack (videos do not open those).
    func isSpecialtyLocked(_ item: Onomatopoeia) -> Bool {
        item.collection.isSpecialty && !isUnlocked(item)
    }

    // MARK: Reward video

    var canWatchRewardedVideo: Bool {
        rewardedAds.isAvailable && lockedMainCount > 0 && !reachedDailyVideoLimit
    }

    /// Today's reward videos are used up (they come back tomorrow).
    var reachedDailyVideoLimit: Bool {
        let limit = monetization.rewarded.maxVideosPerDay
        guard limit > 0 else { return false }
        _ = rewardedVideoTick
        return store.videosWatchedToday() >= limit
    }

    /// Shown where the video button would be once today's videos are used up.
    var dailyVideoLimitMessage: String? {
        guard rewardedAds.isAvailable, lockedMainCount > 0, reachedDailyVideoLimit else { return nil }
        return String(localized: "That's today's videos. More tomorrow.")
    }

    /// The locked word a reward video would open first, if any.
    var videoTarget: Onomatopoeia? {
        let focused = unlockFocusID.flatMap { library.item(id: $0) }
        return [focused, currentItem].compactMap { $0 }.first { $0.collection == .main && !isUnlocked($0) }
    }

    /// Plays a reward video; when watched to the end, words open for good:
    /// first the locked word on screen (if any), then the next locked words.
    func watchRewardedVideo(completion: ((Bool) -> Void)? = nil) {
        let words = monetization.rewarded.wordsPerVideo
        guard !reachedDailyVideoLimit else {
            showToast(String(localized: "That's today's videos. More tomorrow."))
            completion?(false)
            return
        }
        guard rewardedAds.isReady else {
            ensureAdsPrepared()
            showToast(String(localized: "No video right now. Please try again in a moment."))
            completion?(false)
            return
        }
        let chosen = videoTarget
        rewardedAds.show(onReward: { [weak self] in
            guard let self else { return }
            if let chosen, words > 0 { self.store.addPriorityUnlock(chosen.id) }
            self.store.recordRewardedVideo()
            self.rewardedVideoTick += 1
            self.refreshSharedContent()
        }, onFinish: { [weak self] earned in
            guard let self else { return }
            if earned {
                if let chosen, words > 1 {
                    self.showToast(String(localized: "\(chosen.japanese) is open, plus \(words - 1) more"))
                } else if let chosen, words == 1 {
                    self.showToast(String(localized: "\(chosen.japanese) is open"))
                } else {
                    self.showToast(words == 1 ? String(localized: "1 word unlocked") : String(localized: "\(words) words unlocked"))
                }
            }
            completion?(earned)
        })
    }
}
