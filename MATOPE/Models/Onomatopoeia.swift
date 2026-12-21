import Foundation

/// One meaning of an onomatopoeia. A single word can carry several
/// (e.g. ゴロゴロ = thunder / rolling / lazing around).
struct Meaning: Decodable, Hashable {
    var translation: String
    var description: String
    var exampleJapanese: String
    /// Reading of the example for learners who can't read kanji yet.
    var exampleRomaji: String
    var exampleEnglish: String
    /// Optional artwork dedicated to this meaning (e.g. "00003_02").
    var artwork: String?

    private enum CodingKeys: String, CodingKey {
        case translation, description, exampleJapanese, exampleRomaji, exampleEnglish, artwork
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        translation = try c.decodeIfPresent(String.self, forKey: .translation) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        exampleJapanese = try c.decodeIfPresent(String.self, forKey: .exampleJapanese) ?? ""
        exampleRomaji = try c.decodeIfPresent(String.self, forKey: .exampleRomaji) ?? ""
        exampleEnglish = try c.decodeIfPresent(String.self, forKey: .exampleEnglish) ?? ""
        artwork = try c.decodeIfPresent(String.self, forKey: .artwork)
    }
}

/// Typeface family used to draw the Japanese word.
enum JapaneseTypeface: String, Hashable {
    case gothic   // Zen Kaku Gothic New Black — bold, graphic
    case mincho   // Zen Old Mincho Black — literary, calm
    case rounded  // Zen Maru Gothic Black — soft, playful
}

/// How the page arranges artwork and type.
enum PageLayout: String, Hashable {
    case center   // artwork, then word, centred
    case left     // editorial, text flush left
    case overlap  // word overlaps the bottom edge of the artwork
    case low      // artwork high, word placed low on the page
}

/// Per-word art direction. Every field is optional, so new words work
/// without it and a word's look can be tuned from JSON alone.
struct ArtDirection: Decodable, Hashable {
    var typeface: JapaneseTypeface?
    var layout: PageLayout?
    /// Accent colour for the word (used by artwork prompts), "#RRGGBB".
    var accentColor: String?
    /// Extra letter spacing for the Japanese word, in points.
    var tracking: Double?

    private enum CodingKeys: String, CodingKey {
        case typeface, layout, accentColor, tracking
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        typeface = (try c.decodeIfPresent(String.self, forKey: .typeface)).flatMap(JapaneseTypeface.init(rawValue:))
        layout = (try c.decodeIfPresent(String.self, forKey: .layout)).flatMap(PageLayout.init(rawValue:))
        accentColor = try c.decodeIfPresent(String.self, forKey: .accentColor)
        tracking = try c.decodeIfPresent(Double.self, forKey: .tracking)
    }
}

struct Onomatopoeia: Decodable, Hashable, Identifiable {
    /// 5-digit zero-padded string, starting at "00001". Independent of display order.
    let id: String
    let japanese: String
    let romaji: String
    /// Optional reading for speech synthesis (defaults to `japanese`).
    let reading: String?
    let categoryIds: [String]
    let meanings: [Meaning]
    /// Main artwork file name without extension, e.g. "00001_01".
    let artwork: String?
    /// Additional artworks for the same word.
    let artworks: [String]
    /// Audio file name without extension, e.g. "00001".
    let audio: String?
    let backgroundColor: String
    let primaryTextColor: String
    let secondaryTextColor: String
    let relatedIds: [String]
    /// nil = free. Otherwise the pack that unlocks this word (see monetization.json).
    let packId: String?
    let style: ArtDirection?

    private enum CodingKeys: String, CodingKey {
        case id, japanese, romaji, reading, categoryIds, meanings, artwork, artworks, audio
        case backgroundColor, primaryTextColor, secondaryTextColor, relatedIds, packId, style
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        japanese = try c.decode(String.self, forKey: .japanese)
        romaji = try c.decodeIfPresent(String.self, forKey: .romaji) ?? ""
        reading = try c.decodeIfPresent(String.self, forKey: .reading)
        categoryIds = try c.decodeIfPresent([String].self, forKey: .categoryIds) ?? []
        meanings = try c.decodeIfPresent([Meaning].self, forKey: .meanings) ?? []
        artwork = try c.decodeIfPresent(String.self, forKey: .artwork)
        artworks = try c.decodeIfPresent([String].self, forKey: .artworks) ?? []
        audio = try c.decodeIfPresent(String.self, forKey: .audio)
        backgroundColor = try c.decodeIfPresent(String.self, forKey: .backgroundColor) ?? "#1A1A1A"
        primaryTextColor = try c.decodeIfPresent(String.self, forKey: .primaryTextColor) ?? "#FFFFFF"
        secondaryTextColor = try c.decodeIfPresent(String.self, forKey: .secondaryTextColor) ?? "#BBBBBB"
        relatedIds = try c.decodeIfPresent([String].self, forKey: .relatedIds) ?? []
        packId = try c.decodeIfPresent(String.self, forKey: .packId)
        style = try c.decodeIfPresent(ArtDirection.self, forKey: .style)
    }

    /// Artwork names in priority order, without duplicates.
    var artworkNames: [String] {
        var seen = Set<String>()
        let all = [artwork].compactMap { $0 } + artworks + meanings.compactMap(\.artwork)
        return all.filter { seen.insert($0).inserted }
    }

    var primaryArtworkName: String? { artworkNames.first }

    var primaryTranslation: String { meanings.first?.translation ?? "" }

    var typeface: JapaneseTypeface { style?.typeface ?? .gothic }
    var layout: PageLayout { style?.layout ?? .center }

    /// Lower-cased text used by gallery search (Japanese, romaji, English).
    var searchIndex: String {
        let english = meanings.map { "\($0.translation) \($0.description)" }.joined(separator: " ")
        let romajiTight = romaji.replacingOccurrences(of: " ", with: "")
        return [japanese, reading ?? "", romaji, romajiTight, english]
            .joined(separator: " ")
            .lowercased()
    }
}
