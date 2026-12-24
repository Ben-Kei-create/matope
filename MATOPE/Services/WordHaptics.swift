import CoreHaptics
import Foundation

/// One beat of a word's vibration. `duration == 0` is a single tap (transient);
/// anything longer is a held buzz (continuous).
struct HapticNote: Equatable {
    var time: Double
    var duration: Double = 0
    var intensity: Float
    var sharpness: Float

    var isTap: Bool { duration <= 0 }
    var end: Double { time + max(duration, 0.02) }
}

/// Writes each word's own vibration, so the "feel" of a word reaches the finger.
///
/// A handful of well-known words have a hand-made score (ドキドキ is a heartbeat,
/// ふわふわ two soft swells, ゴロゴロ a long low rumble). Every other word is
/// scored from its sounds, mora by mora: voiced ゛ = heavy and dull, k/t = hard
/// and crisp, p = a light pop, h/f/m/n = soft hums, っ = a sudden stop,
/// ー = held longer, ん = a fading tail. So no two words feel quite the same.
enum HapticScore {
    static let maxLength = 1.6

    static func notes(for item: Onomatopoeia) -> [HapticNote] {
        notes(forJapanese: item.reading ?? item.japanese)
    }

    static func notes(forJapanese text: String) -> [HapticNote] {
        let kana = hiragana(text)
        if let signature = signatures[kana] { return trimmed(signature()) }
        return trimmed(generated(kana))
    }

    // MARK: Hand-made scores

    private static let signatures: [String: () -> [HapticNote]] = [
        "どきどき": HapticScore.heartbeat(beats: 3, gap: 0.62),
        "ばくばく": HapticScore.heartbeat(beats: 4, gap: 0.36),
        "どくどく": HapticScore.heartbeat(beats: 3, gap: 0.5),
        "ふわふわ": { HapticScore.swell(at: 0, length: 0.55, peak: 0.42, sharpness: 0.08) + HapticScore.swell(at: 0.66, length: 0.55, peak: 0.42, sharpness: 0.08) },
        "ふかふか": { HapticScore.swell(at: 0, length: 0.45, peak: 0.5, sharpness: 0.12) + HapticScore.swell(at: 0.55, length: 0.45, peak: 0.5, sharpness: 0.12) },
        "もふもふ": { HapticScore.swell(at: 0, length: 0.5, peak: 0.45, sharpness: 0.05) + HapticScore.swell(at: 0.6, length: 0.5, peak: 0.45, sharpness: 0.05) },
        "ごろごろ": { HapticScore.rumble(at: 0, length: 1.2, base: 0.75, sharpness: 0.04, wobble: 0.2) },
        "ごーごー": { HapticScore.rumble(at: 0, length: 1.3, base: 0.7, sharpness: 0.1, wobble: 0.12) },
        "きらきら": { HapticScore.sparkle(count: 9, over: 0.9, seed: 3) },
        "ぴかぴか": { HapticScore.sparkle(count: 6, over: 0.7, seed: 7) },
        "ちかちか": { (0..<6).map { HapticNote(time: Double($0) * 0.13, intensity: 0.55, sharpness: 1) } },
        "ぷるぷる": { (0..<12).map { HapticNote(time: Double($0) * 0.055, intensity: $0 % 2 == 0 ? 0.45 : 0.3, sharpness: 0.55) } },
        "ぶるぶる": { (0..<12).map { HapticNote(time: Double($0) * 0.06, intensity: $0 % 2 == 0 ? 0.8 : 0.6, sharpness: 0.2) } },
        "がたがた": { (0..<10).map { HapticNote(time: Double($0) * 0.075, intensity: $0 % 2 == 0 ? 1 : 0.75, sharpness: 0.4) } },
        "ざーざー": { HapticScore.rain(length: 1.3) },
        "しとしと": { (0..<6).map { HapticNote(time: Double($0) * 0.2, intensity: 0.25, sharpness: 0.7) } },
        "ずきずき": { HapticScore.throb(pulses: 3, gap: 0.42, intensity: 0.95) },
        "がんがん": { HapticScore.throb(pulses: 3, gap: 0.32, intensity: 1) },
        "とんとん": { [HapticNote(time: 0, intensity: 0.75, sharpness: 0.6), HapticNote(time: 0.22, intensity: 0.75, sharpness: 0.6)] },
        "どんどん": { [HapticNote(time: 0, intensity: 1, sharpness: 0.2), HapticNote(time: 0.32, intensity: 1, sharpness: 0.2),
                     HapticNote(time: 0.64, intensity: 1, sharpness: 0.2)] },
        "ぐるぐる": { HapticScore.circling() },
        "わくわく": { (0..<5).map { HapticNote(time: Double($0) * 0.16, intensity: 0.35 + Float($0) * 0.13, sharpness: 0.6) } },
        "ぴょんぴょん": { [0, 0.34, 0.68].flatMap { [HapticNote(time: $0, intensity: 0.6, sharpness: 0.9),
                                               HapticNote(time: $0 + 0.12, intensity: 0.3, sharpness: 0.9)] } },
    ]

    private static func heartbeat(beats: Int, gap: Double) -> () -> [HapticNote] {
        {
            (0..<beats).flatMap { beat -> [HapticNote] in
                let t = Double(beat) * gap
                return [HapticNote(time: t, intensity: 1, sharpness: 0.25),
                        HapticNote(time: t + 0.14, intensity: 0.65, sharpness: 0.15)]
            }
        }
    }

    /// A held buzz that rises and falls, built from short steps.
    static func swell(at start: Double, length: Double, peak: Float, sharpness: Float) -> [HapticNote] {
        let steps = 6
        let step = length / Double(steps)
        return (0..<steps).map { i in
            let phase = (Double(i) + 0.5) / Double(steps)
            let level = Float(sin(phase * .pi)) * peak
            return HapticNote(time: start + Double(i) * step, duration: step, intensity: max(level, 0.05), sharpness: sharpness)
        }
    }

    private static func rumble(at start: Double, length: Double, base: Float, sharpness: Float, wobble: Float) -> [HapticNote] {
        let steps = 8
        let step = length / Double(steps)
        return (0..<steps).map { i in
            let level = base + (i % 2 == 0 ? wobble : -wobble) * 0.5
            let fade: Float = i == steps - 1 ? 0.5 : 1
            return HapticNote(time: start + Double(i) * step, duration: step, intensity: level * fade, sharpness: sharpness)
        }
    }

    private static func sparkle(count: Int, over length: Double, seed: Int) -> [HapticNote] {
        (0..<count).map { i in
            let jitter = Double((i * 37 + seed * 11) % 10) / 100
            let level = 0.3 + Float((i * 53 + seed) % 5) * 0.1
            return HapticNote(time: Double(i) / Double(count) * length + jitter * 0.4, intensity: level, sharpness: 1)
        }
    }

    private static func rain(length: Double) -> [HapticNote] {
        var notes = [HapticNote(time: 0, duration: length, intensity: 0.35, sharpness: 0.65)]
        notes += (0..<10).map { i in
            HapticNote(time: Double(i) * length / 10 + Double((i * 17) % 7) / 100, intensity: 0.5, sharpness: 0.85)
        }
        return notes
    }

    private static func throb(pulses: Int, gap: Double, intensity: Float) -> [HapticNote] {
        (0..<pulses).flatMap { i in
            swell(at: Double(i) * gap, length: gap * 0.7, peak: intensity, sharpness: 0.1)
        }
    }

    private static func circling() -> [HapticNote] {
        (0..<12).map { i in
            let level = 0.35 + 0.3 * Float(sin(Double(i) / 12 * 2 * .pi * 2))
            return HapticNote(time: Double(i) * 0.08, duration: 0.08, intensity: max(level, 0.08), sharpness: 0.3)
        }
    }

    // MARK: Scored from the sounds

    private enum Sound {
        case voiced, hard, pop, hiss, soft, liquid, open
    }

    static func generated(_ kana: String) -> [HapticNote] {
        let chars = Array(kana)
        let half = chars.count / 2
        let repeats = chars.count >= 4 && chars.count % 2 == 0 && Array(chars[..<half]) == Array(chars[half...])
        var notes: [HapticNote] = []
        var time = 0.0
        let step = 0.11

        for (index, ch) in chars.enumerated() {
            if repeats && index == half { time += 0.09 }   // a small breath between the two halves
            switch ch {
            case "ゃ", "ゅ", "ょ", "ぁ", "ぃ", "ぅ", "ぇ", "ぉ":
                continue                                    // part of the mora before
            case "っ":
                time += 0.07                                // a sudden stop
                continue
            case "ー", "〜", "～":
                if var last = notes.popLast() {             // hold the last sound longer
                    last.duration = max(last.duration, 0.06) + 0.16
                    notes.append(last)
                    time += 0.14
                }
                continue
            case "ん":
                let level = (notes.last?.intensity ?? 0.5) * 0.6
                notes += swell(at: time, length: 0.18, peak: level, sharpness: 0.1)
                time += 0.16
                continue
            default:
                break
            }
            guard let sound = classify(ch) else { continue }
            notes += note(for: sound, at: time)
            time += step
        }
        return notes
    }

    private static func note(for sound: Sound, at time: Double) -> [HapticNote] {
        switch sound {
        case .voiced:
            return [HapticNote(time: time, intensity: 1, sharpness: 0.22),
                    HapticNote(time: time + 0.01, duration: 0.06, intensity: 0.55, sharpness: 0.1)]
        case .hard:
            return [HapticNote(time: time, intensity: 0.8, sharpness: 0.9)]
        case .pop:
            return [HapticNote(time: time, intensity: 0.55, sharpness: 1)]
        case .hiss:
            return [HapticNote(time: time, duration: 0.07, intensity: 0.32, sharpness: 0.75)]
        case .soft:
            return [HapticNote(time: time, duration: 0.1, intensity: 0.38, sharpness: 0.1)]
        case .liquid:
            return [HapticNote(time: time, intensity: 0.4, sharpness: 0.45)]
        case .open:
            return [HapticNote(time: time, duration: 0.08, intensity: 0.3, sharpness: 0.3)]
        }
    }

    private static func classify(_ ch: Character) -> Sound? {
        if "がぎぐげござじずぜぞだぢづでどばびぶべぼゔ".contains(ch) { return .voiced }
        if "かきくけこたちつてと".contains(ch) { return .hard }
        if "ぱぴぷぺぽ".contains(ch) { return .pop }
        if "さしすせそ".contains(ch) { return .hiss }
        if "はひふへほまみむめもなにぬねの".contains(ch) { return .soft }
        if "らりるれろ".contains(ch) { return .liquid }
        if "あいうえおやゆよわを".contains(ch) { return .open }
        return nil
    }

    /// Katakana to hiragana; anything else unchanged.
    static func hiragana(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { scalar in
            (0x30A1...0x30F6).contains(scalar.value) ? Unicode.Scalar(scalar.value - 0x60) ?? scalar : scalar
        }))
    }

    /// Keeps a score short and inside the haptic engine's ranges.
    private static func trimmed(_ notes: [HapticNote]) -> [HapticNote] {
        notes.compactMap { note in
            guard note.time < maxLength else { return nil }
            var note = note
            note.duration = min(note.duration, maxLength - note.time)
            note.intensity = min(max(note.intensity, 0), 1)
            note.sharpness = min(max(note.sharpness, 0), 1)
            return note
        }
    }

    static func pattern(from notes: [HapticNote]) throws -> CHHapticPattern {
        let events = notes.map { note -> CHHapticEvent in
            let parameters = [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: note.intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: note.sharpness),
            ]
            if note.isTap {
                return CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: note.time)
            }
            return CHHapticEvent(eventType: .hapticContinuous, parameters: parameters,
                                 relativeTime: note.time, duration: note.duration)
        }
        return try CHHapticPattern(events: events, parameters: [])
    }
}

/// Plays a word's vibration with Core Haptics. Phones without it (and iPads)
/// fall back to the simple tap the app already gives.
@MainActor
final class WordHaptics {
    static let shared = WordHaptics()

    nonisolated static var isSupported: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?

    func play(_ item: Onomatopoeia) {
        play(notes: HapticScore.notes(for: item))
    }

    func play(notes: [HapticNote]) {
        guard Self.isSupported, !notes.isEmpty, let engine = readyEngine() else { return }
        do {
            try? player?.stop(atTime: CHHapticTimeImmediate)
            let pattern = try HapticScore.pattern(from: notes)
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            self.player = player
        } catch {
            // A failed vibration is never worth an error on screen.
            self.engine = nil
        }
    }

    func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }

    private func readyEngine() -> CHHapticEngine? {
        if let engine { return engine }
        do {
            let engine = try CHHapticEngine()
            // Haptics only: the engine must not take over the sound the app is playing.
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = true
            engine.resetHandler = { [weak engine] in try? engine?.start() }
            engine.stoppedHandler = { _ in }
            try engine.start()
            self.engine = engine
            return engine
        } catch {
            return nil
        }
    }
}
