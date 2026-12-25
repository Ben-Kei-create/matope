import SwiftUI

/// Favourites, presented like a small exhibition the person has curated.
struct CollectionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showSettings = false

    var body: some View {
        let found = model.store.favorites.compactMap { fav in
            model.library.item(id: fav.id).map { (item: $0, addedAt: fav.addedAt) }
        }
        let works = found.enumerated().map { index, entry in
            Work(number: found.count - index, item: entry.item, addedAt: entry.addedAt)
        }

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your Collection")
                            .font(MatopeFont.serif(40, relativeTo: .largeTitle))
                            .accessibilityAddTraits(.isHeader)
                        Text(works.isEmpty ? "AN EMPTY ROOM, FOR NOW" : "\(works.count) WORKS ON THE WALL")
                            .font(MatopeFont.mono(10, bold: true))
                            .tracking(3)
                            .foregroundStyle(Paper.muted)
                    }
                    .foregroundStyle(Paper.ink)

                    if works.isEmpty {
                        Text("Double-tap any artwork to keep it, or press and hold it and choose “Add to Favorites”. It will hang here.")
                            .font(MatopeFont.serif(20, italic: true))
                            .foregroundStyle(Paper.muted)
                            .padding(.top, 20)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], spacing: 30) {
                            ForEach(works) { work in
                                Button {
                                    model.open(work.item)
                                } label: {
                                    FramedWork(number: work.number, item: work.item, addedAt: work.addedAt)
                                }
                                .buttonStyle(PressableTileStyle())
                                .contextMenu {
                                    Button(role: .destructive) {
                                        model.toggleFavorite(work.item)
                                    } label: {
                                        Label("Remove from Favorites", systemImage: "heart.slash")
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Paper.background, for: .navigationBar)
        }
        .paperScreen()
        .sheet(isPresented: $showSettings) { SettingsView().environment(model) }
    }
}

private struct Work: Identifiable {
    let number: Int
    let item: Onomatopoeia
    let addedAt: Date
    var id: String { item.id }
}

/// A matted, framed print with a museum caption.
private struct FramedWork: View {
    let number: Int
    let item: Onomatopoeia
    let addedAt: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                item.background
                ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                    .padding(16)
            }
            .aspectRatio(0.8, contentMode: .fit)
            .padding(10)
            .background(Color.white)
            .shadow(color: .black.opacity(0.12), radius: 8, y: 4)

            VStack(alignment: .leading, spacing: 3) {
                Text(String(format: String(localized: "No. %02d"), number))
                    .font(MatopeFont.monoFixed(9, bold: true))
                    .tracking(2)
                    .foregroundStyle(Paper.muted)
                Text(item.japanese)
                    .font(MatopeFont.display(item.typeface, size: 17))
                    .foregroundStyle(Paper.ink)
                Text("\(item.romaji) — \(item.primaryTranslation)")
                    .font(MatopeFont.serif(14, italic: true))
                    .foregroundStyle(Paper.muted)
                    .lineLimit(1)
                Text(addedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(MatopeFont.monoFixed(8))
                    .foregroundStyle(Paper.muted.opacity(0.8))
            }
        }
    }
}
