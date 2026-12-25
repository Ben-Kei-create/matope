import SwiftUI

/// Opened with an upward swipe: meaning, nuance, example and category.
struct DetailView: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia

    /// The share sheet opens from here: a second sheet can't come from RootView
    /// while this one is up.
    @State private var shareImage: ShareImage?
    @State private var heartToken = 0

    var body: some View {
        let primary = item.primaryText
        let secondary = item.secondaryText

        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header(primary: primary, secondary: secondary)

                ForEach(Array(item.meanings.enumerated()), id: \.offset) { index, meaning in
                    MeaningBlock(item: item, index: index, count: item.meanings.count, meaning: meaning,
                                 primary: primary, secondary: secondary)
                }

                let pairs = model.pairs(for: item)
                if !pairs.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(text: String(localized: "Compare  ·  聞き比べ"), color: secondary)
                        ForEach(pairs) { pair in
                            SoundPairPanel(pair: pair, ink: primary, muted: secondary) { locked in
                                // The store opens once this sheet has finished closing.
                                model.unlockFocusID = locked.id
                                model.dismissDetail(then: .paywall)
                            }
                        }
                    }
                }

                if !item.categoryIds.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: String(localized: "Category"), color: secondary)
                        FlowLayout(spacing: 8, lineSpacing: 8) {
                            ForEach(item.categoryIds, id: \.self) { id in
                                Button {
                                    model.dismissDetail(then: .gallery(categoryID: id))
                                } label: {
                                    CategoryChip(label: model.library.category(id: id)?.name ?? id, color: primary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Shows every word in this category")
                            }
                        }
                    }
                }

                let related = item.relatedIds.compactMap { model.library.item(id: $0) }
                if !related.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: String(localized: "Related"), color: secondary)
                        ScrollView(.horizontal) {
                            HStack(spacing: 12) {
                                ForEach(related) { other in
                                    RelatedCard(item: other)
                                        .onTapGesture { openRelated(other) }
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 34)
            .padding(.bottom, 48)
        }
        .scrollIndicators(.hidden)
        .background(item.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(item.background)
        .presentationCornerRadius(28)
        .sheet(item: $shareImage) { share in
            ActivityView(items: share.activityItems)
                .presentationDetents([.medium, .large])
                .ignoresSafeArea()
        }
    }

    private func header(primary: Color, secondary: Color) -> some View {
        HStack(alignment: .center, spacing: 20) {
            ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                .frame(width: 104, height: 104)
                .overlay { HeartPop(token: heartToken, color: primary).scaleEffect(0.6) }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    model.favoriteByDoubleTap(item)
                    heartToken += 1
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(item.japanese)
                    .font(MatopeFont.display(item.typeface, size: 40))
                    .foregroundStyle(primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(item.romaji)
                    .font(MatopeFont.monoFixed(12))
                    .tracking(4)
                    .foregroundStyle(secondary)
                HStack(spacing: 18) {
                    Button {
                        model.speak(item)
                    } label: {
                        Label("Listen", systemImage: "speaker.wave.2")
                            .font(MatopeFont.mono(12, bold: true))
                    }
                    if WordHaptics.isSupported && model.store.hapticsEnabled {
                        Button {
                            model.feel(item, force: true)
                        } label: {
                            Image(systemName: "hand.tap")
                        }
                        .accessibilityLabel("Feel")
                        .accessibilityHint("Plays this word's vibration")
                    }
                    Button {
                        model.toggleFavorite(item)
                    } label: {
                        Image(systemName: model.store.isFavorite(item.id) ? "heart.fill" : "heart")
                    }
                    .accessibilityLabel(model.store.isFavorite(item.id) ? "Remove from Favorites" : "Add to Favorites")
                    // One tap shares the square image; hold for the story size or to save.
                    Button {
                        shareImage = model.makeShareImage(item, format: .square)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .contextMenu {
                        ForEach(ShareFormat.allCases) { format in
                            Button {
                                shareImage = model.makeShareImage(item, format: format)
                            } label: {
                                Label("Share \(format.title)", systemImage: "square.and.arrow.up")
                            }
                        }
                        Divider()
                        ForEach(ShareFormat.allCases) { format in
                            Button {
                                model.save(item, format: format)
                            } label: {
                                Label("Save \(format.title)", systemImage: "square.and.arrow.down")
                            }
                        }
                    }
                    .accessibilityLabel("Share the artwork")
                    .accessibilityHint("Touch and hold for more sizes or to save it")
                }
                .foregroundStyle(primary)
                .padding(.top, 4)
            }
        }
    }

    private func openRelated(_ other: Onomatopoeia) {
        guard model.isUnlocked(other) else {
            // The store opens once this sheet has finished closing.
            model.unlockFocusID = other.id
            model.dismissDetail(then: .paywall)
            return
        }
        model.jump(to: other.id)
        model.detailItem = other
    }
}

private struct MeaningBlock: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia
    let index: Int
    let count: Int
    let meaning: Meaning
    let primary: Color
    let secondary: Color

    /// This meaning's own artwork, when it has one that differs from the header's.
    private var ownArtwork: String? {
        guard let name = meaning.artwork, name != item.primaryArtworkName else { return nil }
        return name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: count > 1 ? String(format: String(localized: "Meaning %02d"), index + 1) : String(localized: "Meaning"), color: secondary)
            if let ownArtwork {
                ArtworkView(item: item, artworkName: ownArtwork, maxPixel: ArtworkProvider.Size.thumbnail)
                    .frame(width: 132, height: 132)
                    .accessibilityHidden(true)
            }
            Text(meaning.translation)
                .font(MatopeFont.serif(36, relativeTo: .largeTitle))
                .foregroundStyle(primary)
            if !meaning.description.isEmpty {
                Text(meaning.description)
                    .font(MatopeFont.serif(19, relativeTo: .body))
                    .foregroundStyle(primary.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !meaning.exampleJapanese.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(meaning.exampleJapanese)
                            .font(MatopeFont.japaneseText(18))
                            .foregroundStyle(primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !meaning.exampleRomaji.isEmpty {
                            Text(meaning.exampleRomaji)
                                .font(MatopeFont.mono(11))
                                .foregroundStyle(secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(meaning.exampleEnglish)
                            .font(MatopeFont.serif(18, italic: true))
                            .foregroundStyle(secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Button {
                        model.speakExample(of: item, meaningIndex: index)
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 15, weight: .light))
                            .foregroundStyle(primary)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Listen to the example")
                }
                .padding(.leading, 14)
                .overlay(alignment: .leading) {
                    Rectangle().fill(secondary.opacity(0.6)).frame(width: 1.5)
                }
                .padding(.top, 4)
            }
        }
    }
}

struct SectionLabel: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text.uppercased())
            .font(MatopeFont.mono(10, bold: true))
            .tracking(3)
            .foregroundStyle(color)
    }
}

private struct CategoryChip: View {
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 8, weight: .semibold))
                .opacity(0.6)
        }
        .font(MatopeFont.mono(11))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .overlay(Capsule().stroke(color.opacity(0.5), lineWidth: 1))
        .foregroundStyle(color)
        .contentShape(Capsule())
    }
}

/// Lays children out in rows and wraps to the next line when a row is full,
/// so long category names and large Dynamic Type never run off the edge.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                      proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += min(size.width, bounds.width) + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let measured = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            let itemWidth = min(measured.width, maxWidth)
            let needed = row.indices.isEmpty ? itemWidth : row.width + spacing + itemWidth
            if !row.indices.isEmpty && needed > maxWidth {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? itemWidth : row.width + spacing + itemWidth
            row.height = max(row.height, measured.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

private struct RelatedCard: View {
    let item: Onomatopoeia

    var body: some View {
        VStack(spacing: 8) {
            ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                .frame(width: 64, height: 64)
            Text(item.japanese)
                .font(MatopeFont.display(item.typeface, size: 15))
                .foregroundStyle(item.primaryText)
        }
        .padding(12)
        .frame(width: 104)
        .background(item.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(item.primaryText.opacity(0.15), lineWidth: 1))
    }
}
