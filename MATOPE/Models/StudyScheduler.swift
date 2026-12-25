import Foundation

/// How well a word was remembered. Same four grades as Anki.
enum StudyRating: Int, Codable, CaseIterable, Identifiable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .again: return String(localized: "Again")
        case .hard: return String(localized: "Hard")
        case .good: return String(localized: "Good")
        case .easy: return String(localized: "Easy")
        }
    }
}

/// Where one word stands in the review schedule. Kept on the device only.
struct StudyCard: Codable, Hashable {
    enum Phase: String, Codable {
        case learning     // just met: short steps (minutes)
        case review       // graduated: days, growing each time
        case relearning   // forgotten after graduating
    }

    var phase: Phase = .learning
    /// Index into the learning (or relearning) steps.
    var step = 0
    /// Interval multiplier, as in SM-2. Starts at 2.5, never below 1.3.
    var ease = 2.5
    /// Days until the next review once graduated.
    var intervalDays: Double = 0
    var due = Date()
    var reviews = 0
    var lapses = 0
    var lastReviewed: Date?

    /// Graduated and not forgotten since: counts as "learned" in the overview.
    var isLearned: Bool { phase == .review }
}

/// Spaced repetition based on SM-2 with Anki's default steps:
/// learning 1 min → 10 min → 1 day, "Easy" graduates straight to 4 days,
/// a forgotten word relearns in 10 min and comes back with a shorter interval.
enum StudyScheduler {
    static let learningSteps: [TimeInterval] = [60, 10 * 60]
    static let relearningSteps: [TimeInterval] = [10 * 60]
    static let graduatingDays: Double = 1
    static let easyDays: Double = 4
    static let minimumEase = 1.3
    static let maximumDays: Double = 3650

    /// The card after this answer.
    static func next(_ card: StudyCard?, rating: StudyRating, now: Date = Date()) -> StudyCard {
        var c = card ?? StudyCard()
        c.reviews += 1
        c.lastReviewed = now

        switch c.phase {
        case .learning, .relearning:
            let steps = c.phase == .learning ? learningSteps : relearningSteps
            switch rating {
            case .again:
                c.step = 0
                c.due = now.addingTimeInterval(steps.first ?? 60)
            case .hard:
                // Repeat the current step (a little longer than "Again").
                let current = steps[min(c.step, steps.count - 1)]
                let previous = c.step == 0 ? current : steps[c.step - 1]
                c.due = now.addingTimeInterval(c.step == 0 ? current * 1.5 : (current + previous) / 2)
            case .good:
                if c.step + 1 < steps.count {
                    c.step += 1
                    c.due = now.addingTimeInterval(steps[c.step])
                } else {
                    graduate(&c, days: c.phase == .learning ? graduatingDays : max(c.intervalDays, 1), now: now)
                }
            case .easy:
                let days = c.phase == .learning ? easyDays : max(c.intervalDays * 1.5, 2)
                graduate(&c, days: days, now: now)
            }

        case .review:
            switch rating {
            case .again:
                c.lapses += 1
                c.ease = max(minimumEase, c.ease - 0.2)
                c.intervalDays = max(1, (c.intervalDays * 0.3).rounded())
                c.phase = .relearning
                c.step = 0
                c.due = now.addingTimeInterval(relearningSteps.first ?? 600)
            case .hard:
                c.ease = max(minimumEase, c.ease - 0.15)
                c.intervalDays = grow(c.intervalDays, by: 1.2)
                c.due = dueDate(days: c.intervalDays, now: now)
            case .good:
                let good = grow(c.intervalDays, by: c.ease)
                c.intervalDays = max(good, grow(c.intervalDays, by: 1.2) + 1)
                c.due = dueDate(days: c.intervalDays, now: now)
            case .easy:
                c.ease += 0.15
                c.intervalDays = grow(c.intervalDays, by: c.ease * 1.3)
                c.due = dueDate(days: c.intervalDays, now: now)
            }
        }
        return c
    }

    /// When each button would bring the word back, for the labels under the buttons.
    static func preview(_ card: StudyCard?, now: Date = Date()) -> [StudyRating: TimeInterval] {
        var result: [StudyRating: TimeInterval] = [:]
        for rating in StudyRating.allCases {
            result[rating] = next(card, rating: rating, now: now).due.timeIntervalSince(now)
        }
        return result
    }

    /// "<1m", "10m", "1d", "3mo" — the short form Anki shows under its buttons.
    static func shortLabel(_ seconds: TimeInterval) -> String {
        let minutes = seconds / 60
        if minutes < 1 { return "<1m" }
        if minutes < 60 { return "\(Int(minutes.rounded()))m" }
        let hours = minutes / 60
        if hours < 20 { return "\(Int(hours.rounded()))h" }
        let days = hours / 24
        if days < 30 { return "\(max(1, Int(days.rounded())))d" }
        if days < 365 { return "\(Int((days / 30).rounded()))mo" }
        return String(format: "%.1fy", days / 365)
    }

    private static func graduate(_ c: inout StudyCard, days: Double, now: Date) {
        c.phase = .review
        c.step = 0
        c.intervalDays = min(max(days, 1), maximumDays)
        c.due = dueDate(days: c.intervalDays, now: now)
    }

    private static func grow(_ days: Double, by factor: Double) -> Double {
        min(max((max(days, 1) * factor).rounded(), 1), maximumDays)
    }

    /// Whole days from now, at 4 a.m. local time (like Anki's day boundary),
    /// so a word due "tomorrow" is ready first thing in the morning.
    private static func dueDate(days: Double, now: Date) -> Date {
        let calendar = Calendar.current
        let target = calendar.date(byAdding: .day, value: Int(days.rounded()), to: now) ?? now
        let start = calendar.startOfDay(for: target)
        return calendar.date(byAdding: .hour, value: 4, to: start) ?? target
    }
}
