import Foundation
import Observation

/// One study session: a short run of exercises, reviews first, then new words.
/// The shape follows the big learning apps — a new word is shown before it is
/// tested (Memrise, Drops), recognition comes before recall (Quizlet Learn),
/// a missed word comes back later in the same session (Duolingo, Quizlet),
/// and graduated words are rated Again / Hard / Good / Easy (Anki).
@MainActor
@Observable
final class StudySession: Identifiable {
    enum Kind: Equatable {
        case intro            // a new word, shown before it is tested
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

    /// 0...1 for the bar at the top. It grows back a little when a missed word is added.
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

    // MARK: Answering

    func choose(_ option: Onomatopoeia) {
        guard let step = current, feedback == nil, step.kind != .intro, step.kind != .recall else { return }
        let right = option.id == step.item.id
        feedback = right ? .correct : .wrong(chosenID: option.id)
        record(step, rating: right ? .good : .again)
        if !right { requeue(step.item, as: easierKind(than: step.kind)) }
    }

    func reveal() {
        guard current?.kind == .recall else { return }
        isRevealed = true
    }

    func rate(_ rating: StudyRating) {
        guard let step = current, step.kind == .recall, isRevealed else { return }
        record(step, rating: rating)
        if rating == .again { requeue(step.item, as: .meaningChoice) }
        advance()
    }

    /// Moves on from an intro card or from the answer banner.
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

    // MARK: Private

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

    /// A missed word comes back a few cards later, at most twice per session.
    private func requeue(_ item: Onomatopoeia, as kind: Kind) {
        let count = retries[item.id, default: 0]
        guard count < 2, let model else { return }
        retries[item.id] = count + 1
        let step = makeStep(item, kind: kind, model: model, retry: true)
        let position = min(steps.count, index + 4)
        steps.insert(step, at: position)
    }

    private func easierKind(than kind: Kind) -> Kind {
        switch kind {
        case .listening: return listening ? .listening : .meaningChoice
        case .reverseChoice: return .reverseChoice
        default: return .meaningChoice
        }
    }

    private func buildSession(_ model: AppModel) -> [Step] {
        let size = model.study.sessionSize
        let due = Array(model.studyDueItems().prefix(size))
        let room = max(size - due.count, 0)
        let fresh = Array(model.studyNewItems.prefix(min(model.study.newPerSession, room)))
        newWordCount = fresh.count

        var reviewSteps = due.map { item in
            makeStep(item, kind: kind(for: model.study.card(item.id)), model: model, retry: false)
        }
        // New words go in evenly between the reviews: shown, then tested straight after.
        guard !fresh.isEmpty else { return reviewSteps }
        var result: [Step] = []
        let gap = max(reviewSteps.count / (fresh.count + 1), 0)
        for item in fresh {
            result.append(contentsOf: reviewSteps.prefix(gap))
            reviewSteps.removeFirst(min(gap, reviewSteps.count))
            result.append(makeStep(item, kind: .intro, model: model, retry: false))
            result.append(makeStep(item, kind: .meaningChoice, model: model, retry: false))
        }
        result.append(contentsOf: reviewSteps)
        return result
    }

    /// Extra practice when nothing is due: words already studied, weakest first.
    private func buildPractice(_ model: AppModel) -> [Step] {
        let studied = model.studyPool.compactMap { item in model.study.card(item.id).map { (item, $0) } }
        let weakest = studied
            .sorted { ($0.1.ease, $0.1.intervalDays) < ($1.1.ease, $1.1.intervalDays) }
            .prefix(model.study.sessionSize * 2)
            .shuffled()
            .prefix(model.study.sessionSize)
        return weakest.map { entry in
            let item = entry.0
            let kinds: [Kind] = listening ? [.meaningChoice, .reverseChoice, .listening] : [.meaningChoice, .reverseChoice]
            return makeStep(item, kind: kinds.randomElement() ?? .meaningChoice, model: model, retry: false)
        }
    }

    /// Recognition while a word is young, recall once it has settled.
    private func kind(for card: StudyCard?) -> Kind {
        guard let card else { return .meaningChoice }
        var young: [Kind] = [.meaningChoice, .reverseChoice]
        if listening { young.append(.listening) }
        switch card.phase {
        case .learning, .relearning:
            return young.randomElement() ?? .meaningChoice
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
        case .intro, .recall:
            options = []
        }
        return Step(item: item, kind: kind, options: options, isRetry: retry)
    }
}
