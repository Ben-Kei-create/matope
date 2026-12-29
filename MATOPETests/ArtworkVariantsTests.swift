import XCTest
@testable import MATOPE

/// Words with two illustrations ("_01" and "_01b") show one at random per launch.
final class ArtworkVariantsTests: XCTestCase {
    func testIndexStaysInRangeAndIsStable() {
        for seed: UInt64 in [0, 1, 42, .max] {
            let first = ArtworkVariants.index(for: "01520_01", count: 2, seed: seed)
            XCTAssertTrue((0..<2).contains(first))
            XCTAssertEqual(first, ArtworkVariants.index(for: "01520_01", count: 2, seed: seed))
        }
    }

    func testBothPicturesGetShownAcrossLaunches() {
        let picks = Set((0..<64).map { ArtworkVariants.index(for: "01520_01", count: 2, seed: UInt64($0) &* 0x9E37_79B9_7F4A_7C15) })
        XCTAssertEqual(picks, [0, 1])
    }

    func testWordWithoutAlternatesKeepsItsPicture() {
        XCTAssertEqual(ArtworkVariants.candidates(for: "00001_01"), ["00001_01"])
        XCTAssertEqual(ArtworkVariants.pick("00001_01"), "00001_01")
    }

    func testPickNeverChangesDuringALaunch() throws {
        let library = try BundleContentSource().loadLibrary()
        for item in library.items.prefix(50) {
            XCTAssertEqual(item.primaryArtworkName, item.primaryArtworkName)
        }
    }

    /// Every alternate shown must belong to a picture listed in the data.
    func testPickedPictureIsTheBaseOrAnAlternate() throws {
        for item in try BundleContentSource().loadLibrary().items {
            guard let base = item.baseArtworkName, let shown = item.primaryArtworkName else { continue }
            XCTAssertTrue(ArtworkVariants.candidates(for: base).contains(shown), item.id)
        }
    }
}
