import SwiftUI

/// Shows a word's illustration file if it exists, otherwise its placeholder art.
struct ArtworkView: View {
    let item: Onomatopoeia
    var artworkName: String?
    var maxPixel: CGFloat = ArtworkProvider.Size.page

    @State private var loaded: UIImage?

    private var name: String? { artworkName ?? item.primaryArtworkName }

    var body: some View {
        let provider = ArtworkProvider.shared
        let hasFile = provider.hasArtwork(named: name)
        let image = loaded ?? name.flatMap { provider.cachedImage(named: $0, maxPixel: maxPixel) }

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
        .task(id: "\(name ?? "")@\(Int(maxPixel))") {
            guard hasFile, let name, loaded == nil else { return }
            let result = await provider.image(named: name, maxPixel: maxPixel)
            withAnimation(.easeOut(duration: 0.2)) { loaded = result }
        }
    }
}
