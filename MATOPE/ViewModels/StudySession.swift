import Foundation
import Observation

/// One study session, in two parts, as in Quizlet Learn and Memrise:
///
/// 1. **Meet:** every new word of the session (10 or more) is shown on its own
///    card — artwork, word, meaning, sound — one after another.
/// 2. **Check:** those new words and the reviews that are due come back as
///    questions in mixed order and mixed forms (meaning, word, listening, recall).
///    Because all the new words are seen first, each one is asked only after the
///    others, so it has to be remembered, not just recognised from a second ago.
///
/// A word missed in the check comes back at the end (at most twice).
/// Settled words are rated Again / Hard / Good / Easy, as in Anki.
@MainActor
@Observable
final class StudySession: Identifiable {
    enum Kind: Equatable {
        case intro            // a new word, shown before it is tested
        case checkpoint       // between the two parts: "now, a quick check"
        case meaningChoice    // see the word → pick its English meaning
        case reverseChoice    // read the English → pick the word
        case listening        // hear the word → pick the word
        case recall           // flashcard: remember, flip, rate yourself
    }

    struct Step: Identifiable, Equatable {
        let id = UUID()
        let item: Onomatopoeia
        let kind: Kind
        /// Answer options for the choice kinds (the right one included), already shuffled.
        let options: [Onomatopoeia]
        /// A second try after a miss. Does not count towards accuracy.
        let isRetry: Bool
    }

    enum Feedback: Equatable {
        case correct
        case wrong(chosenID: String)
    }

    /// Practice runs over words already studied and leave the schedule alone.
    let isPractice: Bool
    private(set) var steps: [Step] = []
    private(set) var index = 0
    private(set) var feedback: Feedback?
    private(set) var isRevealed = false
    private(set) var isFinished = false

    /// First answer per word this session (true = right first time).
    private(set) var firstAnswers: [String: Bool] = [:]
    private(set) var missedIDs: [String] = []
    private(set) var newWordCount = 0
    /// Questions in the check part when the session starts (before any retries).
    private(set) var questionCount = 0
    @ObservationIgnored private var retries: [String: Int] = [:]

    @ObservationIgnored private weak var model: AppModel?
    private let listening: Bool

    init(model: AppModel, practice: Bool = false) {
        self.model = model
        self.isPractice = practice
        self.listening = model.study.listeningEnabled
        steps = practice ? buildPractice(model) : buildSession(model)
        if steps.isEmpty { isFinished = true }
    }

    var current: Step? { steps.indices.contains(index) ? steps[index] : nil }

    /// 0...1 for the bar at the top. It moves back a little when a missed word is added.
    var progress: Double {
        guard !steps.isEmpty else { return 1 }
        let done = Double(index) + (feedback != nil ? 1 : 0)
        return min(done / Double(steps.count), 1)
    }

    var answeredCount: Int { firstAnswers.count }

    var accuracy: Double? {
        guard !firstAnswers.isEmpty else { return nil }
        let right = firstAnswers.values.filter { $0 }.count
        return Double(right) / Double(firstAnswers.count)
    }

    /// "3 / 10" while meeting new words.
    var introPosition: (number: Int, total: Int)? {
        guard current?.kind == .intro else { return nil }
        let before = steps[..<index].filter { $0.kind == .intro }.count
        return (before + 1, newWordCount)
    }

    /// Back is allowed while meeting new words (to look at the previous card again).
    var canGoBack: Bool {
        guard current?.kind == .intro, index > 0 else { return false }
        return steps[index - 1].kind == .intro
    }

    // MARK: Answering

    func choose(_ option: Onomatopoeia) {
        guard let step = current, feedback == nil, step.isQuestion, step.kind != .recall else { return }
        let right = option.id == step.item.id
        feedback = right ? .correct : .wrong(chosenID: option.id)
        record(step, rating: right ? .good : .again)
        if !right { requeueAtEnd(step.item, as: step.kind) }
    }

    func reveal() {
        guard current?.kind == .recall else { return }
        isRevealed = true
    }

    func rate(_ rating: StudyRating) {
        guard let step = current, step.kind == .recall, isRevealed else { return }
        record(step, rating: rating)
        if rating == .again { requeueAtEnd(step.item, as: .meaningChoice) }
        advance()
    }

    /// Moves on from an intro card, the checkpoint or the answer banner.
    func advance() {
        feedback = nil
        isRevealed = false
        if index + 1 < steps.count {
            index += 1
        } else {
            index = steps.count
            isFinished = true
        }
    }

    func goBack() {
        guard canGoBack else { return }
        index -= 1
    }

    func end() {
        isFinished = true
    }

    /// Previewed intervals for the four rating buttons.
    func ratingPreview() -> [StudyRating: TimeInterval] {
        guard let step = current else { return [:] }
        return StudyScheduler.preview(model?.study.card(step.item.id))
    }

    /// The next review still to come, for the summary.
    var nextDue: Date? { model?.studyNextDue() }

    // MARK: Building

    private func buildSession(_ model: AppModel) -> [Step] {
        let study = model.study
        let fresh = Array(model.studyNewItems.prefix(study.newPerSession))
        let due = Array(model.studyDueItems().prefix(study.reviewsPerSession))
        newWordCount = fresh.count

        var result = fresh.map { makeStep($0, kind: .intro, model: model, retry: false) }

        let order = Self.arrangeQuestions(new: fresh, reviews: due, lastShownID: fresh.last?.id)
        let newIDs = Set(fresh.map(\.id))
        let questions = order.map { item in
            makeStep(item, kind: newIDs.contains(item.id) ? newWordKind() : kind(for: study.card(item.id)),
                     model: model, retry: false)
        }
        questionCount = questions.count

        if !fresh.isEmpty, let first = fresh.first, !questions.isEmpty {
            result.append(Step(item: first, kind: .checkpoint, options: [], isRetry: false))
        }
        result.append(contentsOf: questions)
        return result
    }

    /// Mixed order for the check: new words and reviews shuffled together, the word
    /// shown last never first, and the same word never twice in a row.
    static func arrangeQuestions(new: [Onomatopoeia], reviews: [Onomatopoeia], lastShownID: String?) -> [Onomatopoeia] {
        var order = (new + reviews).shuffled()
        if order.count > 1, let last = lastShownID, order.first?.id == last {
            order.swapAt(0, Int.random(in: 1..<order.count))
        }
        return order
    }

    /// Extra practice when nothing is due: words already studied, weakest first.
    private func buildPractice(_ model: AppModel) -> [Step] {
        let studied = model.studyPool.compactMap { item in model.study.card(item.id).map { (item, $0) } }
        let size = model.study.reviewsPerSession
        let weakest = studied
            .sorted { ($0.1.ease, $0.1.intervalDays) < ($1.1.ease, $1.1.intervalDays) }
            .prefix(size * 2)
            .shuffled()
            .prefix(size)
        let steps = weakest.map { entry in
            makeStep(entry.0, kind: newWordKind(), model: model, retry: false)
        }
        questionCount = steps.count
        return steps
    }

    /// A new word's question: recognition in one of three forms.
    private func newWordKind() -> Kind {
        var kinds: [Kind] = [.meaningChoice, .meaningChoice, .reverseChoice]
        if listening { kinds.append(.listening) }
        return kinds.randomElement() ?? .meaningChoice
    }

    /// Recognition while a word is young, recall once it has settled.
    private func kind(for card: StudyCard?) -> Kind {
        guard let card else { return newWordKind() }
        switch card.phase {
        case .learning, .relearning:
            return newWordKind()
        case .review:
            if card.intervalDays >= 7 { return .recall }
            var mixed: [Kind] = [.recall, .recall, .reverseChoice]
            if listening { mixed.append(.listening) }
            return mixed.randomElement() ?? .recall
        }
    }

    private func makeStep(_ item: Onomatopoeia, kind: Kind, model: AppModel, retry: Bool) -> Step {
        let options: [Onomatopoeia]
        switch kind {
        case .meaningChoice, .reverseChoice, .listening:
            options = (model.studyDistractors(for: item) + [item]).shuffled()
        case .intro, .checkpoint, .recall:
            options = []
        }
        return Step(item: item, kind: kind, options: options, isRetry: retry)
    }

    // MARK: Answers

    private func record(_ step: Step, rating: StudyRating) {
        if !step.isRetry, firstAnswers[step.item.id] == nil {
            firstAnswers[step.item.id] = rating != .again
        }
        if rating == .again, !missedIDs.contains(step.item.id) {
            missedIDs.append(step.item.id)
        }
        guard !isPractice else { return }
        model?.study.record(step.item.id, rating: rating)
    }

    /// A missed word comes back at the end of the session, at most twice,
    /// in a different form when there is one.
    private func requeueAtEnd(_ item: Onomatopoeia, as kind: Kind) {
        let count = retries[item.id, default: 0]
        guard count < 2, let model else { return }
        retries[item.id] = count + 1
        let next: Kind
        switch kind {
        case .meaningChoice: next = .reverseChoice
        case .listening: next = listening ? .listening : .meaningChoice
        default: next = .meaningChoice
        }
        let step = makeStep(item, kind: next, model: model, retry: true)
        // Not straight after the same word, unless nothing else is left.
        if steps.last?.item.id == item.id, steps.count - 1 > index {
            steps.insert(step, at: steps.count - 1)
        } else {
            steps.append(step)
        }
    }
}

extension StudySession.Step {
    /// Steps that are answered (and recorded).
    var isQuestion: Bool {
        switch kind {
        case .meaningChoice, .reverseChoice, .listening, .recall: return true
        case .intro, .checkpoint: return false
        }
    }
}
