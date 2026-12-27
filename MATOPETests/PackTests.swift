import XCTest
@testable import MATOPE

@MainActor
final class PackTests: XCTestCase {
    func testCollectionsSplitMainDialectAndKango() throws {
        let library = try BundleContentSource().loadLibrary()
        XCTAssertEqual(library.items(in: .main).count, 200)
        XCTAssertEqual(library.items(in: .dialect).count, 163)
        XCTAssertEqual(library.items(in: .kango).count, 83)
        XCTAssertEqual(library.items.count, 446)
    }

    func testPreviewSamplesAreTheFirstFivePackWords() throws {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(store: UserLibraryStore(defaults: defaults))
        let dialect = model.library.items(in: .dialect)
        XCTAssertEqual(dialect.count, 163)
        for item in dialect.prefix(WordCollection.previewCount) {
            XCTAssertTrue(model.isPreviewSample(item), item.id)
            XCTAssertTrue(model.isUnlocked(item), item.id)
        }
        if dialect.count > WordCollection.previewCount {
            XCTAssertFalse(model.isUnlocked(dialect[WordCollection.previewCount]))
        }
        let kango = model.library.items(in: .kango)
        for item in kango.prefix(WordCollection.previewCount) {
            XCTAssertTrue(model.isUnlocked(item), item.id)
        }
        if kango.count > WordCollection.previewCount {
            XCTAssertFalse(model.isUnlocked(kango[WordCollection.previewCount]))
        }
    }

    func testLifetimeDoesNotUnlockSpecialtyPacks() throws {
        let library = try BundleContentSource().loadLibrary()
        let config = BundleContentSource().loadMonetization()
        let lifetime = try XCTUnwrap(config.entry(forProduct: "com.benkeicreate.matope.lifetime"))
        XCTAssertFalse(lifetime.packIds.contains("dialect"))
        XCTAssertFalse(lifetime.packIds.contains("kango"))
        let dialect = try XCTUnwrap(library.items(in: .dialect).dropFirst(WordCollection.previewCount).first)
        XCTAssertEqual(dialect.packId, "dialect")
        XCTAssertFalse(lifetime.packIds.contains(dialect.packId ?? ""))
    }

    func testPackWordsDecodeRegionReadingAndPhrase() throws {
        let library = try BundleContentSource().loadLibrary()
        let dialect = try XCTUnwrap(library.item(id: "10001"))
        XCTAssertEqual(dialect.japanese, "キトキト")
        XCTAssertFalse(dialect.displayRegion?.isEmpty ?? true)
        let kango = try XCTUnwrap(library.item(id: "20001"))
        XCTAssertEqual(kango.japanese, "轟々")
        XCTAssertEqual(kango.reading, "ごうごう")
        XCTAssertFalse(kango.displayPhrase?.isEmpty ?? true)
    }

    func testRewardVideosStayOnTheMainCollection() throws {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(store: UserLibraryStore(defaults: defaults))
        model.setCollection(.dialect)
        if let locked = model.library.items(in: .dialect).first(where: { !model.isUnlocked($0) }) {
            model.unlockFocusID = locked.id
            XCTAssertNotEqual(model.videoTarget?.id, locked.id)
            XCTAssertTrue(model.videoTarget == nil || model.videoTarget?.collection == .main)
        }
    }
}
