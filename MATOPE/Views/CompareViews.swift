import SwiftUI

/// Two words side by side, each in its own design, with what the marks change.
/// Tap a word to hear and feel it; "Play both" plays the lighter word, then the marked one.
struct SoundPairPanel: View {
    @Environment(AppModel.self) private var model
    let pair: SoundPair
    /// Text colour of the screen the panel sits on.
    let ink: Color
    let muted: Color
    /// Called when a locked word is tapped (opens the store).
    var onLocked: (Onomatopoeia) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                card(pair.light)
                Text(pair.shift.marks)
                    .font(MatopeFont.japaneseText(18))
                    .foregroundStyle(muted)
                    .accessibilityHidden(true)
                card(pair.marked)
            }
            Text(pair.shift.explanation)
                .font(MatopeFont.serif(16, italic: true))
                .foregroundStyle(ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            if bothOpen {
                Button {
                    model.playBoth(pair)
                } label: {
                    Label("Play both", systemImage: "play")
                        .font(MatopeFont.mono(11, bold: true))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .overlay(Capsule().stroke(ink.opacity(0.4), lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Plays \(pair.light.japanese), then \(pair.marked.japanese)")
            }
        }
    }

    private var bothOpen: Bool {
        model.isUnlocked(pair.light) && model.isUnlocked(pair.marked)
    }

    private func card(_ item: Onomatopoeia) -> some View {
        let locked = !model.isUnlocked(item)
        return Button {
            if locked { onLocked(item) } else { model.hearAndFeel(item) }
        } label: {
            SoundPairCard(item: item, locked: locked)
        }
        .buttonStyle(PressableTileStyle())
        .accessibilityLabel(locked ? "\(item.japanese), locked" : "\(item.japanese), \(item.primaryTranslation)")
        .accessibilityHint(locked ? "Opens the store" : "Plays the word")
    }
}

/// One word as a small artwork card in its own colours and typeface.
struct SoundPairCard: View {
    let item: Onomatopoeia
    var locked = false

    var body: some View {
        VStack(spacing: 6) {
            ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                .frame(width: 58, height: 58)
                .blur(radius: locked ? 8 : 0)
            Text(item.japanese)
                .font(MatopeFont.display(item.typeface, size: 20))
                .foregroundStyle(item.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(locked ? String(localized: "LOCKED") : item.primaryTranslation)
                .font(locked ? MatopeFont.monoFixed(9, bold: true) : MatopeFont.serif(13, italic: true))
                .tracking(locked ? 2 : 0)
                .foregroundStyle(item.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(item.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(item.primaryText.opacity(0.15), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            if locked {
                Image(systemName: "lock")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(item.primaryText)
                    .padding(8)
            }
        }
    }
}

/// Every pair in the app, from the gallery's menu.
struct SoundPairsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sound Pairs")
                            .font(MatopeFont.serif(40, relativeTo: .largeTitle))
                            .foregroundStyle(Paper.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("聞き比べ  ·  \(model.soundPairs.count) PAIRS")
                            .font(MatopeFont.mono(10, bold: true))
                            .tracking(3)
                            .foregroundStyle(Paper.muted)
                        Text("Two small marks, ゛ and ゜, change how a word feels. Tap each word to hear and feel it.")
                            .font(MatopeFont.serif(18, italic: true))
                            .foregroundStyle(Paper.muted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                    }
                    if model.soundPairs.isEmpty {
                        Text("No pairs yet.")
                            .font(MatopeFont.serif(20, italic: true))
                            .foregroundStyle(Paper.muted)
                    }
                    ForEach(model.soundPairs) { pair in
                        SoundPairPanel(pair: pair, ink: Paper.ink, muted: Paper.muted) { item in
                            model.unlockFocusID = item.id
                            model.ensureAdsPrepared()
                            showPaywall = true
                        }
                        Rectangle().fill(Paper.rule).frame(height: 1)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
            .background(Paper.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
                ToolbarItem(placement: .principal) {
                    Text("MATOPE").font(MatopeFont.monoFixed(12, bold: true)).tracking(4)
                }
            }
        }
        .paperScreen()
        .sheet(isPresented: $showPaywall) { PaywallView().environment(model) }
    }
}
