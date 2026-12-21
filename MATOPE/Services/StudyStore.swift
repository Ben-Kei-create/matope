import Foundation
import Observation

/// Which words a study session draws from.
enum StudyScope: String, CaseIterable, Identifiable {
    case all          // every word that is open (free, earned or bought)
    case collection   // only words in Your Collection

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All open words"
        case .collection: return "Your collection"
        }
    }
}

/// Study progress and options, kept on the device like everything else.
@MainActor
@Observable
final class StudyStore {
    private(set) var cards: [String: StudyCard] = [:]
    private(set) var scope: StudyScope = .all
    /// Cards per session (reviews first, then new words).
    private(set) var sessionSize = 15
    /// New words introduced per session, at most.
    private(set) var newPerSession = 5
    /// Listening questions (sound → word). Off when the person can't use sound.
    private(set) var listeningEnabled = true

    static let sessionSizes = [10, 15, 25]
    static let newOptions = [0, 3, 5, 10]

    private let defaults: UserDefaults

    private enum Key {
        static let cards = "matope.study.cards.v1"
        static let scope = "matope.study.scope.v1"
        static let size = "matope.study.sessionSize.v1"
        static let new = "matope.study.newPerSession.v1"
        static let listening = "matope.study.listening.v1"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Key.cards),
           let decoded = try? JSONDecoder().decode([String: StudyCard].self, from: data) {
            cards = decoded
        }
        scope = defaults.string(forKey: Key.scope).flatMap(StudyScope.init(rawValue:)) ?? .all
        if let size = defaults.object(forKey: Key.size) as? Int { sessionSize = size }
        if let new = defaults.object(forKey: Key.new) as? Int { newPerSession = new }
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

    func setSessionSize(_ value: Int) {
        sessionSize = value
        defaults.set(value, forKey: Key.size)
    }

    func setNewPerSession(_ value: Int) {
        newPerSession = value
        defaults.set(value, forKey: Key.new)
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
