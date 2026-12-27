import XCTest
@testable import MATOPE

/// Ambient Home background: flow modes, sampling, and no immediate repeats.
@MainActor
final class AmbientBackgroundTests: XCTestCase {
    func testFiveFlowModesAreDefined() {
        XCTAssertEqual(AmbientFlowMode.allCases.count, 5)
        XCTAssertEqual(Set(AmbientFlowMode.allCases.map(\.rawValue)), [
            "horizontalDrift", "diagonalCascade", "verticalFloat", "crossedStreams", "orbitSway"
        ])
    }

    func testPickModeAvoidsImmediateRepeat() {
        for previous in AmbientFlowMode.allCases {
            for _ in 0..<40 {
                XCTAssertNotEqual(AmbientOnomatopoeiaSession.pickMode(avoiding: previous), previous)
            }
        }
    }

    func testReshuffleChangesGenerationAndAvoidsRepeatingTheMode() throws {
        let words = try BundleContentSource().loadLibrary().items
        XCTAssertFalse(words.isEmpty)

        let session = AmbientOnomatopoeiaSession()
        session.reshuffle(words: words)
        XCTAssertEqual(session.generation, 1)
        XCTAssertFalse(session.glyphs.isEmpty)

        var previous = session.mode
        for step in 2...12 {
            session.reshuffle(words: words)
            XCTAssertEqual(session.generation, step)
            XCTAssertNotEqual(session.mode, previous)
            previous = session.mode
        }
    }

    func testGlyphsComeFromTheLoadedWordList() throws {
        let words = try BundleContentSource().loadLibrary().items
        let japanese = Set(words.map(\.japanese))
        let romaji = Set(words.map { $0.romaji.lowercased() })

        let glyphs = AmbientOnomatopoeiaSession.makeGlyphs(words: words, mode: .horizontalDrift)
        XCTAssertGreaterThanOrEqual(glyphs.count, 18)
        XCTAssertLessThanOrEqual(glyphs.count, 30)

        for glyph in glyphs {
            XCTAssertTrue(japanese.contains(glyph.text) || romaji.contains(glyph.text), glyph.text)
            XCTAssertFalse(glyph.fontName.isEmpty)
            XCTAssertGreaterThan(glyph.size, 8)
        }
        XCTAssertTrue(glyphs.contains { japanese.contains($0.text) })
    }

    func testOpacityStaysWithinTheTastefulRange() {
        for luminance: CGFloat in [0.05, 0.3, 0.5, 0.7, 0.95] {
            for weight: CGFloat in [0.62, 0.8, 1.0] {
                let opacity = AmbientFlow.opacity(luminance: luminance, weight: weight)
                XCTAssertGreaterThanOrEqual(opacity, 0.04)
                XCTAssertLessThanOrEqual(opacity, 0.11)
            }
        }
    }

    func testEmptyWordListYieldsNoGlyphs() {
        XCTAssertTrue(AmbientOnomatopoeiaSession.makeGlyphs(words: [], mode: .orbitSway).isEmpty)
    }
}
