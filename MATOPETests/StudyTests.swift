import XCTest
@testable import MATOPE

@MainActor
final class StudyTests: XCTestCase {
    private func word(_ id: String, pack: String? = nil) throws -> Onomatopoeia {
        var json: [String: Any] = ["id": id, "japanese": "テスト\(id)", "romaji": "TESUTO",
                                   "meanings": [["translation": "Test \(id)"]]]
        if let pack { json["packId"] = pack }
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(Onomatopoeia.self, from: data)
    }

    // MARK: Scheduler

    func testNewWordGoesThroughLearningStepsThenGraduatesToOneDay() {
        let now = Date()
        let first = StudyScheduler.next(nil, rating: .good, now: now)
        XCTAssertEqual(first.phase, .learning)
        XCTAssertEqual(first.due.timeIntervalSince(now), 600, accuracy: 1)

        let second = StudyScheduler.next(first, rating: .good, now: now)
        XCTAssertEqual(second.phase, .review)
        XCTAssertEqual(second.intervalDays, 1)
        XCTAssertTrue(second.isLearned)
    }

    func testEasyGraduatesStraightToFourDays() {
        let card = StudyScheduler.next(nil, rating: .easy)
        XCTAssertEqual(card.phase, .review)
        XCTAssertEqual(card.intervalDays, 4)
    }

    func testForgettingAReviewedWordSendsItToRelearningAndLowersEase() {
        var card = StudyScheduler.next(nil, rating: .easy)
        card = StudyScheduler.next(card, rating: .good)
        let interval = card.intervalDays
        let forgotten = StudyScheduler.next(card, rating: .again)
        XCTAssertEqual(forgotten.phase, .relearning)
        XCTAssertEqual(forgotten.lapses, 1)
        XCTAssertLessThan(forgotten.ease, card.ease)
        XCTAssertLessThan(forgotten.intervalDays, interval)
    }

    func testGoodAlwaysGivesALongerGapThanHard() {
        var card = StudyScheduler.next(nil, rating: .easy)
        card = StudyScheduler.next(card, rating: .good)
        let preview = StudyScheduler.preview(card)
        XCTAssertLessThan(preview[.again] ?? 0, preview[.hard] ?? 0)
        XCTAssertLessThan(preview[.hard] ?? 0, preview[.good] ?? 0)
        XCTAssertLessThan(preview[.good] ?? 0, preview[.easy] ?? 0)
    }

    func testShortLabels() {
        XCTAssertEqual(StudyScheduler.shortLabel(30), "<1m")
        XCTAssertEqual(StudyScheduler.shortLabel(600), "10m")
        XCTAssertEqual(StudyScheduler.shortLabel(86_400), "1d")
    }

    // MARK: Session order

    func testEveryWordIsAskedOnceAndTheLastShownWordIsNeverFirst() throws {
        let new = try (1...10).map { try word(String(format: "%05d", $0)) }
        let reviews = try (11...16).map { try word(String(format: "%05d", $0)) }
        for _ in 0..<200 {
            let order = StudySession.arrangeQuestions(new: new, reviews: reviews, lastShownID: new.last?.id)
            XCTAssertEqual(order.count, 16)
            XCTAssertEqual(Set(order.map(\.id)).count, 16)
            XCTAssertNotEqual(order.first?.id, new.last?.id)
        }
    }

    func testFocusedPracticeKeepsMissedOrderWithoutDuplicatesOrUnavailableWords() throws {
        let a = try word("00001")
        let b = try word("00002")
        let c = try word("00003")
        let selected = StudySession.practiceItems(ids: [b.id, "locked", a.id, b.id], available: [a, b, c])
        XCTAssertEqual(selected.map(\.id), [b.id, a.id])
        XCTAssertTrue(StudySession.practiceItems(ids: [], available: [a]).isEmpty)
        XCTAssertTrue(StudySession.practiceItems(ids: ["locked"], available: [a]).isEmpty)
    }

    func testFocusedPracticeAnswersDoNotChangeReviewSchedule() throws {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let a = try word("00001")
        let b = try word("00002")
        let progress = StudyStore(defaults: defaults)
        progress.record(a.id, rating: .good)
        progress.record(b.id, rating: .easy)
        let before = progress.cards
        let source = PracticeSource(library: ContentLibrary(items: [a, b], categories: [], datasetLabel: nil))
        let model = AppModel(source: source, store: UserLibraryStore(defaults: defaults), study: progress)
        let session = StudySession(model: model, practiceIDs: [a.id, a.id, "missing"])
        XCTAssertTrue(session.isPractice)
        XCTAssertEqual(session.questionCount, 1)
        let first = try XCTUnwrap(session.current)
        XCTAssertEqual(first.item.id, a.id)
        let wrong = try XCTUnwrap(first.options.first { $0.id != a.id })
        session.choose(wrong)
        XCTAssertEqual(session.missedIDs, [a.id])
        session.advance()
        session.choose(try XCTUnwrap(session.current?.item))
        session.advance()
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(progress.cards, before)
    }

    func testVolumeFocusFiltersTheActualSessionAndNeverUnlocksWords() throws {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let a = try word("00001")
        let boundary = try word("00100")
        let b = try word("00101")
        let locked = try word("00102", pack: "vol2")
        let dialect = try word("10001", pack: "dialect")
        let progress = StudyStore(defaults: defaults)
        let config = MonetizationConfig(products: [], packs: [MonetizationConfig.Pack(id: "vol2", name: "Vol. 2")],
                                        freeWords: MonetizationConfig.FreeWords(dailyUnlocks: 0),
                                        rewarded: .fallback, banner: .off, subscriptionsEnabled: false)
        let source = PracticeSource(library: ContentLibrary(items: [a, boundary, b, locked, dialect], categories: [], datasetLabel: nil), monetization: config)
        let store = UserLibraryStore(defaults: defaults)
        let model = AppModel(source: source, store: store, study: progress)
        XCTAssertEqual(model.studyVolumeOptions, [1, 2])
        XCTAssertEqual(model.studyPool.map(\.id), [a.id, boundary.id, b.id])
        progress.focusedVolume = 2
        XCTAssertEqual(model.studyNewItems.map(\.id), [b.id])
        let session = StudySession(model: model)
        XCTAssertEqual(session.questionCount, 1)
        XCTAssertTrue(session.steps.allSatisfy { $0.item.id == b.id })
        XCTAssertFalse(model.isUnlocked(locked))
        store.toggleFavorite(a.id)
        progress.setScope(.collection)
        XCTAssertTrue(model.studyPool.isEmpty)
        store.toggleFavorite(b.id)
        XCTAssertEqual(model.studyPool.map(\.id), [b.id])
        progress.focusedVolume = nil
        XCTAssertEqual(model.studyPool.map(\.id), [a.id, b.id])
        progress.setScope(.all)
        progress.focusedVolume = 2
        model.setCollection(.dialect)
        XCTAssertTrue(model.studyVolumeOptions.isEmpty)
        XCTAssertNil(model.activeStudyVolume)
        XCTAssertEqual(model.studyPool.map(\.id), [dialect.id])
        model.setCollection(.main)
        XCTAssertEqual(model.studyPool.map(\.id), [b.id])
        XCTAssertNil(StudyStore(defaults: defaults).focusedVolume)
    }

    func testStudyStoreNeverOffersFewerThanTenNewWords() throws {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = StudyStore(defaults: defaults)
        XCTAssertEqual(store.newPerSession, 10)
        store.setNewPerSession(3)
        XCTAssertEqual(store.newPerSession, 10)
        store.setNewPerSession(20)
        XCTAssertEqual(StudyStore(defaults: defaults).newPerSession, 20)
    }

    // MARK: Fill the gap

    func testClozeCutsTheSentenceAtTheWord() {
        XCTAssertEqual(StudyCloze.split("星がキラキラ光っている。", around: "キラキラ"), ["星が", "光っている。"])
    }

    func testRepeatedWordBecomesOneGap() {
        XCTAssertEqual(StudyCloze.split("子馬がぽっくりぽっくり歩く。", around: "ぽっくり"), ["子馬が", "歩く。"])
        XCTAssertEqual(StudyCloze.split("ドンとたたいて、またドン。", around: "ドン"), ["", "とたたいて、また", "。"])
    }

    func testHiraganaAndKatakanaCountAsTheSameWord() {
        XCTAssertEqual(StudyCloze.split("胸がどきどきする。", around: "ドキドキ"), ["胸が", "する。"])
    }

    func testNoGapWhenTheWordIsMissing() {
        XCTAssertNil(StudyCloze.split("雨が降っている。", around: "ザーザー"))
    }
}

private struct PracticeSource: ContentSource {
    let library: ContentLibrary
    var monetization: MonetizationConfig = .fallback
    func loadLibrary() throws -> ContentLibrary { library }
    func loadMonetization() -> MonetizationConfig { monetization }
}
