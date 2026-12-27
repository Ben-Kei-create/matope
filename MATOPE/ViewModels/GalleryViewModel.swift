import Observation
import SwiftUI

@MainActor
@Observable
final class GalleryViewModel {
    enum Arrangement: String, CaseIterable, Identifiable {
        case curated, alphabetical, random
        var id: String { rawValue }
        var title: String {
            switch self {
            case .curated: return String(localized: "Curated")
            case .alphabetical: return String(localized: "A–Z")
            case .random: return String(localized: "Random")
            }
        }
    }

    var query = ""
    var selectedCategoryID: String?
    var arrangement: Arrangement = .curated
    var columns = 2
    private(set) var randomSeed = UInt64.random(in: 1...UInt64.max)

    func reshuffle() {
        randomSeed = UInt64.random(in: 1...UInt64.max)
        arrangement = .random
    }

    func results(from library: ContentLibrary, collection: WordCollection = .main) -> [Onomatopoeia] {
        var items = library.items(in: collection)
        if let category = selectedCategoryID {
            items = items.filter { $0.categoryIds.contains(category) }
        }
        let needle = SearchFolding.fold(query.trimmingCharacters(in: .whitespaces))
        if !needle.isEmpty {
            let tight = needle.replacingOccurrences(of: " ", with: "")
            items = items.filter { $0.searchIndex.contains(needle) || $0.searchIndex.contains(tight) }
        }
        switch arrangement {
        case .curated: return items
        case .alphabetical: return items.sorted { $0.romaji < $1.romaji }
        case .random: return items.shuffled(seed: randomSeed)
        }
    }
}
