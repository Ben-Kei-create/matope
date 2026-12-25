import Foundation

struct WordCategory: Decodable, Hashable, Identifiable {
    let id: String
    let name: String
    let nameJapanese: String?
    let order: Int

    private enum CodingKeys: String, CodingKey { case id, name, nameJapanese, order, names }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        // `names` holds the name in other app languages ({"es": ..., "pt-BR": ...}).
        let english = try c.decodeIfPresent(String.self, forKey: .name) ?? id
        name = AppLanguage.pick(try c.decodeIfPresent([String: String].self, forKey: .names), fallback: english)
        nameJapanese = try c.decodeIfPresent(String.self, forKey: .nameJapanese)
        order = try c.decodeIfPresent(Int.self, forKey: .order) ?? 0
    }
}
