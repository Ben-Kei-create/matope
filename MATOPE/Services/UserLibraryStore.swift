import Foundation
import Observation
import SwiftUI

/// Everything kept on the device: favourites, last viewed word, viewed words,
/// order and voice settings. No account and no cloud sync.
@MainActor
@Observable
final class UserLibraryStore {
    struct Favorite: Codable, Hashable {
        let id: String
        let addedAt: Date
    }

    private(set) var favorites: [Favorite] = []
    private(set) var favoriteIDs: Set<String> = []
    private(set) var viewedIDs: Set<String> = []
    private(set) var lastViewedID: String?
    private(set) var displayOrder: DisplayOrder = .curated
    private(set) var shuffleSeed: UInt64 = 1
    private(set) var speechSpeed: SpeechSpeed = .natural
    private(set) var preferRecordedAudio = true
    /// The voice the person picked. Paid voices fall back to the free one
    /// without a purchase (see `AppModel.activeVoice`).
    private(set) var voice: PronunciationVoice = .free
    private(set) var hasLearnedGestures = false
    private(set) var pronounceOnTap = true
    private(set) var playsInSilentMode = true
    private(set) var hapticsEnabled = true
    /// Each word plays its own vibration (Core Haptics) instead of one plain tap.
    private(set) var wordHapticsEnabled = true
    private(set) var reduceMotion = false
    private(set) var showsStartScreen = true
    private(set) var appearance: AppAppearance = .system
    private(set) var launchCount = 0
    private(set) var firstLaunchDate = Date()
    private(set) var lastReviewPromptVersion: String?
    /// Reward videos watched to the end. Each one opens words for good.
    private(set) var rewardedVideoCount = 0
    /// The latest day (counted from the first launch) whose free words were announced.
    private(set) var announcedFreeDay = 0
    /// Locked words the person opened with a video, in order. They take the
    /// free allowance before the next words in curated order do.
    private(set) var priorityUnlockIDs: [String] = []
    /// Videos watched on `videosDay` (for the daily limit).
    private(set) var videosOnDay = 0
    /// The calendar day `videosOnDay` counts, as "yyyy-MM-dd" in the device's time zone.
    private(set) var videosDay: String?
    /// The full launch animation has played once; later launches get a short one.
    private(set) var hasSeenFullIntro = false
    /// Words that were lit the last time the Sense Map was open, so new ones can bloom.
    private(set) var senseMapLitIDs: Set<String> = []
    /// False until the Sense Map has been opened once (the first visit doesn't bloom everything).
    private(set) var hasOpenedSenseMap = false
    /// The meaning language the person picked; nil = follow the iPhone's languages.
    private(set) var meaningLanguage: MeaningLanguage?
    /// The one-time "Meanings in Español · Change" card has been shown.
    private(set) var hasSeenMeaningLanguageNotice = false
    /// Main / Dialects / Kango: the room the viewer is in.
    private(set) var selectedCollection: WordCollection = .main
    /// Last word seen in each room, so switching back returns to the same page.
    private(set) var lastViewedByCollection: [String: String] = [:]

    private let defaults: UserDefaults

    private enum Key {
        static let favorites = "matope.favorites.v1"
        static let viewed = "matope.viewed.v1"
        static let lastViewed = "matope.lastViewed.v1"
        static let order = "matope.displayOrder.v1"
        static let seed = "matope.shuffleSeed.v1"
        static let speed = "matope.speechSpeed.v1"
        static let recorded = "matope.preferRecordedAudio.v1"
        static let voice = "matope.voice.v1"
        static let learned = "matope.hasLearnedGestures.v1"
        static let pronounceOnTap = "matope.pronounceOnTap.v1"
        static let silentMode = "matope.playsInSilentMode.v1"
        static let haptics = "matope.haptics.v1"
        static let wordHaptics = "matope.wordHaptics.v1"
        static let reduceMotion = "matope.reduceMotion.v1"
        static let startScreen = "matope.showsStartScreen.v1"
        static let appearance = "matope.appearance.v1"
        static let launchCount = "matope.launchCount.v1"
        static let firstLaunch = "matope.firstLaunch.v1"
        static let reviewVersion = "matope.lastReviewPromptVersion.v1"
        static let rewardedVideos = "matope.rewardedVideos.v1"
        static let announcedFreeDay = "matope.announcedFreeDay.v1"
        static let priorityUnlocks = "matope.priorityUnlocks.v1"
        static let fullIntro = "matope.hasSeenFullIntro.v1"
        static let senseMapLit = "matope.senseMapLit.v1"
        static let senseMapOpened = "matope.senseMapOpened.v1"
        static let videosOnDay = "matope.videosOnDay.v1"
        static let videosDay = "matope.videosDay.v1"
        static let meaningLanguage = "matope.meaningLanguage.v1"
        static let meaningLanguageNotice = "matope.meaningLanguageNotice.v1"
        static let selectedCollection = "matope.selectedCollection.v1"
        static let lastViewedByCollection = "matope.lastViewedByCollection.v1"
    }

    /// Read before the model exists, so the start screen can be skipped without a flash.
    nonisolated static func storedShowsStartScreen(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: Key.startScreen) as? Bool ?? true
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Key.favorites),
           let decoded = try? JSONDecoder().decode([Favorite].self, from: data) {
            favorites = decoded
            favoriteIDs = Set(decoded.map(\.id))
        }
        viewedIDs = Set(defaults.stringArray(forKey: Key.viewed) ?? [])
        lastViewedID = defaults.string(forKey: Key.lastViewed)
        displayOrder = defaults.string(forKey: Key.order).flatMap(DisplayOrder.init(rawValue:)) ?? .curated
        let storedSeed = defaults.object(forKey: Key.seed) as? NSNumber
        shuffleSeed = storedSeed?.uint64Value ?? UInt64.random(in: 1...UInt64.max)
        speechSpeed = defaults.string(forKey: Key.speed).flatMap(SpeechSpeed.init(rawValue:)) ?? .natural
        preferRecordedAudio = defaults.object(forKey: Key.recorded) as? Bool ?? true
        voice = defaults.string(forKey: Key.voice).flatMap(PronunciationVoice.init(rawValue:)) ?? .free
        hasLearnedGestures = defaults.bool(forKey: Key.learned)
        pronounceOnTap = defaults.object(forKey: Key.pronounceOnTap) as? Bool ?? true
        playsInSilentMode = defaults.object(forKey: Key.silentMode) as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: Key.haptics) as? Bool ?? true
        wordHapticsEnabled = defaults.object(forKey: Key.wordHaptics) as? Bool ?? true
        reduceMotion = defaults.bool(forKey: Key.reduceMotion)
        showsStartScreen = defaults.object(forKey: Key.startScreen) as? Bool ?? true
        appearance = defaults.string(forKey: Key.appearance).flatMap(AppAppearance.init(rawValue:)) ?? .system
        launchCount = defaults.integer(forKey: Key.launchCount)
        if let first = defaults.object(forKey: Key.firstLaunch) as? Date {
            firstLaunchDate = first
        } else {
            defaults.set(firstLaunchDate, forKey: Key.firstLaunch)
        }
        lastReviewPromptVersion = defaults.string(forKey: Key.reviewVersion)
        rewardedVideoCount = defaults.integer(forKey: Key.rewardedVideos)
        announcedFreeDay = defaults.integer(forKey: Key.announcedFreeDay)
        priorityUnlockIDs = defaults.stringArray(forKey: Key.priorityUnlocks) ?? []
        hasSeenFullIntro = defaults.bool(forKey: Key.fullIntro)
        senseMapLitIDs = Set(defaults.stringArray(forKey: Key.senseMapLit) ?? [])
        hasOpenedSenseMap = defaults.bool(forKey: Key.senseMapOpened)
        videosOnDay = defaults.integer(forKey: Key.videosOnDay)
        videosDay = defaults.string(forKey: Key.videosDay)
        meaningLanguage = defaults.string(forKey: Key.meaningLanguage).flatMap(MeaningLanguage.init(rawValue:))
        hasSeenMeaningLanguageNotice = defaults.bool(forKey: Key.meaningLanguageNotice)
        selectedCollection = defaults.string(forKey: Key.selectedCollection).flatMap(WordCollection.init(rawValue:)) ?? .main
        lastViewedByCollection = defaults.dictionary(forKey: Key.lastViewedByCollection) as? [String: String] ?? [:]
    }

    // MARK: Favourites

    func isFavorite(_ id: String) -> Bool { favoriteIDs.contains(id) }

    func toggleFavorite(_ id: String) {
        if favoriteIDs.contains(id) {
            favorites.removeAll { $0.id == id }
            favoriteIDs.remove(id)
        } else {
            favorites.insert(Favorite(id: id, addedAt: Date()), at: 0)
            favoriteIDs.insert(id)
        }
        if let data = try? JSONEncoder().encode(favorites) {
            defaults.set(data, forKey: Key.favorites)
        }
    }

    // MARK: Viewing state

    func markViewed(_ id: String) {
        lastViewedID = id
        defaults.set(id, forKey: Key.lastViewed)
        lastViewedByCollection[selectedCollection.rawValue] = id
        defaults.set(lastViewedByCollection, forKey: Key.lastViewedByCollection)
        if viewedIDs.insert(id).inserted {
            defaults.set(Array(viewedIDs), forKey: Key.viewed)
        }
    }

    func setSelectedCollection(_ collection: WordCollection) {
        selectedCollection = collection
        defaults.set(collection.rawValue, forKey: Key.selectedCollection)
    }

    func lastViewedID(in collection: WordCollection) -> String? {
        lastViewedByCollection[collection.rawValue]
    }

    func resetViewed() {
        viewedIDs.removeAll()
        defaults.removeObject(forKey: Key.viewed)
    }

    func markGesturesLearned() {
        guard !hasLearnedGestures else { return }
        hasLearnedGestures = true
        defaults.set(true, forKey: Key.learned)
    }

    // MARK: Settings

    func setDisplayOrder(_ order: DisplayOrder) {
        displayOrder = order
        defaults.set(order.rawValue, forKey: Key.order)
        if order == .shuffled { reshuffle() }
    }

    func reshuffle() {
        shuffleSeed = UInt64.random(in: 1...UInt64.max)
        defaults.set(NSNumber(value: shuffleSeed), forKey: Key.seed)
    }

    func setSpeechSpeed(_ speed: SpeechSpeed) {
        speechSpeed = speed
        defaults.set(speed.rawValue, forKey: Key.speed)
    }

    func setPreferRecordedAudio(_ value: Bool) {
        preferRecordedAudio = value
        defaults.set(value, forKey: Key.recorded)
    }

    func setVoice(_ value: PronunciationVoice) {
        voice = value
        defaults.set(value.rawValue, forKey: Key.voice)
    }

    func setPronounceOnTap(_ value: Bool) {
        pronounceOnTap = value
        defaults.set(value, forKey: Key.pronounceOnTap)
    }

    func setPlaysInSilentMode(_ value: Bool) {
        playsInSilentMode = value
        defaults.set(value, forKey: Key.silentMode)
    }

    func setHapticsEnabled(_ value: Bool) {
        hapticsEnabled = value
        defaults.set(value, forKey: Key.haptics)
    }

    func setWordHapticsEnabled(_ value: Bool) {
        wordHapticsEnabled = value
        defaults.set(value, forKey: Key.wordHaptics)
    }

    /// Remembers which words were lit on the Sense Map just now.
    func recordSenseMapLit(_ ids: Set<String>) {
        senseMapLitIDs = ids
        hasOpenedSenseMap = true
        defaults.set(Array(ids).sorted(), forKey: Key.senseMapLit)
        defaults.set(true, forKey: Key.senseMapOpened)
    }

    func setReduceMotion(_ value: Bool) {
        reduceMotion = value
        defaults.set(value, forKey: Key.reduceMotion)
    }

    func setShowsStartScreen(_ value: Bool) {
        showsStartScreen = value
        defaults.set(value, forKey: Key.startScreen)
    }

    func setAppearance(_ value: AppAppearance) {
        appearance = value
        defaults.set(value.rawValue, forKey: Key.appearance)
    }

    func setMeaningLanguage(_ value: MeaningLanguage) {
        meaningLanguage = value
        defaults.set(value.rawValue, forKey: Key.meaningLanguage)
    }

    func markMeaningLanguageNoticeSeen() {
        hasSeenMeaningLanguageNotice = true
        defaults.set(true, forKey: Key.meaningLanguageNotice)
    }

    func clearFavorites() {
        favorites.removeAll()
        favoriteIDs.removeAll()
        defaults.removeObject(forKey: Key.favorites)
    }

    // MARK: Launches and review prompt

    func recordLaunch() {
        launchCount += 1
        defaults.set(launchCount, forKey: Key.launchCount)
    }

    func markReviewPrompted(version: String) {
        lastReviewPromptVersion = version
        defaults.set(version, forKey: Key.reviewVersion)
    }

    // MARK: Free words

    /// Whole calendar days since the first launch (0 on the first day).
    /// It never goes backwards, so setting the clock back loses nothing.
    func freeDayIndex(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: firstLaunchDate)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        return max(days, announcedFreeDay, 0)
    }

    func recordRewardedVideo(now: Date = Date(), calendar: Calendar = .current) {
        rewardedVideoCount += 1
        defaults.set(rewardedVideoCount, forKey: Key.rewardedVideos)
        let today = Self.dayKey(now, calendar: calendar)
        videosOnDay = videosDay == today ? videosOnDay + 1 : 1
        videosDay = today
        defaults.set(videosOnDay, forKey: Key.videosOnDay)
        defaults.set(today, forKey: Key.videosDay)
    }

    /// Reward videos watched today.
    func videosWatchedToday(now: Date = Date(), calendar: Calendar = .current) -> Int {
        videosDay == Self.dayKey(now, calendar: calendar) ? videosOnDay : 0
    }

    nonisolated static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    func addPriorityUnlock(_ id: String) {
        guard !priorityUnlockIDs.contains(id) else { return }
        priorityUnlockIDs.append(id)
        defaults.set(priorityUnlockIDs, forKey: Key.priorityUnlocks)
    }

    func markFullIntroSeen() {
        guard !hasSeenFullIntro else { return }
        hasSeenFullIntro = true
        defaults.set(true, forKey: Key.fullIntro)
    }

    func markFreeDayAnnounced(_ day: Int) {
        guard day > announcedFreeDay else { return }
        announcedFreeDay = day
        defaults.set(day, forKey: Key.announcedFreeDay)
    }
}

/// Light or dark for the paper screens (gallery, collection, store, settings).
/// The viewer always follows each word's own colours.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return String(localized: "System")
        case .light: return String(localized: "Light")
        case .dark: return String(localized: "Dark")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
