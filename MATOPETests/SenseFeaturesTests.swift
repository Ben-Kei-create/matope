import XCTest
@testable import MATOPE

/// The Sense Map data, the word vibrations and the sound pairs.
@MainActor
final class SenseFeaturesTests: XCTestCase {
    private func word(_ id: String, _ japanese: String) throws -> Onomatopoeia {
        let json: [String: Any] = ["id": id, "japanese": japanese, "romaji": "X",
                                   "meanings": [["translation": "Test"]]]
        return try JSONDecoder().decode(Onomatopoeia.self, from: JSONSerialization.data(withJSONObject: json))
    }

    // MARK: Sense Map

    func testEveryBundledWordHasAPlaceOnTheMap() throws {
        let library = try BundleContentSource().loadLibrary()
        let map = SenseMap.load()
        XCTAssertFalse(map.points.isEmpty, "sensemap.json is missing; run WordBank/tools/build_sensemap.py")
        for item in library.items(in: .main) {
            XCTAssertNotNil(map.points[item.id], "\(item.id) \(item.japanese) has no place on the Sense Map")
        }
    }

    func testMapCoversTheWholeWordBank() {
        // 2,500 words: the app's words plus every WordBank volume.
        XCTAssertGreaterThanOrEqual(SenseMap.load().points.count, 2500)
    }

    func testPointsStayInsideTheMap() {
        for point in SenseMap.load().points.values {
            XCTAssertTrue((0...1).contains(point.x) && (0...1).contains(point.y), point.id)
        }
    }

    func testUnknownWordsLandSteadilyInTheBand() {
        let map = SenseMap.empty
        let first = map.point(for: "09999")
        XCTAssertEqual(first.zone, .other)
        XCTAssertEqual(first, map.point(for: "09999"))
    }

    func testDecodeReadsZones() throws {
        let data = Data(#"{"version":1,"points":{"00001":[0.2,0.8,"f"],"00002":[0.5,0.5,"o"],"00003":[2,-1]}}"#.utf8)
        let map = try XCTUnwrap(SenseMap.decode(data))
        XCTAssertEqual(map.points["00001"]?.zone, .field)
        XCTAssertEqual(map.points["00002"]?.zone, .other)
        XCTAssertEqual(map.points["00003"]?.x, 1)   // clamped
        XCTAssertEqual(map.points["00003"]?.y, 0)
    }

    // MARK: Vibrations

    func testEveryWordHasAVibration() throws {
        for item in try BundleContentSource().loadLibrary().items {
            let notes = HapticScore.notes(for: item)
            XCTAssertFalse(notes.isEmpty, "\(item.japanese) has no vibration")
            for note in notes {
                XCTAssertLessThan(note.time, HapticScore.maxLength + 0.001, item.japanese)
                XCTAssertTrue((0...1).contains(note.intensity) && (0...1).contains(note.sharpness), item.japanese)
            }
            XCTAssertNoThrow(try HapticScore.pattern(from: notes), item.japanese)
        }
    }

    func testDokiDokiIsAHeartbeat() {
        let notes = HapticScore.notes(forJapanese: "ドキドキ")
        XCTAssertEqual(notes.count, 6)                  // three lub-dubs
        XCTAssertTrue(notes.allSatisfy(\.isTap))
    }

    func testVoicedWordsFeelHeavierThanPlainOnes() {
        func strongest(_ text: String) -> Float { HapticScore.notes(forJapanese: text).map(\.intensity).max() ?? 0 }
        func sharpest(_ text: String) -> Float { HapticScore.notes(forJapanese: text).map(\.sharpness).max() ?? 0 }
        XCTAssertGreaterThan(strongest("ガラガラ"), strongest("カラカラ"))
        XCTAssertGreaterThan(sharpest("カラカラ"), sharpest("ガラガラ"))
    }

    func testDifferentWordsFeelDifferent() {
        XCTAssertNotEqual(HapticScore.notes(forJapanese: "サラサラ"), HapticScore.notes(forJapanese: "ザラザラ"))
        XCTAssertNotEqual(HapticScore.notes(forJapanese: "ぽかん"), HapticScore.notes(forJapanese: "ぽかっ"))
    }

    // MARK: Sound pairs

    func testFindsDakutenPairs() throws {
        let items = try [word("1", "キラキラ"), word("2", "ギラギラ"), word("3", "コロコロ"), word("4", "ゴロゴロ"),
                         word("5", "ふわふわ"), word("6", "ハラハラ"), word("7", "バラバラ"), word("8", "パラパラ")]
        let pairs = SoundPairFinder.pairs(in: items)
        let names = Set(pairs.map { "\($0.light.japanese)/\($0.marked.japanese)" })
        XCTAssertTrue(names.contains("キラキラ/ギラギラ"))
        XCTAssertTrue(names.contains("コロコロ/ゴロゴロ"))
        XCTAssertTrue(names.contains("ハラハラ/バラバラ"))
        XCTAssertTrue(names.contains("ハラハラ/パラパラ"))
        XCTAssertTrue(names.contains("パラパラ/バラバラ"), "゜ is the lighter side of ゛ / ゜")
        XCTAssertEqual(pairs.count, 5)
    }

    func testHiraganaAndKatakanaPairUp() throws {
        let pairs = SoundPairFinder.pairs(in: try [word("1", "クンクン"), word("2", "ぐんぐん")])
        XCTAssertEqual(pairs.count, 1)
        XCTAssertEqual(pairs.first?.shift, .voiced)
    }

    func testBundledWordsHavePairs() throws {
        let items = try BundleContentSource().loadLibrary().items
        XCTAssertFalse(SoundPairFinder.pairs(in: items).isEmpty)
    }
}
