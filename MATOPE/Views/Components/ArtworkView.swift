import SwiftUI

/// Shows a word's illustration file if it exists, otherwise its placeholder art.
struct ArtworkView: View {
    let item: Onomatopoeia
    var artworkName: String?
    var maxPixel: CGFloat = ArtworkProvider.Size.page

    /// The image loaded for `key`. Kept with its key so that, when this view is
    /// reused for another word or size, the old picture is never shown.
    @State private var loaded: Loaded?

    private struct Loaded {
        let key: String
        let image: UIImage
    }

    private var name: String? { artworkName ?? item.primaryArtworkName }
    private var key: String { "\(name ?? "")@\(Int(maxPixel))" }

    var body: some View {
        let provider = ArtworkProvider.shared
        let hasFile = provider.hasArtwork(named: name)
        let current = loaded?.key == key ? loaded?.image : nil
        let image = current ?? name.flatMap { provider.cachedImage(named: $0, maxPixel: maxPixel) }

        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .transition(.opacity)
            } else if !hasFile {
                PlaceholderArtwork(item: item)
            } else {
                Color.clear
            }
        }
        .task(id: key) {
            let requested = key
            guard hasFile, let name, loaded?.key != requested else { return }
            let result = await provider.image(named: name, maxPixel: maxPixel)
            guard !Task.isCancelled, let result else { return }
            withAnimation(.easeOut(duration: 0.2)) { loaded = Loaded(key: requested, image: result) }
        }
    }
}
