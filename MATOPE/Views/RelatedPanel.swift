import SwiftUI

/// Pulled down from the top of the viewer: the words related to the one on
/// screen. Sound pairs (キラキラ / ギラギラ) come first, to hear side by side,
/// then the related words. Tap a word to go to it; swipe up or tap outside to close.
struct RelatedPanel: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia

    @State private var shown = false
    @State private var contentHeight: CGFloat = 0
    @State private var drag: CGFloat = 0

    var body: some View {
        let pairs = model.pairs(for: item)
        let partnerIDs = Set(pairs.map { $0.other(than: item).id })
        let others = model.relatedWords(for: item).filter { !partnerIDs.contains($0.id) }

        GeometryReader { geo in
            let cap = geo.size.height * 0.7
            ZStack(alignment: .top) {
                Color.black.opacity(shown ? 0.32 : 0)
                    .ignoresSafeArea()
                    .onTapGesture { close() }
                    .accessibilityLabel("Close related words")
                    .accessibilityAddTraits(.isButton)

                VStack(spacing: 0) {
                    ScrollView {
                        content(pairs: pairs, others: others)
                            .padding(.horizontal, 24)
                            .padding(.top, geo.safeAreaInsets.top + 18)
                            .padding(.bottom, 14)
                            .background(GeometryReader { inner in
                                Color.clear.preference(key: ContentHeightKey.self, value: inner.size.height)
                            })
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(max(contentHeight, 1), cap + geo.safeAreaInsets.top))
                    .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }

                    Capsule()
                        .fill(item.secondaryText.opacity(0.5))
                        .frame(width: 36, height: 4)
                        .padding(.top, 4)
                        .padding(.bottom, 12)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity)
                .background(item.background)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 28))
                .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
                .offset(y: shown ? min(drag, 0) : -(min(contentHeight, cap) + geo.safeAreaInsets.top + 40))
                .gesture(
                    DragGesture(minimumDistance: 12)
                        .onChanged { drag = $0.translation.height }
                        .onEnded { value in
                            if value.translation.height < -50 { close() } else {
                                withAnimation(.spring(duration: 0.3)) { drag = 0 }
                            }
                        }
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.42, bounce: 0.18)) { shown = true }
        }
        .accessibilityAction(.escape) { close() }
    }

    @ViewBuilder
    private func content(pairs: [SoundPair], others: [Onomatopoeia]) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(text: String(localized: "Related  ·  関連する語"), color: item.secondaryText)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(item.japanese)
                            .font(MatopeFont.display(item.typeface, size: 26))
                            .foregroundStyle(item.primaryText)
                            .lineLimit(1)
                        Text(item.romaji)
                            .font(MatopeFont.monoFixed(10))
                            .tracking(3)
                            .foregroundStyle(item.secondaryText)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button { close() } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 15, weight: .light))
                        .foregroundStyle(item.primaryText)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            RelatedWordsContent(item: item, pairs: pairs, others: others, labelsLoneList: false) {
                model.openRelated($0)
            }
        }
    }

    private func close() {
        withAnimation(.easeIn(duration: 0.22)) { shown = false }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 230_000_000)
            if model.relatedItem?.id == item.id { model.relatedItem = nil }
        }
    }
}

/// The word's sound pairs (to hear side by side), then its other related words
/// as small cards. Shown in the pull-down panel and in the meaning sheet;
/// `onOpen` decides what tapping a word does in each place.
struct RelatedWordsContent: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia
    let pairs: [SoundPair]
    let others: [Onomatopoeia]
    /// Label the list even when there's no sound pair above it (the panel's own
    /// header already says "Related", the meaning sheet's doesn't).
    var labelsLoneList = true
    let onOpen: (Onomatopoeia) -> Void

    /// Builds the lists the same way the panel does: pair partners aren't repeated below.
    init(item: Onomatopoeia, model: AppModel, onOpen: @escaping (Onomatopoeia) -> Void) {
        let pairs = model.pairs(for: item)
        let partnerIDs = Set(pairs.map { $0.other(than: item).id })
        self.init(item: item, pairs: pairs,
                  others: model.relatedWords(for: item).filter { !partnerIDs.contains($0.id) },
                  onOpen: onOpen)
    }

    init(item: Onomatopoeia, pairs: [SoundPair], others: [Onomatopoeia], labelsLoneList: Bool = true,
         onOpen: @escaping (Onomatopoeia) -> Void) {
        self.item = item
        self.pairs = pairs
        self.others = others
        self.labelsLoneList = labelsLoneList
        self.onOpen = onOpen
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if !pairs.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel(text: String(localized: "Compare  ·  聞き比べ"), color: item.secondaryText)
                    ForEach(pairs) { pair in
                        SoundPairPanel(pair: pair, ink: item.primaryText, muted: item.secondaryText) { locked in
                            onOpen(locked)
                        }
                    }
                }
            }

            if !others.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    if !pairs.isEmpty {
                        SectionLabel(text: String(localized: "Also related"), color: item.secondaryText)
                    } else if labelsLoneList {
                        SectionLabel(text: String(localized: "Related  ·  関連する語"), color: item.secondaryText)
                    }
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(others) { other in
                                Button { onOpen(other) } label: {
                                    RelatedWordTile(item: other, locked: !model.isUnlocked(other))
                                }
                                .buttonStyle(PressableTileStyle())
                                .accessibilityLabel(model.isUnlocked(other)
                                                    ? "\(other.japanese), \(other.primaryTranslation)"
                                                    : "\(other.japanese), locked")
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }
}

/// A related word as a small card in its own design.
private struct RelatedWordTile: View {
    let item: Onomatopoeia
    let locked: Bool

    var body: some View {
        VStack(spacing: 7) {
            ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                .frame(width: 60, height: 60)
                .blur(radius: locked ? 8 : 0)
            Text(item.japanese)
                .font(MatopeFont.display(item.typeface, size: 15))
                .foregroundStyle(item.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(locked ? String(localized: "LOCKED") : item.primaryTranslation)
                .font(locked ? MatopeFont.monoFixed(8, bold: true) : MatopeFont.serif(12, italic: true))
                .tracking(locked ? 2 : 0)
                .foregroundStyle(item.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(width: 108)
        .background(item.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(item.primaryText.opacity(0.18), lineWidth: 1))
    }
}

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
