import Foundation

/// The three rooms of the catalogue: the main collection, then the two
/// specialist packs sold on their own.
enum WordCollection: String, CaseIterable, Identifiable, Hashable {
    case main
    case dialect
    case kango

    var id: String { rawValue }

    /// Packs that unlock this room. Main-collection words use vol2…vol25
    /// (or no packId when they are free); specialty packs use their own id.
    var specialtyPackID: String? {
        self == .main ? nil : rawValue
    }

    var isSpecialty: Bool { specialtyPackID != nil }

    /// How many words of a locked specialty pack can be opened as samples.
    static let previewCount = 5

    var title: String {
        switch self {
        case .main: return String(localized: "Main")
        case .dialect: return String(localized: "Dialects")
        case .kango: return String(localized: "Kango")
        }
    }

    var japaneseTitle: String {
        switch self {
        case .main: return "本編"
        case .dialect: return "方言"
        case .kango: return "漢語"
        }
    }

    var subtitle: String {
        switch self {
        case .main: return String(localized: "The main collection")
        case .dialect: return String(localized: "163 dialect words")
        case .kango: return String(localized: "83 kango words")
        }
    }

    /// Words whose IDs fall in this room. Main is everything below 10000.
    func contains(_ item: Onomatopoeia) -> Bool {
        Self.collection(for: item) == self
    }

    static func collection(for item: Onomatopoeia) -> WordCollection {
        if item.packId == WordCollection.dialect.rawValue || (item.id.count == 5 && item.id >= "10000" && item.id < "20000") {
            return .dialect
        }
        if item.packId == WordCollection.kango.rawValue || (item.id.count == 5 && item.id >= "20000" && item.id < "30000") {
            return .kango
        }
        return .main
    }
}

/// A short bilingual note from the pack data (`region` or `phrase`).
struct LocalizedNote: Decodable, Hashable {
    var ja: String
    var en: String

    private enum CodingKeys: String, CodingKey { case ja, en }

    init(ja: String = "", en: String = "") {
        self.ja = ja
        self.en = en
    }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(), let text = try? single.decode(String.self) {
            ja = text
            en = text
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ja = try c.decodeIfPresent(String.self, forKey: .ja) ?? ""
        en = try c.decodeIfPresent(String.self, forKey: .en) ?? ""
    }

    var isEmpty: Bool { ja.isEmpty && en.isEmpty }
}
