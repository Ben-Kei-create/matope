import SwiftUI

/// Study home: what is due, what is new, and one button to begin.
/// Laid out like the overview screens of Anki and Quizlet, in the paper style
/// of the gallery. No streaks, points or reminders: just a few minutes of practice.
struct StudyView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var session: StudySession?
    @State private var showPaywall = false
    @State private var confirmReset = false

    var body: some View {
        let study = model.study
        let due = model.studyDueItems().count
        let fresh = model.studyNewItems.count
        let reviews = min(due, study.reviewsPerSession)
        let newPlanned = min(study.newPerSession, fresh)
        let planned = reviews + newPlanned

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    header
                    CollectionChipBar()
                    if model.studyVolumeOptions.count > 1 {
                        volumeSelector
                    }

                    HStack(alignment: .top, spacing: 0) {
                        StatBlock(value: due, label: "DUE")
                        StatBlock(value: fresh, label: "NEW")
                        StatBlock(value: model.studyLearnedCount, label: "LEARNED")
                    }

                    startArea(planned: planned, reviews: reviews, newPlanned: newPlanned)

                    rule

                    optionsSection(study)

                    if model.lockedCount > 0 {
                        rule
                        moreWordsSection
                    }

                    rule
                    howItWorks

                    if model.studyStartedCount > 0 {
                        Button("Reset All Study Progress", role: .destructive) { confirmReset = true }
                            .font(MatopeFont.mono(12))
                            .padding(.top, 4)
                    }
                }
                .foregroundStyle(Paper.ink)
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
            .background(Paper.background)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
                ToolbarItem(placement: .principal) {
                    Text("MATOPE").font(MatopeFont.monoFixed(12, bold: true)).tracking(4)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
        }
        .paperScreen()
        .sheet(isPresented: $showPaywall) { PaywallView().environment(model) }
        .fullScreenCover(item: $session) { running in
            StudySessionView(session: running, onKeepGoing: {
                session = StudySession(model: model)
            }, onPracticeMissed: { ids in
                session = StudySession(model: model, practiceIDs: ids)
            })
            .environment(model)
        }
        .confirmationDialog("Reset all study progress?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { model.study.resetProgress() }
        } message: {
            Text("Every word goes back to new. Your collection and purchases stay as they are.")
        }
    }

    // MARK: Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Study")
                .font(MatopeFont.serif(40, relativeTo: .largeTitle))
                .accessibilityAddTraits(.isHeader)
            Text("A FEW MINUTES  ·  SPACED REPETITION")
                .font(MatopeFont.mono(10, bold: true))
                .tracking(3)
                .foregroundStyle(Paper.muted)
        }
    }

    private var rule: some View {
        Rectangle().fill(Paper.rule).frame(height: 1)
    }

    @ViewBuilder
    private func startArea(planned: Int, reviews: Int, newPlanned: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if planned > 0 {
                Button {
                    session = StudySession(model: model)
                } label: {
                    Text(planned == 1 ? "Begin  ·  1 question" : "Begin  ·  \(planned) questions")
                }
                .buttonStyle(StudyButtonStyle(fill: Paper.ink, text: Paper.background))

                Text(planDescription(reviews: reviews, newPlanned: newPlanned))
                    .font(MatopeFont.serif(17, italic: true))
                    .foregroundStyle(Paper.muted)
            } else {
                Text(model.studyPool.isEmpty ? emptyPoolMessage : caughtUpMessage)
                    .font(MatopeFont.serif(22, italic: true))
                    .foregroundStyle(Paper.muted)
                if model.studyStartedCount > 0 {
                    Button {
                        session = StudySession(model: model, practice: true)
                    } label: {
                        Text("Practice Anyway")
                    }
                    .buttonStyle(StudyButtonStyle(fill: .clear, text: Paper.ink, outlined: true))
                    Text("Practice doesn't change when words come back.")
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(Paper.muted)
                }
            }

            let forecast = model.studyForecast()
            if forecast.week > 0 {
                Text("COMING UP  ·  TOMORROW \(forecast.tomorrow)  ·  NEXT 7 DAYS \(forecast.week)")
                    .font(MatopeFont.mono(9, bold: true))
                    .tracking(2)
                    .foregroundStyle(Paper.muted)
                    .padding(.top, 4)
            }
        }
    }

    private func planDescription(reviews: Int, newPlanned: Int) -> String {
        let total = reviews + newPlanned
        switch (reviews, newPlanned) {
        case (_, 0):
            return reviews == 1 ? String(localized: "One word to review.")
                                : String(localized: "\(reviews) words to review, in mixed order.")
        case (0, 1):
            return String(localized: "Meet 1 new word first, then \(total) questions in mixed order.")
        case (0, _):
            return String(localized: "Meet \(newPlanned) new words first, then \(total) questions in mixed order.")
        case (_, 1):
            return String(localized: "Meet 1 new word first, then \(total) questions mixed with \(reviews) to review.")
        default:
            return String(localized: "Meet \(newPlanned) new words first, then \(total) questions mixed with \(reviews) to review.")
        }
    }

    private var caughtUpMessage: String {
        if let next = model.studyNextDue() {
            return String(localized: "All caught up. The next word comes back \(next.formatted(.relative(presentation: .named))).")
        }
        return String(localized: "All caught up.")
    }

    private var emptyPoolMessage: String {
        if let volume = model.activeStudyVolume {
            return model.study.scope == .collection
                ? String(localized: "No open favorites in Vol. \(volume). Try all open words or another volume.")
                : String(localized: "No open words in Vol. \(volume) yet. Choose another volume or unlock more words.")
        }
        return model.study.scope == .collection
            ? String(localized: "Your collection is empty. Add words you like, or study all open words.")
            : String(localized: "No open words yet.")
    }

    private var volumeSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("VOLUME")
                    .font(MatopeFont.mono(9, bold: true))
                    .tracking(2)
                    .foregroundStyle(Paper.muted)
                Spacer()
                Picker("Study volume", selection: Binding(
                    get: { model.activeStudyVolume },
                    set: { model.study.focusedVolume = $0 }
                )) {
                    Text("All volumes").tag(nil as Int?)
                    ForEach(model.studyVolumeOptions, id: \.self) { volume in
                        Text("Vol. \(volume)").tag(Optional(volume))
                    }
                }
                .pickerStyle(.menu)
                .tint(Paper.ink)
            }
            Text("Focus on a volume while keeping your existing review schedule.")
                .font(MatopeFont.mono(10))
                .foregroundStyle(Paper.muted)
        }
    }

    private func optionsSection(_ study: StudyStore) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            option("WORDS") {
                Picker("Words", selection: Binding(get: { study.scope }, set: { study.setScope($0) })) {
                    ForEach(StudyScope.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            option("NEW WORDS PER SESSION") {
                Picker("New words per session", selection: Binding(get: { study.newPerSession },
                                                                   set: { study.setNewPerSession($0) })) {
                    ForEach(StudyStore.newOptions, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
            }
            option("REVIEWS PER SESSION, AT MOST") {
                Picker("Reviews per session", selection: Binding(get: { study.reviewsPerSession },
                                                                 set: { study.setReviewsPerSession($0) })) {
                    ForEach(StudyStore.reviewOptions, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
            }
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: Binding(get: { study.listeningEnabled }, set: { study.setListeningEnabled($0) })) {
                    Text("Sound")
                        .font(MatopeFont.serif(19))
                }
                .tint(Paper.ink)
                Text("Plays each new word, and some questions play their sentence for you to listen and pick. Turn off when you can't use sound.")
                    .font(MatopeFont.mono(10))
                    .foregroundStyle(Paper.muted)
            }
        }
    }

    private func option<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(MatopeFont.mono(9, bold: true))
                .tracking(2)
                .foregroundStyle(Paper.muted)
            content()
        }
    }

    private var moreWordsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(model.lockedCount) words are still locked. They join your study by themselves once they open.")
                .font(MatopeFont.serif(17, italic: true))
                .foregroundStyle(Paper.muted)
            HStack(spacing: 10) {
                if model.canWatchRewardedVideo {
                    Button {
                        model.watchRewardedVideo()
                    } label: {
                        Label("\(model.monetization.rewarded.wordsPerVideo) words free", systemImage: "play.rectangle")
                    }
                    .buttonStyle(StudyButtonStyle(fill: .clear, text: Paper.ink, outlined: true, compact: true))
                }
                Button("More Words") { showPaywall = true }
                    .buttonStyle(StudyButtonStyle(fill: .clear, text: Paper.ink, outlined: true, compact: true))
            }
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("HOW IT WORKS")
                .font(MatopeFont.mono(9, bold: true))
                .tracking(2)
                .foregroundStyle(Paper.muted)
            Text("First you meet the session's new words, one card at a time. Then each comes back in one of its example sentences with the word left out, mixed with words due for review. Read the translation underneath and pick the word that fits from four. Some questions play the sentence first, so you listen for the word. A word you miss comes back at the end. Each word you know returns after a longer gap: minutes, then a day, then days and weeks.")
                .font(MatopeFont.serif(17))
                .foregroundStyle(Paper.ink.opacity(0.85))
        }
    }
}

/// A big number over a small label, as on a museum wall card.
private struct StatBlock: View {
    let value: Int
    let label: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(MatopeFont.serif(44, relativeTo: .largeTitle))
                .contentTransition(.numericText())
            Text(label)
                .font(MatopeFont.mono(9, bold: true))
                .tracking(2)
                .foregroundStyle(Paper.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Full-width capsule button used across Study.
struct StudyButtonStyle: ButtonStyle {
    var fill: Color
    var text: Color
    var outlined = false
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(MatopeFont.mono(compact ? 11 : 13, bold: true))
            .tracking(compact ? 1 : 2)
            .foregroundStyle(text)
            .frame(maxWidth: compact ? nil : .infinity)
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.vertical, compact ? 10 : 17)
            .background(fill, in: Capsule())
            .overlay(Capsule().stroke(text.opacity(outlined ? 0.35 : 0), lineWidth: 1))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.35), value: configuration.isPressed)
    }
}
