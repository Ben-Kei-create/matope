import Foundation

/// Everything the app shows, in data (curated) order.
struct ContentLibrary {
    let items: [Onomatopoeia]
    let categories: [WordCategory]
    /// Free-form label from the data file, e.g. "sample".
    let datasetLabel: String?
    private let indexByID: [String: Int]
    private let categoryByID: [String: WordCategory]

    init(items: [Onomatopoeia], categories: [WordCategory], datasetLabel: String?) {
        // Drop duplicate IDs defensively; the first one wins.
        var seen = Set<String>()
        let unique = items.filter { seen.insert($0.id).inserted }
        self.items = unique
        self.categories = categories.sorted { $0.order < $1.order }
        self.datasetLabel = datasetLabel
        var index: [String: Int] = [:]
        for (i, item) in unique.enumerated() { index[item.id] = i }
        self.indexByID = index
        self.categoryByID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    static let empty = ContentLibrary(items: [], categories: [], datasetLabel: nil)

    func item(id: String) -> Onomatopoeia? {
        indexByID[id].map { items[$0] }
    }

    func items(in collection: WordCollection) -> [Onomatopoeia] {
        items.filter { $0.collection == collection }
    }

    func category(id: String) -> WordCategory? { categoryByID[id] }

    var isSample: Bool { datasetLabel?.lowercased() == "sample" }
}

/// How the viewer orders the words.
enum DisplayOrder: String, CaseIterable, Identifiable {
    case curated
    case byID
    case shuffled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .curated: return String(localized: "Curated")
        case .byID: return String(localized: "Catalogue No.")
        case .shuffled: return String(localized: "Shuffle")
        }
    }
}

enum SpeechSpeed: String, CaseIterable, Identifiable {
    case slow
    case natural

    var id: String { rawValue }
    var title: String { self == .slow ? String(localized: "Slow") : String(localized: "Natural") }
}

/// The recorded voices. Each word has one file per voice, named
/// `<id>_<voice>.m4a` (e.g. `00001_barney.m4a`) in Resources/Audio/<voice>/.
/// The voice is part of the file name because Xcode copies resources into the
/// app flat, so three files called `00001.m4a` would collide.
enum PronunciationVoice: String, CaseIterable, Identifiable {
    case trencherd
    case barney
    case carla

    /// Everyone gets this voice; the others come with any purchase.
    static let free: PronunciationVoice = .trencherd

    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    var isFree: Bool { self == Self.free }

    func audioName(for wordID: String) -> String { "\(wordID)_\(rawValue)" }
}
