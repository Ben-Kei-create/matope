import XCTest
@testable import MATOPE

/// Spanish / Portuguese meanings (Resources/Data/meanings.<code>.json, built by
/// WordBank/tools/i18n.py) and how the meaning language is picked.
@MainActor
final class MeaningLanguageTests: XCTestCase {
    func testLanguageComesFromTheIPhone() {
        XCTAssertEqual(MeaningLanguage.fromDevice(["es-MX"]), .spanish)
        XCTAssertEqual(MeaningLanguage.fromDevice(["es-ES", "en-US"]), .spanish)
        XCTAssertEqual(MeaningLanguage.fromDevice(["pt-BR"]), .portugueseBrazil)
        XCTAssertEqual(MeaningLanguage.fromDevice(["pt-PT"]), .portugueseBrazil)
        XCTAssertEqual(MeaningLanguage.fromDevice(["ja-JP", "es-US"]), .spanish)
        XCTAssertEqual(MeaningLanguage.fromDevice(["ja-JP", "fr-FR"]), .english)
        XCTAssertEqual(MeaningLanguage.fromDevice(["en-GB", "pt-BR"]), .english)
        XCTAssertEqual(MeaningLanguage.fromDevice(["fr-FR"]), .french)
        XCTAssertEqual(MeaningLanguage.fromDevice(["fr-CA"]), .french)
        XCTAssertEqual(MeaningLanguage.fromDevice(["zh-Hant-TW"]), .chineseTraditional)
        XCTAssertEqual(MeaningLanguage.fromDevice(["zh-Hant-HK"]), .chineseTraditional)
        XCTAssertEqual(MeaningLanguage.fromDevice(["zh-TW"]), .chineseTraditional)
        XCTAssertEqual(MeaningLanguage.fromDevice(["zh-Hans-CN"]), .english)
        XCTAssertEqual(MeaningLanguage.fromDevice(["zh-Hans-CN", "fr-FR"]), .french)
    }

    func testEveryWordHasEveryMeaningTranslated() throws {
        let library = try BundleContentSource().loadLibrary()
        for language in MeaningLanguage.allCases where language != .english {
            let translated = MeaningTranslations.load(language).apply(to: library)
            var untranslated: [String] = []
            for (english, shown) in zip(library.items, translated.items) {
                for (a, b) in zip(english.meanings, shown.meanings)
                where a.translation == b.translation && a.description == b.description {
                    untranslated.append(english.id)
                }
            }
            XCTAssertTrue(untranslated.isEmpty,
                          "\(language.rawValue): \(untranslated.count) meanings still in English, e.g. \(untranslated.prefix(5))")
        }
    }

    func testJapaneseNeverChanges() throws {
        let library = try BundleContentSource().loadLibrary()
        let spanish = MeaningTranslations.load(.spanish).apply(to: library)
        for (english, shown) in zip(library.items, spanish.items) {
            XCTAssertEqual(english.japanese, shown.japanese)
            XCTAssertEqual(english.meanings.map(\.exampleJapanese), shown.meanings.map(\.exampleJapanese))
            XCTAssertEqual(english.meanings.map(\.exampleRomaji), shown.meanings.map(\.exampleRomaji))
        }
    }

    func testEnglishStaysSearchable() throws {
        let library = try BundleContentSource().loadLibrary()
        let spanish = MeaningTranslations.load(.spanish).apply(to: library)
        let kira = try XCTUnwrap(spanish.item(id: "00001"))
        XCTAssertTrue(kira.searchIndex.contains("sparkling"))
        XCTAssertTrue(kira.searchIndex.contains(SearchFolding.fold(kira.primaryTranslation)))
    }

    func testSearchKeepsDakuten() {
        XCTAssertEqual(SearchFolding.fold("ギラギラ"), "ギラギラ")
        XCTAssertEqual(SearchFolding.fold("Cálido"), "calido")
    }
}
