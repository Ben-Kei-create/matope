import SwiftUI

/// One word as one artwork: illustration, Japanese, romaji. Nothing else.
struct ArtworkPageView: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia
    let topInset: CGFloat
    let bottomInset: CGFloat

    @State private var playCount = 0

    var body: some View {
        let locked = !model.purchases.isUnlocked(item)

        GeometryReader { geo in
            let width = geo.size.width
            let usable = max(geo.size.height - topInset - bottomInset, 200)
            let artSide = min(width * 0.8, usable * 0.56)
            let wordSize = displaySize(for: item.japanese, width: width - 56, maxSize: 78)

            composition(width: width, artSide: artSide, wordSize: wordSize, locked: locked)
                .padding(.top, topInset)
                .padding(.bottom, bottomInset)
                .frame(width: width, height: geo.size.height)
        }
        .background(item.background)
    }

    // MARK: Layouts — chosen per word in JSON (style.layout)

    @ViewBuilder
    private func composition(width: CGFloat, artSide: CGFloat, wordSize: CGFloat, locked: Bool) -> some View {
        switch item.layout {
        case .center:
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                artwork(side: artSide, locked: locked)
                Spacer().frame(height: 34)
                word(size: wordSize, locked: locked)
                Spacer().frame(height: 12)
                romaji
                Spacer(minLength: 0)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)

        case .left:
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                artwork(side: artSide * 0.92, locked: locked)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Spacer().frame(height: 40)
                word(size: wordSize * 0.95, locked: locked)
                Spacer().frame(height: 10)
                romaji
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 30)
            .frame(maxWidth: .infinity, alignment: .leading)

        case .overlap:
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ZStack(alignment: .bottom) {
                    artwork(side: artSide, locked: locked)
                    word(size: wordSize * 1.1, locked: locked)
                        .offset(y: wordSize * 0.5)
                }
                Spacer().frame(height: wordSize * 0.5 + 16)
                romaji
                Spacer(minLength: 0)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)

        case .low:
            VStack(spacing: 0) {
                Spacer().frame(height: 12)
                artwork(side: artSide * 1.05, locked: locked)
                Spacer(minLength: 24)
                word(size: wordSize, locked: locked)
                Spacer().frame(height: 12)
                romaji
                Spacer().frame(height: 20)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Pieces

    private func artwork(side: CGFloat, locked: Bool) -> some View {
        ArtworkView(item: item)
            .frame(width: side, height: side)
            .blur(radius: locked ? 22 : 0)
            .overlay {
                if locked { LockBadge(item: item) }
            }
            .keyframeAnimator(initialValue: Pulse(), trigger: playCount) { content, value in
                content
                    .scaleEffect(value.scale)
                    .rotationEffect(.degrees(value.angle))
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    SpringKeyframe(1.06, duration: 0.16, spring: Spring(duration: 0.25, bounce: 0.3))
                    SpringKeyframe(1.0, duration: 0.5, spring: Spring(duration: 0.5, bounce: 0.5))
                }
                KeyframeTrack(\.angle) {
                    CubicKeyframe(-2.5, duration: 0.09)
                    CubicKeyframe(2.0, duration: 0.12)
                    CubicKeyframe(0, duration: 0.25)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { tapped(locked: locked) }
            .contextMenu { menu(locked: locked) }
            .accessibilityLabel(locked ? "Locked artwork" : "Artwork for \(item.romaji)")
            .accessibilityAddTraits(.isButton)
    }

    private func word(size: CGFloat, locked: Bool) -> some View {
        Text(item.japanese)
            .font(MatopeFont.display(item.typeface, size: size))
            .tracking(CGFloat(item.style?.tracking ?? 2))
            .foregroundStyle(item.primaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .keyframeAnimator(initialValue: Pulse(), trigger: playCount) { content, value in
                content.scaleEffect(1 + (value.scale - 1) * 0.6)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    SpringKeyframe(1.08, duration: 0.14)
                    SpringKeyframe(1.0, duration: 0.45, spring: Spring(duration: 0.45, bounce: 0.55))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { tapped(locked: locked) }
            .contextMenu { menu(locked: locked) }
            .accessibilityLabel(item.japanese)
            .accessibilityHint("Plays the pronunciation")
    }

    private var romaji: some View {
        Text(item.romaji)
            .font(MatopeFont.monoFixed(13))
            .tracking(5)
            .foregroundStyle(item.secondaryText)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func menu(locked: Bool) -> some View {
        if locked {
            Button {
                model.isPaywallPresented = true
            } label: {
                Label("Unlock More Words", systemImage: "lock.open")
            }
        } else {
            let isFavorite = model.store.isFavorite(item.id)
            Button {
                model.toggleFavorite(item)
            } label: {
                Label(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                      systemImage: isFavorite ? "heart.slash" : "heart")
            }
            Menu {
                ForEach(ShareFormat.allCases) { format in
                    Button(format.title) { model.share(item, format: format) }
                }
            } label: {
                Label("Share Artwork", systemImage: "square.and.arrow.up")
            }
            Menu {
                ForEach(ShareFormat.allCases) { format in
                    Button(format.title) { model.save(item, format: format) }
                }
            } label: {
                Label("Save Image", systemImage: "square.and.arrow.down")
            }
        }
    }

    private func tapped(locked: Bool) {
        if locked {
            model.isPaywallPresented = true
        } else {
            playCount += 1
            model.speak(item)
        }
    }
}

private struct Pulse {
    var scale: Double = 1
    var angle: Double = 0
}

private struct LockBadge: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "lock")
                .font(.system(size: 20, weight: .light))
            if let pack = item.packId.flatMap({ model.monetization.pack(id: $0) }) {
                Text(pack.name.uppercased())
                    .font(MatopeFont.monoFixed(10, bold: true))
                    .tracking(2)
            }
        }
        .foregroundStyle(item.primaryText)
        .padding(16)
        .background(item.background.opacity(0.55), in: Circle())
    }
}
