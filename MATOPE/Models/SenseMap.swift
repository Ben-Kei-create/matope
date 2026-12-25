import CoreGraphics
import Foundation

/// Where each word sits on the Sense Map.
///
/// The main field has two axes: soft (left) to hard (right), and sound (top)
/// to manner (bottom). Below it is a band for feelings and anything the axes
/// don't fit (気持ち・その他). Positions come from Resources/Data/sensemap.json,
/// made by WordBank/tools/build_sensemap.py for all 2,500 words, so a volume
/// merged later already has its place.
struct SenseMap {
    enum Zone: String {
        case field = "f"
        case other = "o"
    }

    struct Point: Hashable {
        let id: String
        /// 0 = soft, 1 = hard.
        let x: Double
        /// 0 = top of its zone, 1 = bottom. In the field: 0 = sound, 1 = manner.
        let y: Double
        let zone: Zone
    }

    private(set) var points: [String: Point]

    init(points: [String: Point]) {
        self.points = points
    }

    static let empty = SenseMap(points: [:])

    /// Reads sensemap.json. A missing or broken file gives an empty map, and
    /// every word then lands in the band (see `point(for:)`).
    static func load(locator: AssetLocator = .shared) -> SenseMap {
        guard let url = locator.url(for: "sensemap", kind: .data),
              let data = try? Data(contentsOf: url) else { return .empty }
        return decode(data) ?? .empty
    }

    static func decode(_ data: Data) -> SenseMap? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = object["points"] as? [String: [Any]] else { return nil }
        var points: [String: Point] = [:]
        for (id, values) in raw {
            guard values.count >= 2,
                  let x = (values[0] as? NSNumber)?.doubleValue,
                  let y = (values[1] as? NSNumber)?.doubleValue else { continue }
            let zone = (values.count > 2 ? values[2] as? String : nil).flatMap(Zone.init(rawValue:)) ?? .field
            points[id] = Point(id: id, x: clamp(x), y: clamp(y), zone: zone)
        }
        return SenseMap(points: points)
    }

    /// The word's place, or a steady spot in the band for a word the file doesn't list.
    func point(for id: String) -> Point {
        if let point = points[id] { return point }
        return Point(id: id, x: Self.stableUnit(id, salt: 1), y: Self.stableUnit(id, salt: 2), zone: .other)
    }

    /// IDs on the map that aren't in this version of the app (words still to come).
    func upcomingIDs(excluding present: Set<String>) -> [String] {
        points.keys.filter { !present.contains($0) }.sorted()
    }

    private static func clamp(_ value: Double) -> Double { min(max(value, 0), 1) }

    /// A number in 0…1 that is always the same for the same ID (FNV-1a).
    static func stableUnit(_ id: String, salt: UInt64) -> Double {
        var hash: UInt64 = 0xcbf29ce484222325 ^ salt
        for byte in id.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return Double(hash % 10_000) / 10_000
    }
}

/// Turns map points into screen positions for a canvas of a given size.
struct SenseMapLayout {
    let size: CGSize
    /// Share of the height used by the main field; the rest is the band.
    static let fieldShare: CGFloat = 0.76
    static let gap: CGFloat = 26
    let inset: CGFloat = 22

    var fieldRect: CGRect {
        let height = (size.height - Self.gap) * Self.fieldShare
        return CGRect(x: inset, y: inset, width: size.width - inset * 2, height: height - inset)
    }

    var bandRect: CGRect {
        let top = fieldRect.maxY + Self.gap
        return CGRect(x: inset, y: top, width: size.width - inset * 2, height: size.height - top - inset)
    }

    func position(of point: SenseMap.Point) -> CGPoint {
        let rect = point.zone == .field ? fieldRect : bandRect
        return CGPoint(x: rect.minX + rect.width * point.x, y: rect.minY + rect.height * point.y)
    }
}
