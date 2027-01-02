import Foundation
import Observation

/// One study session, in two parts:
///
/// 1. **Meet:** every new word of the session (10 or more) is shown once on its
///    own card — artwork, word, meaning, example, sound — one after another.
/// 2. **Fill the gap:** those new words and the reviews that are due come back in
///    mixed order, each in one of its example sentences with the word left out.
///    The English sentence sits underneath, and the word is picked from four.
///    Some questions play the sentence as they appear (listen and pick, as in
///    Duolingo); the rest are read, and the sentence is heard once answered.
///    Because all the new words are met first, each one is asked only after the
///    others, so it has to be remembered, not just recognised from a second ago.
///
/// A word missed comes back at the end (at most twice), in another of its
/// sentences when it has one. Right counts as Good, a miss as Again.
@MainActor
@Observable
final class StudySession: Identifiable {
    enum Kind: Equatable {
        case intro            // a new word, shown once before it is asked
        case cloze            // an example sentence with the word left out → pick it from four
    }

    struct Step: Identifiable, Equatable {
        let id = UUID()
        let item: Onomatopoeia
        let kind: Kind
        /// Answer options for a cloze (the right one included), already shuffled.
        let options: [Onomatopoeia]
        /// The sentence with the gap. nil for an intro (and for a word with no usable example).
        let cloze: StudyCloze?
        /// A listening question: the sentence is played when it appears, as in Duolingo.
        /// The others are read only, and heard once answered.
        var withSound = false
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
    private(set) var isFinished = false

    /// First answer per word this session (true = right first time).
    private(set) var firstAnswers: [String: Bool] = [:]
    private(set) var missedIDs: [String] = []
    private(set) var newWordCount = 0
    /// Questions in the check part when the session starts (before any retries).
    private(set) var questionCount = 0
    @ObservationIgnored private var retries: [String: Int] = [:]

    @ObservationIgnored private weak var model: AppModel?

    init(model: AppModel, practice: Bool = false) {
        self.model = model
        self.isPractice = practice
        steps = practice ? buildPractice(model) : buildSession(model)
        if steps.isEmpty { isFinished = true }
    }

    /// An optional, focused follow-up after a session. It deliberately does not
    /// change the spaced-repetition schedule, even if a word is missed again.
    init(model: AppModel, practiceIDs: [String]) {
        self.model = model
        self.isPractice = true
        let items = Self.practiceItems(ids: practiceIDs, available: model.studyPool)
        steps = items.map { makeQuestion($0, model: model, retry: false) }
        questionCount = steps.count
        if steps.isEmpty { isFinished = true }
    }

    /// Preserve the missed order, exclude unavailable IDs and never ask duplicates.
    static func practiceItems(ids: [String], available: [Onomatopoeia]) -> [Onomatopoeia] {
        let byID = Dictionary(available.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        return ids.compactMap { id in
            guard let item = byID[id], seen.insert(id).inserted else { return nil }
            return item
        }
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
        guard let step = current, feedback == nil, step.isQuestion else { return }
        let right = option.id == step.item.id
        feedback = right ? .correct : .wrong(chosenID: option.id)
        record(step, rating: right ? .good : .again)
        if !right { requeueAtEnd(step) }
    }

    /// Moves on from an intro card or the answer banner.
    func advance() {
        feedback = nil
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

    /// The next review still to come, for the summary.
    var nextDue: Date? { model?.studyNextDue() }

    // MARK: Building

    /// Share of questions that play the sentence when they appear.
    static let soundShare = 0.4

    private func buildSession(_ model: AppModel) -> [Step] {
        let study = model.study
        let fresh = Array(model.studyNewItems.prefix(study.newPerSession))
        let due = Array(model.studyDueItems().prefix(study.reviewsPerSession))
        newWordCount = fresh.count

        let intros = fresh.map { Step(item: $0, kind: .intro, options: [], cloze: nil, isRetry: false) }
        let order = Self.arrangeQuestions(new: fresh, reviews: due, lastShownID: fresh.last?.id)
        let questions = order.map { makeQuestion($0, model: model, retry: false) }
        questionCount = questions.count
        return intros + questions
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
        let steps = weakest.map { makeQuestion($0.0, model: model, retry: false) }
        questionCount = steps.count
        return steps
    }

    /// A fill-the-gap question in one of the word's example sentences, picked at
    /// random (avoiding `notMeaning`, the sentence just missed, when there is another).
    private func makeQuestion(_ item: Onomatopoeia, model: AppModel, retry: Bool,
                              notMeaning: Int? = nil) -> Step {
        let clozes = StudyCloze.all(for: item)
        let fresh = clozes.filter { $0.meaningIndex != notMeaning }
        let cloze = (fresh.isEmpty ? clozes : fresh).randomElement()
        let options = (model.studyDistractors(for: item) + [item]).shuffled()
        var step = Step(item: item, kind: .cloze, options: options, cloze: cloze, isRetry: retry)
        // About two in five questions are heard as well as read, when sound is on.
        step.withSound = cloze != nil && model.study.listeningEnabled && Double.random(in: 0..<1) < Self.soundShare
        return step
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
    /// in another of its sentences when it has one.
    private func requeueAtEnd(_ missed: Step) {
        let item = missed.item
        let count = retries[item.id, default: 0]
        guard count < 2, let model else { return }
        retries[item.id] = count + 1
        let step = makeQuestion(item, model: model, retry: true, notMeaning: missed.cloze?.meaningIndex)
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
    var isQuestion: Bool { kind == .cloze }
}

/// An example sentence with the word taken out: the pieces around the gap, and
/// the English underneath. Several appearances of the word (ぽっくりぽっくり)
/// become one gap, so the sentence never gives the answer away.
struct StudyCloze: Equatable {
    let meaningIndex: Int
    /// The sentence split where the word was; the gap goes between each pair.
    let pieces: [String]
    let english: String
    let romaji: String

    /// One cloze per meaning whose example contains the word.
    static func all(for item: Onomatopoeia) -> [StudyCloze] {
        item.meanings.enumerated().compactMap { index, meaning in
            guard let pieces = split(meaning.exampleJapanese, around: item.japanese) else { return nil }
            return StudyCloze(meaningIndex: index, pieces: pieces,
                              english: meaning.exampleEnglish, romaji: meaning.exampleRomaji)
        }
    }

    /// The sentence cut at every appearance of the word, matching ひらがな and
    /// カタカナ as the same. nil when the word isn't in the sentence.
    static func split(_ sentence: String, around word: String) -> [String]? {
        guard !word.isEmpty, !sentence.isEmpty else { return nil }
        var pieces: [String]
        if sentence.contains(word) {
            pieces = sentence.components(separatedBy: word)
        } else {
            let original = Array(sentence)
            let folded = Array(hiragana(sentence))
            let target = Array(hiragana(word))
            guard original.count == folded.count, target.count <= folded.count else { return nil }
            pieces = []
            var start = 0
            var i = 0
            while i + target.count <= folded.count {
                if Array(folded[i..<(i + target.count)]) == target {
                    pieces.append(String(original[start..<i]))
                    i += target.count
                    start = i
                } else {
                    i += 1
                }
            }
            guard !pieces.isEmpty else { return nil }
            pieces.append(String(original[start..<original.count]))
        }
        // Back-to-back appearances make one gap.
        if pieces.count > 2 {
            let middle = pieces[1..<(pieces.count - 1)].filter { !$0.isEmpty }
            pieces = [pieces[0]] + middle + [pieces[pieces.count - 1]]
        }
        return pieces.count >= 2 ? pieces : nil
    }

    private static func hiragana(_ text: String) -> String {
        text.applyingTransform(.hiraganaToKatakana, reverse: true) ?? text
    }
}
