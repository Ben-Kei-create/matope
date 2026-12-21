import SwiftUI

/// Colours for one study screen. Screens that show the word wear the word's own
/// design; screens where the word is the answer use the neutral paper, so the
/// colours don't give it away.
struct StudyPalette {
    let background: Color
    let ink: Color
    let muted: Color
    let scheme: ColorScheme

    static func word(_ item: Onomatopoeia) -> StudyPalette {
        StudyPalette(background: item.background, ink: item.primaryText, muted: item.secondaryText,
                     scheme: item.isDarkBackground ? .dark : .light)
    }

    static func paper(_ scheme: ColorScheme) -> StudyPalette {
        StudyPalette(background: Paper.background, ink: Paper.ink, muted: Paper.muted, scheme: scheme)
    }
}

/// A running session: progress bar on top, one exercise at a time, an answer
/// banner that slides up from the bottom (as in Duolingo), then a summary.
struct StudySessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let session: StudySession
    /// Starts another session from the summary.
    var onKeepGoing: () -> Void

    var body: some View {
        let palette = makePalette(for: session.current)

        ZStack {
            palette.background.ignoresSafeArea()
            if session.isFinished {
                StudySummaryView(session: session, onDone: { dismiss() }, onKeepGoing: onKeepGoing)
                    .transition(.opacity)
            } else if let step = session.current {
                VStack(spacing: 0) {
                    topBar(palette)
                    StudyStepView(session: session, step: step, palette: palette)
                        .id(step.id)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: session.current?.id)
        .animation(.easeInOut(duration: 0.3), value: session.isFinished)
        .tint(palette.ink)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .preferredColorScheme(session.isFinished ? paperScheme : palette.scheme)
    }

    private var paperScheme: ColorScheme {
        model.store.appearance.colorScheme ?? PaperScreen.deviceScheme
    }

    private func makePalette(for step: StudySession.Step?) -> StudyPalette {
        guard let step, !session.isFinished else { return .paper(paperScheme) }
        switch step.kind {
        case .intro, .meaningChoice, .recall: return .word(step.item)
        case .reverseChoice, .listening, .checkpoint: return .paper(paperScheme)
        }
    }

    private func topBar(_ palette: StudyPalette) -> some View {
        HStack(spacing: 16) {
            Button {
                if session.answeredCount > 0 { session.end() } else { dismiss() }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .light))
                    .frame(width: 32, height: 32)
            }
            .accessibilityLabel("End session")

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.ink.opacity(0.15))
                    Capsule().fill(palette.ink)
                        .frame(width: max(geo.size.width * session.progress, 6))
                }
            }
            .frame(height: 6)
            .animation(.spring(duration: 0.45), value: session.progress)
            .accessibilityElement()
            .accessibilityLabel("Progress")
            .accessibilityValue("\(Int(session.progress * 100)) percent")

            Text("\(min(session.index + 1, session.steps.count))/\(session.steps.count)")
                .font(MatopeFont.monoFixed(11))
                .monospacedDigit()
                .frame(minWidth: 40, alignment: .trailing)
        }
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}

// MARK: - One exercise

private struct StudyStepView: View {
    @Environment(AppModel.self) private var model
    let session: StudySession
    let step: StudySession.Step
    let palette: StudyPalette

    private var item: Onomatopoeia { step.item }
    private var soundOn: Bool { model.study.listeningEnabled }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ScrollView {
                    prompt
                        .padding(.horizontal, 26)
                        .padding(.vertical, 20)
                        // Centred when it fits, scrolls when the meaning is long.
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }

            answers
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
        }
        .foregroundStyle(palette.ink)
        .overlay(alignment: .bottom) {
            if let feedback = session.feedback {
                FeedbackBanner(item: item, feedback: feedback, palette: palette) {
                    session.advance()
                }
                .transition(.move(edge: .bottom))
            }
        }
        .animation(.spring(duration: 0.35, bounce: 0.15), value: session.feedback)
        .animation(.easeInOut(duration: 0.3), value: session.isRevealed)
        .sensoryFeedback(trigger: session.feedback) { _, new in
            guard model.store.hapticsEnabled, let new else { return nil }
            return new == .correct ? .success : .error
        }
        .onAppear {
            if soundOn && (step.kind == .intro || step.kind == .listening) {
                model.speak(item)
            }
        }
        .onChange(of: session.feedback) { _, new in
            // Hearing the word with its answer, as the big apps do.
            if new != nil, soundOn, step.kind != .listening { model.speak(item) }
        }
    }

    // MARK: Prompt

    @ViewBuilder
    private var prompt: some View {
        switch step.kind {
        case .intro: introPrompt
        case .checkpoint: checkpointPrompt
        case .meaningChoice: wordPrompt(label: "WHAT DOES IT MEAN?")
        case .reverseChoice: meaningPrompt
        case .listening: listeningPrompt
        case .recall: recallPrompt
        }
    }

    private var introPrompt: some View {
        VStack(spacing: 16) {
            if let position = session.introPosition {
                label("NEW WORD  \(position.number) / \(position.total)")
            } else {
                label("NEW WORD")
            }
            ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                .frame(width: 150, height: 150)
                .accessibilityHidden(true)
            wordTitle(maxSize: 64)
            speakerButton
            Text(item.primaryTranslation)
                .font(MatopeFont.serif(30, relativeTo: .title))
                .multilineTextAlignment(.center)
            exampleBlock
        }
    }

    private var checkpointPrompt: some View {
        VStack(spacing: 16) {
            label("QUICK CHECK")
            Text(session.newWordCount == 1 ? "One new word met." : "\(session.newWordCount) new words met.")
                .font(MatopeFont.serif(36, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
            Text("Now \(session.questionCount) questions, in mixed order. Some are words due for review.")
                .font(MatopeFont.serif(19, italic: true))
                .foregroundStyle(palette.muted)
                .multilineTextAlignment(.center)
        }
    }

    private func wordPrompt(label text: String) -> some View {
        VStack(spacing: 18) {
            label(text)
            wordTitle(maxSize: 76)
            if soundOn { speakerButton }
        }
    }

    private var meaningPrompt: some View {
        VStack(spacing: 18) {
            label("WHICH WORD MEANS")
            Text(item.primaryTranslation)
                .font(MatopeFont.serif(38, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
        }
    }

    private var listeningPrompt: some View {
        VStack(spacing: 22) {
            label("WHAT DO YOU HEAR?")
            Button {
                model.speak(item)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 34, weight: .light))
                    .frame(width: 104, height: 104)
                    .background(palette.ink.opacity(0.08), in: Circle())
                    .overlay(Circle().stroke(palette.ink.opacity(0.25), lineWidth: 1))
            }
            .buttonStyle(PressableTileStyle())
            .accessibilityLabel("Play the word again")
            Text("tap to hear again")
                .font(MatopeFont.mono(10))
                .foregroundStyle(palette.muted)
        }
    }

    private var recallPrompt: some View {
        VStack(spacing: 16) {
            label(session.isRevealed ? "HOW WELL DID YOU KNOW IT?" : "DO YOU REMEMBER IT?")
            wordTitle(maxSize: 72)
            if soundOn { speakerButton }
            if session.isRevealed {
                VStack(spacing: 12) {
                    Rectangle().fill(palette.muted.opacity(0.4)).frame(width: 40, height: 1)
                        .padding(.vertical, 6)
                    ForEach(Array(item.meanings.prefix(3).enumerated()), id: \.offset) { _, meaning in
                        Text(meaning.translation)
                            .font(MatopeFont.serif(28, relativeTo: .title))
                            .multilineTextAlignment(.center)
                    }
                    if let first = item.meanings.first, !first.description.isEmpty {
                        Text(first.description)
                            .font(MatopeFont.serif(17, italic: true))
                            .foregroundStyle(palette.muted)
                            .multilineTextAlignment(.center)
                    }
                    exampleBlock
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: Answers

    @ViewBuilder
    private var answers: some View {
        switch step.kind {
        case .intro:
            HStack(spacing: 10) {
                if session.canGoBack {
                    Button {
                        session.goBack()
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(StudyButtonStyle(fill: .clear, text: palette.ink, outlined: true, compact: true))
                    .accessibilityLabel("Previous word")
                }
                Button("Next") { session.advance() }
                    .buttonStyle(StudyButtonStyle(fill: palette.ink, text: palette.background))
            }
        case .checkpoint:
            Button("Start") { session.advance() }
                .buttonStyle(StudyButtonStyle(fill: palette.ink, text: palette.background))
        case .meaningChoice, .reverseChoice, .listening:
            VStack(spacing: 10) {
                ForEach(step.options) { option in
                    ChoiceButton(option: option, showsWord: step.kind != .meaningChoice,
                                 state: choiceState(option), palette: palette) {
                        session.choose(option)
                    }
                }
            }
            // Faded under the answer banner.
            .opacity(session.feedback == nil ? 1 : 0.35)
        case .recall:
            if session.isRevealed {
                RatingBar(preview: session.ratingPreview(), palette: palette) { rating in
                    session.rate(rating)
                }
            } else {
                Button("Show Meaning") { session.reveal() }
                    .buttonStyle(StudyButtonStyle(fill: palette.ink, text: palette.background))
            }
        }
    }

    private func choiceState(_ option: Onomatopoeia) -> ChoiceButton.ChoiceState {
        guard let feedback = session.feedback else { return .idle }
        if option.id == item.id { return .right }
        if case .wrong(let chosen) = feedback, chosen == option.id { return .wrong }
        return .dimmed
    }

    // MARK: Pieces

    private func label(_ text: String) -> some View {
        Text(text)
            .font(MatopeFont.mono(10, bold: true))
            .tracking(3)
            .foregroundStyle(palette.muted)
    }

    private func wordTitle(maxSize: CGFloat) -> some View {
        VStack(spacing: 8) {
            Text(item.japanese)
                .font(MatopeFont.display(item.typeface,
                                         size: displaySize(for: item.japanese, width: 320, maxSize: maxSize)))
                .tracking(CGFloat(item.style?.tracking ?? 0))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(item.romaji)
                .font(MatopeFont.mono(13))
                .tracking(3)
                .foregroundStyle(palette.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private var speakerButton: some View {
        Button {
            model.speak(item)
        } label: {
            Image(systemName: "speaker.wave.2")
                .font(.system(size: 17, weight: .light))
                .frame(width: 44, height: 44)
                .overlay(Circle().stroke(palette.ink.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(PressableTileStyle())
        .accessibilityLabel("Hear the word")
    }

    @ViewBuilder
    private var exampleBlock: some View {
        if let meaning = item.meanings.first, !meaning.exampleJapanese.isEmpty {
            VStack(spacing: 4) {
                Text(meaning.exampleJapanese)
                    .font(MatopeFont.japaneseText(15))
                if !meaning.exampleRomaji.isEmpty {
                    Text(meaning.exampleRomaji)
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(palette.muted)
                }
                Text(meaning.exampleEnglish)
                    .font(MatopeFont.serif(16, italic: true))
                    .foregroundStyle(palette.muted)
            }
            .multilineTextAlignment(.center)
            .padding(.top, 6)
        }
    }
}

// MARK: - Choice button

private struct ChoiceButton: View {
    enum ChoiceState { case idle, right, wrong, dimmed }

    let option: Onomatopoeia
    /// true: show the Japanese word (and romaji); false: show the English meaning.
    let showsWord: Bool
    let state: ChoiceState
    let palette: StudyPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if showsWord {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(option.japanese)
                            .font(MatopeFont.display(option.typeface, size: 22))
                        Text(option.romaji)
                            .font(MatopeFont.mono(10))
                            .tracking(2)
                            .opacity(0.7)
                    }
                } else {
                    Text(option.primaryTranslation)
                        .font(MatopeFont.serif(21))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                switch state {
                case .right: Image(systemName: "checkmark")
                case .wrong: Image(systemName: "xmark")
                case .idle, .dimmed: EmptyView()
                }
            }
            .foregroundStyle(state == .right ? palette.background : palette.ink)
            .padding(.horizontal, 18)
            .padding(.vertical, showsWord ? 11 : 15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(state == .right ? palette.ink : palette.ink.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(palette.ink.opacity(state == .wrong ? 0.9 : 0.22),
                            style: StrokeStyle(lineWidth: state == .wrong ? 1.5 : 1,
                                               dash: state == .wrong ? [5, 4] : []))
            )
            .opacity(state == .dimmed ? 0.4 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableTileStyle())
        .disabled(state != .idle)
        .accessibilityLabel(showsWord ? "\(option.japanese), \(option.romaji)" : option.primaryTranslation)
    }
}

// MARK: - Answer banner

private struct FeedbackBanner: View {
    let item: Onomatopoeia
    let feedback: StudySession.Feedback
    let palette: StudyPalette
    let onContinue: () -> Void

    private var isCorrect: Bool { feedback == .correct }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle")
                    .font(.system(size: 24, weight: .regular))
                Text(isCorrect ? "Correct" : "Not quite")
                    .font(MatopeFont.serif(28, relativeTo: .title))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("\(item.japanese)  ·  \(item.romaji)")
                    .font(MatopeFont.mono(12, bold: true))
                    .tracking(1)
                Text(item.primaryTranslation)
                    .font(MatopeFont.serif(19, italic: true))
                if !isCorrect {
                    Text("It will come back in a moment.")
                        .font(MatopeFont.mono(10))
                        .opacity(0.7)
                        .padding(.top, 2)
                }
            }
            Button("Continue", action: onContinue)
                .buttonStyle(StudyButtonStyle(fill: palette.background, text: palette.ink))
        }
        .foregroundStyle(palette.background)
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .fill(palette.ink)
                .ignoresSafeArea(edges: .bottom)
        )
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Again / Hard / Good / Easy

private struct RatingBar: View {
    let preview: [StudyRating: TimeInterval]
    let palette: StudyPalette
    let onRate: (StudyRating) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(StudyRating.allCases) { rating in
                Button {
                    onRate(rating)
                } label: {
                    VStack(spacing: 4) {
                        Text(rating.title)
                            .font(MatopeFont.mono(12, bold: true))
                        Text(preview[rating].map(StudyScheduler.shortLabel) ?? "")
                            .font(MatopeFont.monoFixed(10))
                            .opacity(0.7)
                    }
                    .foregroundStyle(rating == .good ? palette.background : palette.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(rating == .good ? palette.ink : palette.ink.opacity(0.06),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(palette.ink.opacity(0.22), lineWidth: 1))
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressableTileStyle())
                .accessibilityLabel(rating.title)
                .accessibilityHint(preview[rating].map { "Comes back in \(StudyScheduler.shortLabel($0))" } ?? "")
            }
        }
    }
}
