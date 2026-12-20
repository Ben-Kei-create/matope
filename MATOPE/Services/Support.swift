import SwiftUI
import UIKit

// MARK: - Colour from hex

extension UIColor {
    /// Accepts "#RRGGBB", "RRGGBB" or "#RRGGBBAA". Falls back to mid grey.
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6 || s.count == 8, let value = UInt64(s, radix: 16) else {
            self.init(white: 0.5, alpha: 1)
            return
        }
        let r, g, b, a: CGFloat
        if s.count == 8 {
            r = CGFloat((value >> 24) & 0xFF) / 255
            g = CGFloat((value >> 16) & 0xFF) / 255
            b = CGFloat((value >> 8) & 0xFF) / 255
            a = CGFloat(value & 0xFF) / 255
        } else {
            r = CGFloat((value >> 16) & 0xFF) / 255
            g = CGFloat((value >> 8) & 0xFF) / 255
            b = CGFloat(value & 0xFF) / 255
            a = 1
        }
        self.init(red: r, green: g, blue: b, alpha: a)
    }

    /// Relative luminance, 0 (black) ... 1 (white).
    var luminance: CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }
}

extension Color {
    init(hex: String) { self.init(uiColor: UIColor(hex: hex)) }
}

extension Onomatopoeia {
    var background: Color { Color(hex: backgroundColor) }
    var primaryText: Color { Color(hex: primaryTextColor) }
    var secondaryText: Color { Color(hex: secondaryTextColor) }
    var accent: Color { Color(hex: style?.accentColor ?? primaryTextColor) }
    var isDarkBackground: Bool { UIColor(hex: backgroundColor).luminance < 0.5 }
    /// Swipe-up hint colour: white by default, black only on white / near-white backgrounds
    /// (where white would disappear).
    var hintColor: Color { UIColor(hex: backgroundColor).luminance > 0.75 ? .black : .white }
}

// MARK: - Deterministic randomness (stable across launches)

enum StableHash {
    /// FNV-1a 64-bit. `String.hashValue` changes every launch, so it can't seed art.
    static func fnv1a(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}

/// SplitMix64. A class so drawing helpers can share one stream.
final class SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }

    func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// 0 ..< 1
    func unit() -> CGFloat { CGFloat(next() >> 11) / CGFloat(1 << 53) }

    func range(_ low: CGFloat, _ high: CGFloat) -> CGFloat { low + (high - low) * unit() }

    func int(_ upperBound: Int) -> Int { upperBound <= 0 ? 0 : Int(next() % UInt64(upperBound)) }

    func chance(_ p: CGFloat) -> Bool { unit() < p }
}

extension Array {
    /// Fisher–Yates shuffle with a stable seed.
    func shuffled(seed: UInt64) -> [Element] {
        var copy = self
        let rng = SeededRandom(seed: seed)
        guard copy.count > 1 else { return copy }
        for i in stride(from: copy.count - 1, to: 0, by: -1) {
            copy.swapAt(i, rng.int(i + 1))
        }
        return copy
    }
}
