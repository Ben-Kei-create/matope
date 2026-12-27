import Foundation

/// Where word data comes from. The bundle today; a download service later.
protocol ContentSource {
    func loadLibrary() throws -> ContentLibrary
    func loadMonetization() -> MonetizationConfig
}

enum ContentError: LocalizedError {
    case missingFile(String)

    var errorDescription: String? {
        switch self {
        case .missingFile(let name): return String(localized: "Missing data file: \(name).json")
        }
    }
}

/// Reads Resources/Data/*.json.
struct BundleContentSource: ContentSource {
    var locator: AssetLocator = .shared

    func loadLibrary() throws -> ContentLibrary {
        let decoder = JSONDecoder()

        guard let wordsURL = locator.url(for: "onomatopoeia", kind: .data) else {
            throw ContentError.missingFile("onomatopoeia")
        }
        let wordsData = try Data(contentsOf: wordsURL)
        var words: [Onomatopoeia]
        let label: String?
        // Either { "dataset": "...", "items": [...] } or a bare array.
        if let file = try? decoder.decode(WordsFile.self, from: wordsData) {
            words = file.items
            label = file.dataset
        } else {
            words = try decoder.decode([Onomatopoeia].self, from: wordsData)
            label = nil
        }
        // Specialty packs sit beside the main collection; missing files are ignored
        // so older builds without the packs still open.
        for pack in ["dialect", "kango"] {
            words += loadPackItems(named: pack, decoder: decoder)
        }

        var categories: [WordCategory] = []
        if let url = locator.url(for: "categories", kind: .data) {
            let data = try Data(contentsOf: url)
            if let file = try? decoder.decode(CategoriesFile.self, from: data) {
                categories = file.categories
            } else {
                categories = try decoder.decode([WordCategory].self, from: data)
            }
        }
        return ContentLibrary(items: words, categories: categories, datasetLabel: label)
    }

    func loadMonetization() -> MonetizationConfig {
        guard let url = locator.url(for: "monetization", kind: .data),
              let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(MonetizationConfig.self, from: data) else {
            return .fallback
        }
        return config
    }

    private func loadPackItems(named name: String, decoder: JSONDecoder) -> [Onomatopoeia] {
        guard let url = locator.url(for: name, kind: .data),
              let data = try? Data(contentsOf: url) else { return [] }
        if let file = try? decoder.decode(WordsFile.self, from: data) { return file.items }
        return (try? decoder.decode([Onomatopoeia].self, from: data)) ?? []
    }

    private struct WordsFile: Decodable {
        let dataset: String?
        let items: [Onomatopoeia]
    }

    private struct CategoriesFile: Decodable {
        let categories: [WordCategory]
    }
}
