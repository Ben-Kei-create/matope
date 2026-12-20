import SwiftUI

/// Opened with an upward swipe: meaning, nuance, example and category.
struct DetailView: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia

    var body: some View {
        let primary = item.primaryText
        let secondary = item.secondaryText

        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header(primary: primary, secondary: secondary)

                ForEach(Array(item.meanings.enumerated()), id: \.offset) { index, meaning in
                    MeaningBlock(index: index, count: item.meanings.count, meaning: meaning,
                                 primary: primary, secondary: secondary)
                }

                if !item.categoryIds.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Category", color: secondary)
                        FlowChips(labels: item.categoryIds.map { model.library.category(id: $0)?.name ?? $0 },
                                  color: primary)
                    }
                }

                let related = item.relatedIds.compactMap { model.library.item(id: $0) }
                if !related.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel(text: "Related", color: secondary)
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
    }

    private func header(primary: Color, secondary: Color) -> some View {
        HStack(alignment: .center, spacing: 20) {
            ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                .frame(width: 104, height: 104)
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
                    Button {
                        model.toggleFavorite(item)
                    } label: {
                        Image(systemName: model.store.isFavorite(item.id) ? "heart.fill" : "heart")
                    }
                    .accessibilityLabel(model.store.isFavorite(item.id) ? "Remove from Favorites" : "Add to Favorites")
                }
                .foregroundStyle(primary)
                .padding(.top, 4)
            }
        }
    }

    private func openRelated(_ other: Onomatopoeia) {
        guard model.purchases.isUnlocked(other) else {
            model.detailItem = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                model.isPaywallPresented = true
            }
            return
        }
        model.jump(to: other.id)
        model.detailItem = other
    }
}

private struct MeaningBlock: View {
    let index: Int
    let count: Int
    let meaning: Meaning
    let primary: Color
    let secondary: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: count > 1 ? String(format: "Meaning %02d", index + 1) : "Meaning", color: secondary)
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
                VStack(alignment: .leading, spacing: 6) {
                    Text(meaning.exampleJapanese)
                        .font(MatopeFont.japaneseText(18))
                        .foregroundStyle(primary)
                    Text(meaning.exampleEnglish)
                        .font(MatopeFont.serif(18, italic: true))
                        .foregroundStyle(secondary)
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

private struct FlowChips: View {
    let labels: [String]
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            ForEach(labels, id: \.self) { label in
                Text(label)
                    .font(MatopeFont.mono(11))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .overlay(Capsule().stroke(color.opacity(0.5), lineWidth: 1))
                    .foregroundStyle(color)
            }
        }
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
