import SwiftUI

/// Quiet catalogue switcher: Main, Dialects, Kango.
struct PackPickerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Collections")
                            .font(MatopeFont.serif(40, relativeTo: .largeTitle))
                            .accessibilityAddTraits(.isHeader)
                        Text("MAIN  ·  DIALECTS  ·  KANGO")
                            .font(MatopeFont.mono(10, bold: true))
                            .tracking(3)
                            .foregroundStyle(Paper.muted)
                    }
                    .foregroundStyle(Paper.ink)

                    ForEach(WordCollection.allCases) { collection in
                        packCard(collection)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
            .background(Paper.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
        }
        .paperScreen()
    }

    private func packCard(_ collection: WordCollection) -> some View {
        let items = model.library.items(in: collection)
        let selected = model.selectedCollection == collection
        let locked = collection.isSpecialty && items.contains { !model.purchases.isUnlocked($0) }
        let samples = Array(items.prefix(WordCollection.previewCount))

        return VStack(alignment: .leading, spacing: 14) {
            Button {
                model.setCollection(collection)
                dismiss()
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(collection.japaneseTitle)
                            .font(MatopeFont.japaneseText(13))
                            .foregroundStyle(Paper.muted)
                        Text(collection.title)
                            .font(MatopeFont.serif(28))
                            .foregroundStyle(Paper.ink)
                        Text(collection.subtitle)
                            .font(MatopeFont.mono(11))
                            .foregroundStyle(Paper.muted)
                    }
                    Spacer()
                    if selected {
                        Text("OPEN")
                            .font(MatopeFont.monoFixed(10, bold: true))
                            .tracking(2)
                            .foregroundStyle(Paper.ink)
                    } else if locked {
                        Image(systemName: "lock")
                            .font(.system(size: 13, weight: .light))
                            .foregroundStyle(Paper.muted)
                    }
                }
            }
            .buttonStyle(.plain)

            if collection.isSpecialty, !samples.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(samples) { item in
                            Button {
                                model.setCollection(collection)
                                model.open(item)
                                dismiss()
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack {
                                        item.background
                                        ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                                            .padding(8)
                                    }
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 3))
                                    Text(item.japanese)
                                        .font(MatopeFont.display(item.typeface, size: 12))
                                        .foregroundStyle(Paper.ink)
                                        .lineLimit(1)
                                        .frame(width: 72)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(item.japanese), \(item.romaji)")
                        }
                    }
                }
                .scrollIndicators(.hidden)

                if locked {
                    Button {
                        model.paywallPackID = collection.specialtyPackID
                        dismiss()
                        model.isPaywallPresented = true
                    } label: {
                        Text(collection == .dialect ? "Unlock the Dialect Pack" : "Unlock the Kango Pack")
                            .font(MatopeFont.mono(12, bold: true))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(Paper.background)
                            .background(Paper.ink, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Text(String(localized: "The first \(WordCollection.previewCount) words are open to try."))
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(Paper.muted)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6)
            .stroke(selected ? Paper.ink : Paper.rule, lineWidth: selected ? 1 : 1))
    }
}

/// Compact chips used on the gallery and study screens.
struct CollectionChipBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(WordCollection.allCases) { collection in
                    let selected = model.selectedCollection == collection
                    Button {
                        model.setCollection(collection)
                    } label: {
                        Text(collection.title)
                            .font(MatopeFont.mono(11, bold: selected))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .foregroundStyle(selected ? Paper.background : Paper.ink)
                            .background(selected ? Paper.ink : Color.clear, in: Capsule())
                            .overlay(Capsule().stroke(Paper.ink.opacity(selected ? 0 : 0.25), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// Small region / reading / phrase marks for pack words.
struct PackMetaLine: View {
    let item: Onomatopoeia
    var color: Color
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 6) {
            if let reading = item.displayReading {
                Text(reading)
                    .font(MatopeFont.japaneseText(compact ? 12 : 15))
                    .foregroundStyle(color.opacity(0.85))
            }
            if let region = item.displayRegion {
                Text(region)
                    .font(MatopeFont.mono(compact ? 9 : 10, bold: true))
                    .tracking(1.2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .overlay(Capsule().stroke(color.opacity(0.45), lineWidth: 1))
                    .foregroundStyle(color)
            }
            if let phrase = item.displayPhrase, !compact {
                Text(phrase)
                    .font(MatopeFont.serif(compact ? 13 : 16, italic: true))
                    .foregroundStyle(color.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
