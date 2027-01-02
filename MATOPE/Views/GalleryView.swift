import SwiftUI

/// Museum-catalogue grid of every word, with category filter, search and shuffle.
struct GalleryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var gallery = GalleryViewModel()
    @State private var showPaywall = false
    @State private var showSettings = false
    @State private var showPairs = false
    @State private var showPassport = false

    var body: some View {
        let results = gallery.results(from: model.library, collection: model.selectedCollection)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: gallery.columns)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header(count: results.count)
                    CollectionChipBar()
                        .padding(.horizontal, 20)
                    passportEntry
                    categoryBar
                    if results.isEmpty {
                        VStack(spacing: 14) {
                            Text(gallery.query.isEmpty
                                 ? "No words in this category yet."
                                 : "Nothing matches “\(gallery.query)”.")
                                .font(MatopeFont.serif(20, italic: true))
                                .foregroundStyle(Paper.muted)
                                .multilineTextAlignment(.center)
                            Button("Show All Words") {
                                gallery.query = ""
                                gallery.selectedCategoryID = nil
                            }
                            .font(MatopeFont.mono(12, bold: true))
                            .foregroundStyle(Paper.ink)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    } else {
                        LazyVGrid(columns: columns, spacing: 22) {
                            ForEach(results) { item in
                                Button {
                                    select(item)
                                } label: {
                                    GalleryTile(item: item,
                                                compact: gallery.columns == 3,
                                                locked: !model.isUnlocked(item),
                                                favorite: model.store.isFavorite(item.id),
                                                seen: model.store.viewedIDs.contains(item.id))
                                }
                                .buttonStyle(PressableTileStyle())
                            }
                        }
                        .padding(.horizontal, 20)
                        .animation(.easeInOut(duration: 0.3), value: results.map(\.id))
                    }
                }
                .padding(.bottom, 40)
            }
            .background(Paper.background)
            .searchable(text: $gallery.query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "キラキラ, kira kira, sparkling")
            .toolbar { toolbar }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
        }
        .paperScreen()
        .onAppear {
            // Opened from a category chip on a word's meaning page.
            if let category = model.galleryCategoryRequest {
                gallery.selectedCategoryID = category
                model.galleryCategoryRequest = nil
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView().environment(model) }
        .sheet(isPresented: $showSettings) { SettingsView().environment(model) }
        .sheet(isPresented: $showPairs) { SoundPairsView().environment(model) }
        .sheet(isPresented: $showPassport) { CollectionPassportView().environment(model) }
    }

    private func header(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("The Gallery")
                .font(MatopeFont.serif(40, relativeTo: .largeTitle))
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(Paper.ink)
            Text(String(localized: "\(count) WORKS")
                 + "  ·  " + model.selectedCollection.title.uppercased()
                 + (model.library.isSample ? String(localized: "  ·  SAMPLE SET") : ""))
                .font(MatopeFont.mono(10, bold: true))
                .tracking(3)
                .foregroundStyle(Paper.muted)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var passportEntry: some View {
        Button {
            showPassport = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "seal")
                    .font(.system(size: 24, weight: .light))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Collection Passport").font(MatopeFont.serif(20))
                    Text("Collect words. Learn their meanings.")
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(Paper.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12))
            }
            .foregroundStyle(Paper.ink)
            .padding(14)
            .overlay(Rectangle().stroke(Paper.ink.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
    }

    private var categoryBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(title: "All", selected: gallery.selectedCategoryID == nil) {
                    gallery.selectedCategoryID = nil
                }
                ForEach(model.library.categories) { category in
                    chip(title: category.name, selected: gallery.selectedCategoryID == category.id) {
                        gallery.selectedCategoryID = gallery.selectedCategoryID == category.id ? nil : category.id
                    }
                }
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
    }

    private func chip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(MatopeFont.mono(11, bold: selected))
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .foregroundStyle(selected ? Paper.background : Paper.ink)
                .background(selected ? Paper.ink : Color.clear, in: Capsule())
                .overlay(Capsule().stroke(Paper.ink.opacity(selected ? 0 : 0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel("Close")
        }
        ToolbarItem(placement: .principal) {
            Text("MATOPE").font(MatopeFont.monoFixed(12, bold: true)).tracking(4)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                gallery.reshuffle()
            } label: {
                Image(systemName: "shuffle")
            }
            .accessibilityLabel("Shuffle")
            Menu {
                Picker("Arrange", selection: $gallery.arrangement) {
                    ForEach(GalleryViewModel.Arrangement.allCases) { Text($0.title).tag($0) }
                }
                Picker("Columns", selection: $gallery.columns) {
                    Text("2 columns").tag(2)
                    Text("3 columns").tag(3)
                }
                Divider()
                Button {
                    if let item = model.randomItem() { model.open(item) }
                } label: {
                    Label("Surprise Me", systemImage: "dice")
                }
                Button {
                    showPairs = true
                } label: {
                    Label("Sound Pairs", systemImage: "rectangle.split.2x1")
                }
                Button {
                    showPaywall = true
                } label: {
                    Label(model.paywallEntryTitle, systemImage: "plus.square.on.square")
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .accessibilityLabel("More")
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel("Settings")
        }
    }

    private func select(_ item: Onomatopoeia) {
        if model.isUnlocked(item) {
            model.open(item)
        } else {
            model.unlockFocusID = item.id
            model.paywallPackID = item.collection.specialtyPackID
            showPaywall = true
        }
    }
}

struct GalleryTile: View {
    let item: Onomatopoeia
    var compact = false
    var locked = false
    var favorite = false
    var seen = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                item.background
                ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                    .padding(compact ? 12 : 18)
                    .blur(radius: locked ? 10 : 0)
                if locked {
                    Image(systemName: "lock")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(item.primaryText)
                        .padding(8)
                } else if favorite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(item.primaryText.opacity(0.8))
                        .padding(8)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 3))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.japanese)
                        .font(MatopeFont.display(item.typeface, size: compact ? 14 : 18))
                        .foregroundStyle(Paper.ink)
                        .lineLimit(1)
                    if !seen && !locked {
                        // Not yet viewed: a small dot in the word's own colour.
                        Circle()
                            .fill(item.background)
                            .overlay(Circle().stroke(Paper.ink.opacity(0.25), lineWidth: 0.5))
                            .frame(width: 6, height: 6)
                            .accessibilityLabel("New")
                    }
                }
                if let reading = item.displayReading {
                    Text(reading)
                        .font(MatopeFont.japaneseText(compact ? 10 : 12))
                        .foregroundStyle(Paper.muted)
                        .lineLimit(1)
                }
                Text(item.romaji)
                    .font(MatopeFont.monoFixed(compact ? 8 : 9))
                    .tracking(2)
                    .foregroundStyle(Paper.muted)
                    .lineLimit(1)
                if let region = item.displayRegion {
                    Text(region)
                        .font(MatopeFont.monoFixed(compact ? 8 : 9))
                        .foregroundStyle(Paper.muted)
                        .lineLimit(1)
                }
                if !item.primaryTranslation.isEmpty {
                    // Shows why an English search found this word.
                    Text(item.primaryTranslation)
                        .font(MatopeFont.serif(compact ? 12 : 14, italic: true))
                        .foregroundStyle(Paper.muted)
                        .lineLimit(1)
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(item.japanese), \(item.romaji), \(item.primaryTranslation)" + (locked ? String(localized: ", locked") : "") + (!seen && !locked ? String(localized: ", new") : "")))
        .accessibilityAddTraits(.isButton)
    }
}

/// Tiles sink slightly under the finger, like pressing a print on a table.
struct PressableTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.35), value: configuration.isPressed)
    }
}
