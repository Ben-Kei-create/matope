import Foundation

/// The language meanings, explanations and example translations are shown in.
/// The Japanese word and the Japanese example never change.
///
/// Chosen from the iPhone's languages the first time, changeable in Settings.
/// This is separate from the language of the app's own buttons and labels,
/// which simply follows the iPhone (Settings › MATOPE › Language).
///
/// To add a language: translate WordBank/i18n/<code>/, run
/// `python3 WordBank/tools/i18n.py build` (it writes meanings.<code>.json),
/// then add a case here.
enum MeaningLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case spanish = "es"
    case portugueseBrazil = "pt-BR"
    case chineseTraditional = "zh-Hant"
    case french = "fr"

    var id: String { rawValue }

    /// Shown in the language itself, so anyone can find their own.
    var nativeName: String {
        switch self {
        case .english: return "English"
        case .spanish: return "Español"
        case .portugueseBrazil: return "Português (Brasil)"
        case .chineseTraditional: return "繁體中文"
        case .french: return "Français"
        }
    }

    /// Data file with this language's meanings (nil for English, which is built in).
    var dataFileName: String? {
        self == .english ? nil : "meanings.\(rawValue)"
    }

    /// The first of the iPhone's preferred languages that has meanings, or English.
    /// Any Portuguese gets Brazilian Portuguese, the only Portuguese for now.
    /// Chinese gets Traditional Chinese when it is written in Traditional characters
    /// (zh-Hant, or Taiwan, Hong Kong, Macau); Simplified Chinese gets English for now.
    static func fromDevice(_ preferred: [String] = Locale.preferredLanguages) -> MeaningLanguage {
        for identifier in preferred {
            let language = Locale(identifier: identifier).language
            let code = language.languageCode?.identifier ?? String(identifier.prefix(2))
            switch code.lowercased() {
            case "en": return .english
            case "es": return .spanish
            case "pt": return .portugueseBrazil
            case "fr": return .french
            case "zh":
                let parts = identifier.replacingOccurrences(of: "_", with: "-").split(separator: "-").map(String.init)
                let script = language.script?.identifier ?? parts.first { $0.count == 4 }
                let region = language.region?.identifier ?? parts.first { $0.count == 2 && $0 == $0.uppercased() }
                if script == "Hant" || (script == nil && ["TW", "HK", "MO"].contains(region ?? "")) {
                    return .chineseTraditional
                }
                continue
            default: continue
            }
        }
        return .english
    }
}

/// Translated meanings for one language, read from Resources/Data/meanings.<code>.json.
struct MeaningTranslations {
    struct Entry: Decodable {
        struct Text: Decodable {
            var translation: String
            var description: String
            var example: String
        }
        var meanings: [Text]
        var region: String?
        var phrase: String?
    }

    private struct File: Decodable {
        let language: String?
        let items: [String: Entry]
    }

    let language: MeaningLanguage
    private let entries: [String: Entry]

    static let none = MeaningTranslations(language: .english, entries: [:])

    private init(language: MeaningLanguage, entries: [String: Entry]) {
        self.language = language
        self.entries = entries
    }

    /// Empty (English stays) when the language is English or its file is missing.
    static func load(_ language: MeaningLanguage, locator: AssetLocator = .shared) -> MeaningTranslations {
        guard let name = language.dataFileName,
              let url = locator.url(for: name, kind: .data),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else {
            return MeaningTranslations(language: language, entries: [:])
        }
        return MeaningTranslations(language: language, entries: file.items)
    }

    /// The word with its meanings in this language. A word (or a meaning) without
    /// a translation keeps its English. The English stays searchable either way.
    func apply(to item: Onomatopoeia) -> Onomatopoeia {
        guard let entry = entries[item.id] else { return item }
        var copy = item
        copy.extraSearchText = item.meaningSearchText
        copy.meanings = item.meanings.enumerated().map { index, meaning in
            guard entry.meanings.indices.contains(index) else { return meaning }
            let text = entry.meanings[index]
            var localized = meaning
            if !text.translation.isEmpty { localized.translation = text.translation }
            if !text.description.isEmpty { localized.description = text.description }
            if !text.example.isEmpty { localized.exampleEnglish = text.example }
            return localized
        }
        if let region = entry.region, !region.isEmpty { copy.localizedRegion = region }
        if let phrase = entry.phrase, !phrase.isEmpty { copy.localizedPhrase = phrase }
        return copy
    }

    func apply(to library: ContentLibrary) -> ContentLibrary {
        guard !entries.isEmpty else { return library }
        return ContentLibrary(items: library.items.map(apply(to:)),
                              categories: library.categories,
                              datasetLabel: library.datasetLabel)
    }
}
