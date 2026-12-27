import XCTest
@testable import MATOPE

/// Checks the bundled word data before every release, so adding words
/// (WordBank/tools/merge_volume.py) can't quietly break the app.
@MainActor
final class DataIntegrityTests: XCTestCase {
    private func loadLibrary() throws -> ContentLibrary {
        try BundleContentSource().loadLibrary()
    }

    private func rawItems() throws -> [[String: Any]] {
        var items: [[String: Any]] = []
        for name in ["onomatopoeia", "dialect", "kango"] {
            guard let url = AssetLocator.shared.url(for: name, kind: .data) else {
                if name == "onomatopoeia" { XCTFail("onomatopoeia.json is missing") }
                continue
            }
            let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
            if let file = object as? [String: Any], let fileItems = file["items"] as? [[String: Any]] {
                items += fileItems
            } else if let array = object as? [[String: Any]] {
                items += array
            }
        }
        return items
    }

    func testLibraryLoadsWithoutDroppingWords() throws {
        let library = try loadLibrary()
        XCTAssertFalse(library.items.isEmpty)
        // ContentLibrary drops duplicate IDs silently; the file itself must have none.
        XCTAssertEqual(try rawItems().count, library.items.count, "onomatopoeia.json has duplicate IDs")
    }

    /// Study asks each word in one of its example sentences with the word left out,
    /// so at least one example must contain the word itself.
    func testEveryWordCanBeAskedInAnExampleSentence() throws {
        for item in try loadLibrary().items {
            XCTAssertFalse(StudyCloze.all(for: item).isEmpty,
                           "\(item.id) \(item.japanese): no example sentence contains the word")
        }
    }

    func testIDsAreFiveDigits() throws {
        for item in try loadLibrary().items {
            XCTAssertEqual(item.id.count, 5, item.id)
            XCTAssertNotNil(Int(item.id), item.id)
        }
    }

    func testEveryWordHasAMeaningAndCompleteExamples() throws {
        for item in try loadLibrary().items {
            XCTAssertFalse(item.japanese.isEmpty, item.id)
            XCTAssertFalse(item.romaji.isEmpty, item.id)
            XCTAssertFalse(item.meanings.isEmpty, "\(item.id) has no meaning")
            for meaning in item.meanings {
                XCTAssertFalse(meaning.translation.isEmpty, "\(item.id) has an empty translation")
                if !meaning.exampleJapanese.isEmpty {
                    XCTAssertFalse(meaning.exampleEnglish.isEmpty, "\(item.id) example has no English")
                    XCTAssertFalse(meaning.exampleRomaji.isEmpty, "\(item.id) example has no romaji")
                }
            }
        }
    }

    func testRelatedWordsAndCategoriesExist() throws {
        let library = try loadLibrary()
        let categoryIDs = Set(library.categories.map(\.id))
        for item in library.items {
            for related in item.relatedIds {
                XCTAssertNotNil(library.item(id: related), "\(item.id) points to missing related word \(related)")
                XCTAssertNotEqual(related, item.id, "\(item.id) is related to itself")
            }
            for category in item.categoryIds {
                XCTAssertTrue(categoryIDs.contains(category), "\(item.id) has unknown category \(category)")
            }
        }
    }

    func testEveryPackIsDefinedAndSold() throws {
        let library = try loadLibrary()
        let config = BundleContentSource().loadMonetization()
        let packIDs = Set(config.packs.map(\.id))
        let soldPacks = Set(config.products.flatMap(\.packIds))
        for item in library.items {
            guard let pack = item.packId, !pack.isEmpty else { continue }
            XCTAssertTrue(packIDs.contains(pack), "\(item.id) uses pack \(pack), missing from monetization.json packs")
            XCTAssertTrue(soldPacks.contains(pack) || soldPacks.contains("*"),
                          "No product unlocks pack \(pack) (\(item.id))")
        }
    }

    /// Sales model: one purchase opens every main-collection word. Specialty packs
    /// are sold on their own and must not be listed on the lifetime product.
    func testOnePurchaseOpensEveryWord() throws {
        let library = try loadLibrary()
        let config = BundleContentSource().loadMonetization()
        let oneTime = config.activeProducts.filter { $0.kind == .oneTime }
        XCTAssertEqual(Set(oneTime.map(\.id)),
                       ["com.benkeicreate.matope.lifetime",
                        "com.benkeicreate.matope.dialect",
                        "com.benkeicreate.matope.kango"])
        let main = try XCTUnwrap(oneTime.first { $0.id == "com.benkeicreate.matope.lifetime" })
        XCTAssertFalse(main.unlocksEverything, "Use the main volumes, not \"*\": specialty packs are sold separately")
        XCTAssertFalse(main.packIds.contains("dialect"))
        XCTAssertFalse(main.packIds.contains("kango"))
        let mainPacks = Set(library.items(in: .main).compactMap(\.packId).filter { !$0.isEmpty })
        XCTAssertTrue(mainPacks.isSubset(of: Set(main.packIds)),
                      "Add these packs to the lifetime product: \(mainPacks.subtracting(main.packIds).sorted())")
        XCTAssertTrue(config.banner.hideForPurchasers, "A purchase must take the ad bar away")
    }

    func testSpecialtyPacksAreBundledAndSoldSeparately() throws {
        let library = try loadLibrary()
        XCTAssertEqual(library.items(in: .dialect).count, 163)
        XCTAssertEqual(library.items(in: .kango).count, 83)
        XCTAssertEqual(library.items(in: .dialect).first?.id, "10001")
        XCTAssertEqual(library.items(in: .dialect).last?.id, "10163")
        XCTAssertEqual(library.items(in: .kango).first?.id, "20001")
        XCTAssertEqual(library.items(in: .kango).last?.id, "20083")
        XCTAssertTrue(library.items(in: .dialect).allSatisfy { $0.region != nil && !($0.region?.isEmpty ?? true) })
        XCTAssertTrue(library.items(in: .kango).allSatisfy { !($0.reading ?? "").isEmpty })
        let config = BundleContentSource().loadMonetization()
        XCTAssertEqual(config.packIDs(forProduct: "com.benkeicreate.matope.dialect"), ["dialect"])
        XCTAssertEqual(config.packIDs(forProduct: "com.benkeicreate.matope.kango"), ["kango"])
    }

    func testFreeWordsAndVideoLimits() {
        let config = BundleContentSource().loadMonetization()
        XCTAssertEqual(config.rewarded.wordsPerVideo, 2)
        XCTAssertEqual(config.rewarded.maxVideosPerDay, 5)
        XCTAssertEqual(config.freeWords.dailyUnlocks, 0)
    }

    func testFirstHundredWordsAreFree() throws {
        let items = try loadLibrary().items
        let free = items.filter { ($0.packId ?? "").isEmpty }
        XCTAssertEqual(free.count, min(100, items.count))
        XCTAssertTrue(items.prefix(100).allSatisfy { ($0.packId ?? "").isEmpty })
    }

    func testColoursAreValidHex() throws {
        let pattern = try NSRegularExpression(pattern: "^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$")
        func isHex(_ value: String) -> Bool {
            pattern.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) != nil
        }
        for item in try loadLibrary().items {
            for colour in [item.backgroundColor, item.primaryTextColor, item.secondaryTextColor] {
                XCTAssertTrue(isHex(colour), "\(item.id) has colour \(colour)")
            }
        }
    }

    /// Fails until every word's artwork is in Resources/Artwork, and lists the missing ones.
    func testEveryWordHasAudioInEveryVoice() throws {
        var missing: [String] = []
        for item in try loadLibrary().items {
            // Specialty packs ship Trencherd only; Barney and Carla fall back to it.
            let voices = item.collection.isSpecialty ? [PronunciationVoice.free] : PronunciationVoice.allCases
            for voice in voices {
                let name = voice.audioName(for: item.audio ?? item.id)
                if AssetLocator.shared.url(for: name, kind: .audio) == nil { missing.append(name) }
            }
        }
        XCTAssertTrue(missing.isEmpty, "Missing audio: \(missing.prefix(20))")
    }

    /// Examples rewritten after recording (docs/RERECORD_EXAMPLES.txt). Until the new
    /// recordings are in, the system voice reads them. Remove each one once recorded.
    static let examplesAwaitingRecording: Set<String> = ["00030_02", "00034_02", "00148_01", "00150_01", "00189_01"]

    func testEveryExampleSentenceHasARecording() throws {
        var missing: [String] = []
        for item in try loadLibrary().items {
            for (index, meaning) in item.meanings.enumerated() where !meaning.exampleJapanese.isEmpty {
                let base = String(format: "%@_%02d", item.id, index + 1)
                if Self.examplesAwaitingRecording.contains(base) { continue }
                let name = PronunciationVoice.free.audioName(for: base)
                if AssetLocator.shared.url(for: name, kind: .audio) == nil { missing.append(name) }
            }
        }
        XCTAssertTrue(missing.isEmpty, "Missing example audio: \(missing.prefix(20))")
    }

    func testEveryArtworkFileExists() throws {
        var missing: [String] = []
        for item in try loadLibrary().items {
            for name in item.artworkNames where AssetLocator.shared.url(for: name, kind: .artwork) == nil {
                missing.append(name)
            }
        }
        XCTAssertTrue(missing.isEmpty,
                      "\(missing.count) artwork files are missing: \(missing.joined(separator: ", "))")
    }
}
