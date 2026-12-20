import SwiftUI

/// Stand-in shown until a word's illustration file exists.
///
/// The same quiet mark for every word. It takes the word's own text colours,
/// so it still sits inside each word's palette; backgrounds, type and colour
/// stay fully per word. Real artwork goes in Resources/Artwork/ (transparent
/// PNG/WebP), prompts in ArtworkPrompts/prompts.md.
struct PlaceholderArtwork: View {
    let item: Onomatopoeia

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Circle()
                    .stroke(item.secondaryText.opacity(0.45), lineWidth: max(1, side * 0.006))
                    .frame(width: side * 0.72, height: side * 0.72)
                Circle()
                    .fill(item.secondaryText.opacity(0.14))
                    .frame(width: side * 0.5, height: side * 0.5)
                Circle()
                    .fill(item.primaryText.opacity(0.85))
                    .frame(width: side * 0.07, height: side * 0.07)
                    .offset(x: side * 0.14, y: -side * 0.14)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
    }
}
