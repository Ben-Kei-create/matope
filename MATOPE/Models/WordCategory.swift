import Foundation

struct WordCategory: Decodable, Hashable, Identifiable {
    let id: String
    let name: String
    let nameJapanese: String?
    let order: Int

    private enum CodingKeys: String, CodingKey { case id, name, nameJapanese, order }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? id
        nameJapanese = try c.decodeIfPresent(String.self, forKey: .nameJapanese)
        order = try c.decodeIfPresent(Int.self, forKey: .order) ?? 0
    }
}
