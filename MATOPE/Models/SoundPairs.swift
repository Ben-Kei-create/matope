import Foundation

/// Two words that differ only by the marks on their first sound, like
/// キラキラ / ギラギラ or コロコロ / ゴロゴロ. Hearing them side by side shows
/// what the marks do.
struct SoundPair: Hashable, Identifiable {
    enum Shift: Hashable {
        /// か→が, さ→ざ, た→だ, は→ば: the ゛ marks.
        case voiced
        /// は→ぱ: the ゜ mark.
        case popped
        /// ば→ぱ: ゛ against ゜.
        case voicedVersusPopped

        var marks: String {
            switch self {
            case .voiced: return "゛"
            case .popped: return "゜"
            case .voicedVersusPopped: return "゛ / ゜"
            }
        }

        /// What the change does, in a sentence.
        var explanation: String {
            switch self {
            case .voiced:
                return String(localized: "The ゛ marks make the sound voiced: heavier, bigger, rougher, and often less pleasant.")
            case .popped:
                return String(localized: "The ゜ mark turns a soft h into a p: lighter, smaller and springier.")
            case .voicedVersusPopped:
                return String(localized: "With ゛ it's heavy and dull; with ゜ it's light and crisp.")
            }
        }
    }

    /// The lighter word (no marks, or ゜ against ゛).
    let light: Onomatopoeia
    /// The word with the marks.
    let marked: Onomatopoeia
    let shift: Shift

    var id: String { "\(light.id)-\(marked.id)" }

    func other(than item: Onomatopoeia) -> Onomatopoeia {
        item.id == light.id ? marked : light
    }
}

enum SoundPairFinder {
    /// Every pair in the list, in the order the lighter word appears.
    static func pairs(in items: [Onomatopoeia]) -> [SoundPair] {
        var byKana: [String: Onomatopoeia] = [:]
        for item in items {
            let key = HapticScore.hiragana(item.japanese)
            if byKana[key] == nil { byKana[key] = item }
        }
        var seen = Set<String>()
        var result: [SoundPair] = []
        for item in items {
            let kana = HapticScore.hiragana(item.japanese)
            for (shift, variant) in variants(of: kana) {
                guard let partner = byKana[variant], partner.id != item.id else { continue }
                // ゛ against ゜: the ゜ word is the lighter one.
                let pair = shift == .voicedVersusPopped
                    ? SoundPair(light: partner, marked: item, shift: shift)
                    : SoundPair(light: item, marked: partner, shift: shift)
                if seen.insert(pair.id).inserted { result.append(pair) }
            }
        }
        return result
    }

    /// The pairs this word belongs to.
    static func pairs(for item: Onomatopoeia, in items: [Onomatopoeia]) -> [SoundPair] {
        pairs(in: items).filter { $0.light.id == item.id || $0.marked.id == item.id }
    }

    private static let voiced: [Character: Character] = [
        "か": "が", "き": "ぎ", "く": "ぐ", "け": "げ", "こ": "ご",
        "さ": "ざ", "し": "じ", "す": "ず", "せ": "ぜ", "そ": "ぞ",
        "た": "だ", "ち": "ぢ", "つ": "づ", "て": "で", "と": "ど",
        "は": "ば", "ひ": "び", "ふ": "ぶ", "へ": "べ", "ほ": "ぼ",
    ]
    private static let popped: [Character: Character] = [
        "は": "ぱ", "ひ": "ぴ", "ふ": "ぷ", "へ": "ぺ", "ほ": "ぽ",
    ]
    private static let voicedToPopped: [Character: Character] = [
        "ば": "ぱ", "び": "ぴ", "ぶ": "ぷ", "べ": "ぺ", "ぼ": "ぽ",
    ]

    /// The marked versions of a word: the first sound changed, and for a
    /// doubled word (キラキラ) the first sound of each half.
    static func variants(of kana: String) -> [(SoundPair.Shift, String)] {
        let chars = Array(kana)
        guard !chars.isEmpty else { return [] }
        let half = chars.count / 2
        let doubled = chars.count >= 4 && chars.count % 2 == 0 && Array(chars[..<half]) == Array(chars[half...])
        let positions = doubled ? [0, half] : [0]

        var result: [(SoundPair.Shift, String)] = []
        let tables: [(SoundPair.Shift, [Character: Character])] = [
            (.voiced, voiced), (.popped, popped), (.voicedVersusPopped, voicedToPopped),
        ]
        for (shift, table) in tables {
            guard let changed = table[chars[0]] else { continue }
            var copy = chars
            for position in positions where copy[position] == chars[0] { copy[position] = changed }
            result.append((shift, String(copy)))
        }
        return result
    }
}
