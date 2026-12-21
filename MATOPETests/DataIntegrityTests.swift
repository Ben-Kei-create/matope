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
        let url = try XCTUnwrap(AssetLocator.shared.url(for: "onomatopoeia", kind: .data))
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        if let file = object as? [String: Any], let items = file["items"] as? [[String: Any]] { return items }
        return try XCTUnwrap(object as? [[String: Any]])
    }

    func testLibraryLoadsWithoutDroppingWords() throws {
        let library = try loadLibrary()
        XCTAssertFalse(library.items.isEmpty)
        // ContentLibrary drops duplicate IDs silently; the file itself must have none.
        XCTAssertEqual(try rawItems().count, library.items.count, "onomatopoeia.json has duplicate IDs")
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
