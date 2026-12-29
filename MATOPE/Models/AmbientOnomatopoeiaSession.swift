import CoreGraphics
import Foundation

/// Distinct slow ambient flow patterns for the Home background.
enum AmbientFlowMode: String, CaseIterable, Equatable {
    /// Alternating slow left/right typographic marquee bands.
    case horizontalDrift
    /// Gentle diagonal drift across the canvas.
    case diagonalCascade
    /// Soft upward/downward floating words with a light sway.
    case verticalFloat
    /// Slow opposing diagonal streams with depth parallax.
    case crossedStreams
    /// Words easing along wide elliptical paths.
    case orbitSway

    var bandCount: Int {
        switch self {
        case .horizontalDrift: return 6
        case .diagonalCascade: return 5
        case .verticalFloat: return 5
        case .crossedStreams: return 6
        case .orbitSway: return 4
        }
    }
}

/// One sampled onomatopoeia drawn in the ambient field.
struct AmbientGlyph: Equatable, Identifiable {
    let id: Int
    let text: String
    let fontName: String
    let size: CGFloat
    /// 0.55 ... 1, multiplied by the luminance-aware base opacity at draw time.
    let weight: CGFloat
    let blur: CGFloat
    let band: Int
    /// Position along the glyph's loop, 0 ..< 1.
    let phase: CGFloat
    /// Loops per second. Kept very small so the field feels like weather, not UI.
    let speed: CGFloat
    let swayAmplitude: CGFloat
    let swaySpeed: CGFloat
    let rotation: CGFloat
    /// 0 = far / soft, 1 = nearer / slightly clearer.
    let depth: CGFloat
    let stream: Int
}

/// Holds the current Home ambient pattern. Reshuffled on each open so the
/// flow feels fresh, without touching the per-word background colours.
@MainActor
@Observable
final class AmbientOnomatopoeiaSession {
    private(set) var mode: AmbientFlowMode = .horizontalDrift
    private(set) var glyphs: [AmbientGlyph] = []
    private(set) var startedAt = Date()
    private(set) var generation = 0
    private var lastMode: AmbientFlowMode?

    /// Picks a new mode (avoiding an immediate repeat) and resamples words.
    func reshuffle(words: [Onomatopoeia], now: Date = Date()) {
        mode = Self.pickMode(avoiding: lastMode)
        lastMode = mode
        glyphs = Self.makeGlyphs(words: words, mode: mode)
        startedAt = now
        generation += 1
    }

    static func pickMode(avoiding previous: AmbientFlowMode?) -> AmbientFlowMode {
        let options = AmbientFlowMode.allCases.filter { $0 != previous }
        return options.randomElement() ?? .horizontalDrift
    }

    static func makeGlyphs(words: [Onomatopoeia], mode: AmbientFlowMode) -> [AmbientGlyph] {
        let pool = words.filter { !$0.japanese.isEmpty }
        guard !pool.isEmpty else { return [] }

        let shuffled = pool.shuffled()
        let count = min(30, max(18, shuffled.count))
        let bandCount = mode.bandCount

        return (0..<count).map { index in
            let item = shuffled[index % shuffled.count]
            let useRomaji = !item.romaji.isEmpty && index % 6 == 5
            let depth = CGFloat((index * 37) % 100) / 99
            let far = depth < 0.38
            let size: CGFloat
            if useRomaji {
                size = far ? 11 : (depth > 0.75 ? 15 : 13)
            } else if far {
                size = CGFloat(28 + (index % 10))
            } else if depth > 0.78 {
                size = CGFloat(18 + (index % 8))
            } else {
                size = CGFloat(22 + (index % 12))
            }

            let fontName: String
            if useRomaji {
                fontName = "SpaceMono-Regular"
            } else {
                switch index % 3 {
                case 0: fontName = Self.fontName(item.typeface)
                case 1: fontName = "ZenOldMincho-Black"
                default: fontName = "ZenMaruGothic-Black"
                }
            }

            return AmbientGlyph(
                id: index,
                text: useRomaji ? item.romaji.lowercased() : item.japanese,
                fontName: fontName,
                size: size,
                weight: far ? 0.62 : (0.78 + depth * 0.22),
                blur: far ? 1.6 : (depth < 0.6 ? 0.6 : 0),
                band: index % bandCount,
                phase: CGFloat(index) / CGFloat(count) + CGFloat((index * 13) % 17) / 80,
                speed: speed(for: mode, depth: depth, index: index),
                swayAmplitude: 6 + depth * 10,
                swaySpeed: 0.18 + CGFloat(index % 5) * 0.04,
                rotation: rotation(for: mode, index: index),
                depth: depth,
                stream: index % 2
            )
        }
    }

    /// Bundled Japanese faces (same PostScript names as `MatopeFont`).
    static func fontName(_ face: JapaneseTypeface) -> String {
        switch face {
        case .gothic: return "ZenKakuGothicNew-Black"
        case .mincho: return "ZenOldMincho-Black"
        case .rounded: return "ZenMaruGothic-Black"
        }
    }

    private static func speed(for mode: AmbientFlowMode, depth: CGFloat, index: Int) -> CGFloat {
        let base: CGFloat
        switch mode {
        case .horizontalDrift: base = 0.018
        case .diagonalCascade: base = 0.016
        case .verticalFloat: base = 0.014
        case .crossedStreams: base = 0.017
        case .orbitSway: base = 0.012
        }
        let parallax = 0.72 + depth * 0.5
        let jitter = 1 + CGFloat(index % 4) * 0.06
        return base * parallax * jitter
    }

    private static func rotation(for mode: AmbientFlowMode, index: Int) -> CGFloat {
        switch mode {
        case .horizontalDrift: return CGFloat((index % 5) - 2) * 1.4
        case .diagonalCascade: return -18 + CGFloat(index % 5)
        case .verticalFloat: return CGFloat((index % 7) - 3) * 1.1
        case .crossedStreams: return index % 2 == 0 ? -22 : 22
        case .orbitSway: return CGFloat((index % 9) - 4) * 2
        }
    }
}
