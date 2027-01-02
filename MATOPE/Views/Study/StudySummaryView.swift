import SwiftUI

/// End of a session: how it went, which words are worth another look,
/// and when the next one comes back. No points, no streak.
struct StudySummaryView: View {
    @Environment(AppModel.self) private var model
    let session: StudySession
    let onDone: () -> Void
    let onKeepGoing: () -> Void
    let onPracticeMissed: ([String]) -> Void

    var body: some View {
        let missed = StudySession.practiceItems(ids: session.missedIDs, available: model.studyPool)
        let moreToDo = !session.isPractice
            && (!model.studyDueItems().isEmpty || !model.studyNewItems.isEmpty)

        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(session.isPractice ? "Practice done" : "Session complete")
                            .font(MatopeFont.serif(40, relativeTo: .largeTitle))
                            .accessibilityAddTraits(.isHeader)
                        Text(session.isPractice ? "THE SCHEDULE WAS LEFT AS IT WAS" : "EVERY ANSWER IS SAVED")
                            .font(MatopeFont.mono(10, bold: true))
                            .tracking(3)
                            .foregroundStyle(Paper.muted)
                    }

                    HStack(alignment: .top, spacing: 0) {
                        stat("\(session.answeredCount)", "WORDS")
                        stat(session.accuracy.map { "\(Int(($0 * 100).rounded()))%" } ?? "–", "RIGHT FIRST TIME")
                        if !session.isPractice {
                            stat("\(session.newWordCount)", "NEW")
                        }
                    }

                    if !missed.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("WORTH ANOTHER LOOK")
                                .font(MatopeFont.mono(9, bold: true))
                                .tracking(2)
                                .foregroundStyle(Paper.muted)
                            ForEach(missed) { item in
                                Button {
                                    model.isStudyPresented = false
                                    model.open(item)
                                } label: {
                                    MissedRow(item: item)
                                }
                                .buttonStyle(PressableTileStyle())
                            }
                            Text("Tap a word to see it in the viewer.")
                                .font(MatopeFont.mono(10))
                                .foregroundStyle(Paper.muted)
                        }
                    }

                    if !session.isPractice, let next = session.nextDue {
                        Text("The next word comes back \(next.formatted(.relative(presentation: .named))).")
                            .font(MatopeFont.serif(19, italic: true))
                            .foregroundStyle(Paper.muted)
                    }
                }
                .foregroundStyle(Paper.ink)
                .padding(.horizontal, 24)
                .padding(.top, 36)
                .padding(.bottom, 24)
            }

            VStack(spacing: 10) {
                Button("Done", action: onDone)
                    .buttonStyle(StudyButtonStyle(fill: Paper.ink, text: Paper.background))
                if !missed.isEmpty {
                    Button("Practice missed words · \(missed.count)") {
                        onPracticeMissed(missed.map(\.id))
                    }
                    .buttonStyle(StudyButtonStyle(fill: .clear, text: Paper.ink, outlined: true))
                    Text("Extra practice leaves your review schedule unchanged.")
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(Paper.muted)
                        .multilineTextAlignment(.center)
                }
                if moreToDo {
                    Button("Keep Going", action: onKeepGoing)
                        .buttonStyle(StudyButtonStyle(fill: .clear, text: Paper.ink, outlined: true))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .background(Paper.background.ignoresSafeArea())
    }

    private func stat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(MatopeFont.serif(44, relativeTo: .largeTitle))
            Text(label)
                .font(MatopeFont.mono(9, bold: true))
                .tracking(2)
                .foregroundStyle(Paper.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A missed word as a small swatch in its own colours.
private struct MissedRow: View {
    let item: Onomatopoeia

    var body: some View {
        HStack(spacing: 14) {
            Text(item.japanese)
                .font(MatopeFont.display(item.typeface, size: 20))
                .foregroundStyle(item.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 104, height: 52)
                .background(item.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.romaji)
                    .font(MatopeFont.mono(11, bold: true))
                    .tracking(1)
                    .foregroundStyle(Paper.ink)
                Text(item.primaryTranslation)
                    .font(MatopeFont.serif(17, italic: true))
                    .foregroundStyle(Paper.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 13, weight: .light))
                .foregroundStyle(Paper.muted)
        }
        .contentShape(Rectangle())
    }
}
