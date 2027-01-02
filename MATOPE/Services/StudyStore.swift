import Foundation
import Observation

/// Which words a study session draws from.
enum StudyScope: String, CaseIterable, Identifiable {
    case all          // every word that is open (free, earned or bought)
    case collection   // only words in Your Collection

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "All open words")
        case .collection: return String(localized: "Your collection")
        }
    }
}

/// Study progress and options, kept on the device like everything else.
@MainActor
@Observable
final class StudyStore {
    private(set) var cards: [String: StudyCard] = [:]
    private(set) var scope: StudyScope = .all
    /// Optional focus within the released main collection; session-local, not a saved preference.
    var focusedVolume: Int?
    /// New words met at the start of a session (10 or more), then asked in the check.
    private(set) var newPerSession = 10
    /// Due reviews mixed into the check, at most.
    private(set) var reviewsPerSession = 10
    /// Sound in study: each new word, and the example sentence after an answer.
    /// Off when the person can't use sound.
    private(set) var listeningEnabled = true

    static let newOptions = [10, 15, 20]
    static let reviewOptions = [10, 20, 30]

    private let defaults: UserDefaults

    private enum Key {
        static let cards = "matope.study.cards.v1"
        static let scope = "matope.study.scope.v1"
        static let reviews = "matope.study.reviewsPerSession.v2"
        static let new = "matope.study.newPerSession.v2"
        static let listening = "matope.study.listening.v1"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Key.cards),
           let decoded = try? JSONDecoder().decode([String: StudyCard].self, from: data) {
            cards = decoded
        }
        scope = defaults.string(forKey: Key.scope).flatMap(StudyScope.init(rawValue:)) ?? .all
        if let reviews = defaults.object(forKey: Key.reviews) as? Int,
           Self.reviewOptions.contains(reviews) { reviewsPerSession = reviews }
        if let new = defaults.object(forKey: Key.new) as? Int,
           Self.newOptions.contains(new) { newPerSession = new }
        listeningEnabled = defaults.object(forKey: Key.listening) as? Bool ?? true
    }

    func card(_ id: String) -> StudyCard? { cards[id] }

    /// Records an answer and returns the updated card.
    @discardableResult
    func record(_ id: String, rating: StudyRating, now: Date = Date()) -> StudyCard {
        let updated = StudyScheduler.next(cards[id], rating: rating, now: now)
        cards[id] = updated
        save()
        return updated
    }

    func resetProgress() {
        cards.removeAll()
        defaults.removeObject(forKey: Key.cards)
    }

    // MARK: Options

    func setScope(_ value: StudyScope) {
        scope = value
        defaults.set(value.rawValue, forKey: Key.scope)
    }

    func setReviewsPerSession(_ value: Int) {
        reviewsPerSession = value
        defaults.set(value, forKey: Key.reviews)
    }

    func setNewPerSession(_ value: Int) {
        newPerSession = max(value, Self.newOptions.first ?? 10)
        defaults.set(newPerSession, forKey: Key.new)
    }

    func setListeningEnabled(_ value: Bool) {
        listeningEnabled = value
        defaults.set(value, forKey: Key.listening)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(cards) {
            defaults.set(data, forKey: Key.cards)
        }
    }
}
