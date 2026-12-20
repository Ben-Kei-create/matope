import SwiftUI

/// The exported image: a stand-alone print of one word, made to be posted.
/// Drawn on a 1080-pixel-wide canvas (rendered at scale 1).
struct ShareArtworkView: View {
    let item: Onomatopoeia
    let format: ShareFormat
    let artwork: UIImage?

    var body: some View {
        let size = format.pixelSize
        let isStory = format == .story
        let artSide: CGFloat = isStory ? 760 : 560
        let wordSize = displaySize(for: item.japanese, width: size.width - 200, maxSize: isStory ? 190 : 150)

        ZStack {
            item.background
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Group {
                    if let artwork {
                        Image(uiImage: artwork).resizable().scaledToFit()
                    } else {
                        PlaceholderArtwork(item: item)
                    }
                }
                .frame(width: artSide, height: artSide)
                Spacer().frame(height: isStory ? 90 : 46)
                Text(item.japanese)
                    .font(MatopeFont.display(item.typeface, size: wordSize))
                    .tracking(CGFloat(item.style?.tracking ?? 2) * 2.5)
                    .foregroundStyle(item.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer().frame(height: isStory ? 30 : 18)
                Text(item.romaji)
                    .font(MatopeFont.monoFixed(isStory ? 34 : 28))
                    .tracking(isStory ? 16 : 13)
                    .foregroundStyle(item.secondaryText)
                Spacer(minLength: 0)
                if isStory { Spacer(minLength: 0) }
            }
            .padding(.horizontal, 80)

            VStack {
                Spacer()
                HStack(alignment: .lastTextBaseline) {
                    Text("MATOPE")
                        .font(MatopeFont.monoFixed(isStory ? 26 : 22, bold: true))
                        .tracking(9)
                    Spacer()
                    if let meaning = item.meanings.first?.translation, !meaning.isEmpty {
                        Text(meaning)
                            .font(MatopeFont.serif(isStory ? 34 : 28, italic: true))
                    }
                }
                .foregroundStyle(item.secondaryText.opacity(0.85))
                .padding(.horizontal, 64)
                .padding(.bottom, isStory ? 110 : 56)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
