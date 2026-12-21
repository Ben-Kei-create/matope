import XCTest
@testable import MATOPE

@MainActor
final class UnlockLogicTests: XCTestCase {
    private func word(_ id: String, pack: String? = nil) throws -> Onomatopoeia {
        var json: [String: Any] = ["id": id, "japanese": "テスト", "romaji": "TESUTO",
                                   "meanings": [["translation": "Test"]]]
        if let pack { json["packId"] = pack }
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(Onomatopoeia.self, from: data)
    }

    /// One free word, then five locked ones (vol2).
    private func sampleItems() throws -> [Onomatopoeia] {
        try [word("00001"), word("00002", pack: "vol2"), word("00003", pack: "vol2"),
             word("00004", pack: "vol2"), word("00005", pack: "vol2"), word("00006", pack: "vol2")]
    }

    func testFreeWordsAreOpenAndPaidWordsAreNot() throws {
        let purchases = PurchaseManager(config: .fallback)
        XCTAssertTrue(purchases.isUnlocked(try word("00001")))
        XCTAssertTrue(purchases.isUnlocked(try word("00001", pack: "")))
        XCTAssertFalse(purchases.isUnlocked(try word("00002", pack: "vol2")))
    }

    func testAllowanceOpensNextLockedWordsInCuratedOrder() throws {
        let items = try sampleItems()
        let ids = AppModel.earnedIDs(items: items, allowance: 2, priority: [], isPurchased: { $0.packId == nil })
        XCTAssertEqual(ids, ["00002", "00003"])
    }

    func testNoAllowanceOpensNothing() throws {
        let ids = AppModel.earnedIDs(items: try sampleItems(), allowance: 0, priority: ["00004"],
                                     isPurchased: { $0.packId == nil })
        XCTAssertTrue(ids.isEmpty)
    }

    func testVideoOpensTheWordOnScreenFirst() throws {
        let items = try sampleItems()
        let ids = AppModel.earnedIDs(items: items, allowance: 2, priority: ["00006"], isPurchased: { $0.packId == nil })
        XCTAssertEqual(ids, ["00006", "00002"])
    }

    func testAWatchedVideoNeverClosesAWordThatWasOpen() throws {
        let items = try sampleItems()
        let free: (Onomatopoeia) -> Bool = { $0.packId == nil }
        let before = AppModel.earnedIDs(items: items, allowance: 2, priority: [], isPurchased: free)
        // A video adds 2 words and puts the viewed word first.
        let after = AppModel.earnedIDs(items: items, allowance: 4, priority: ["00006"], isPurchased: free)
        XCTAssertTrue(before.isSubset(of: after))
        XCTAssertTrue(after.contains("00006"))
        XCTAssertEqual(after.count, 4)
    }

    func testPriorityWordsThatAreBoughtDontUseTheAllowance() throws {
        let items = try sampleItems()
        let ids = AppModel.earnedIDs(items: items, allowance: 1, priority: ["00006"],
                                     isPurchased: { $0.packId == nil || $0.id == "00006" })
        XCTAssertEqual(ids, ["00002"])
    }

    func testDailyWordsOpenOnTheFirstDay() throws {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let config = MonetizationConfig(products: [], packs: [MonetizationConfig.Pack(id: "vol2", name: "Vol. 2")],
                                        freeWords: MonetizationConfig.FreeWords(dailyUnlocks: 1),
                                        rewarded: .fallback, banner: .off, subscriptionsEnabled: false)
        let source = StubSource(library: ContentLibrary(items: try sampleItems(), categories: [], datasetLabel: nil),
                                monetization: config)
        let model = AppModel(source: source, store: UserLibraryStore(defaults: defaults))

        XCTAssertEqual(model.freeWordAllowance, 1)
        XCTAssertTrue(model.isUnlocked(try XCTUnwrap(model.library.item(id: "00002"))))
        XCTAssertFalse(model.isUnlocked(try XCTUnwrap(model.library.item(id: "00003"))))
        XCTAssertEqual(model.lockedCount, 4)
    }
}

private struct StubSource: ContentSource {
    let library: ContentLibrary
    let monetization: MonetizationConfig

    func loadLibrary() throws -> ContentLibrary { library }
    func loadMonetization() -> MonetizationConfig { monetization }
}
