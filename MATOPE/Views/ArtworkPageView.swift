import SwiftUI

/// One word as one artwork: illustration, Japanese, romaji. Nothing else.
struct ArtworkPageView: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia
    let topInset: CGFloat
    let bottomInset: CGFloat
    var ambientPaused: Bool = false

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or the app's own Reduce Motion setting.
    private var reduceMotion: Bool { systemReduceMotion || model.store.reduceMotion }
    @State private var playCount = 0
    @State private var glimpseToken = 0
    @State private var showGlimpse = false
    /// When the artwork or word was last tapped, to notice a double-tap without
    /// holding back the single tap (which plays the sound straight away).
    @State private var lastTap: Date?
    @State private var heartToken = 0

    var body: some View {
        let locked = !model.isUnlocked(item)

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
        .overlay(alignment: .bottom) {
            // Hidden while the first-run hint (chevron + text in RootView) is showing,
            // so the two never overlap.
            if model.store.hasLearnedGestures {
                SwipeUpHint(color: item.hintColor)
                    // Sits in the gap at the bottom of the page.
                    .padding(.bottom, max(bottomInset - 22, 8))
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !locked {
                QuickShareButton(item: item)
                    // Level with the swipe-up hint, in the corner, so the page stays art.
                    .padding(.trailing, 14)
                    .padding(.bottom, max(bottomInset - 34, 4))
            }
        }
        .overlay {
            HeartPop(token: heartToken, color: item.primaryText)
        }
        .background {
            // Colour stays the base layer; drifting type sits on it, behind the artwork.
            ZStack {
                item.background
                AmbientOnomatopoeiaBackground(
                    ink: item.primaryText,
                    luminance: item.backgroundLuminance,
                    paused: ambientPaused
                )
            }
        }
        // The plain tap, for phones without Core Haptics or with "Feel each word" off;
        // otherwise the word's own vibration plays from `tapped`.
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: playCount) { _, _ in
            model.store.hapticsEnabled && !model.playsWordHaptics
        }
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
                caption(locked: locked)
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
                caption(locked: locked)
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
                caption(locked: locked)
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
                caption(locked: locked)
                Spacer().frame(height: 20)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Pieces

    private func artwork(side: CGFloat, locked: Bool) -> some View {
        // Captured as a value so the Sendable scrollTransition closure doesn't touch main-actor state.
        let reduceMotion = reduceMotion
        return ArtworkView(item: item)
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
            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content
                    .offset(x: reduceMotion ? 0 : phase.value * -70)
                    .scaleEffect(reduceMotion ? 1 : 1 - abs(phase.value) * 0.08)
                    .opacity(1 - abs(phase.value) * 0.35)
            }
            .contentShape(Rectangle())
            .onTapGesture { tapped(locked: locked) }
            .contextMenu { menu(locked: locked) }
            .accessibilityLabel(locked ? "Locked artwork, \(item.romaji)" : "Artwork for \(item.romaji)")
            .accessibilityHint(locked ? "Opens the store" : "Plays the pronunciation")
            .accessibilityAddTraits(.isButton)
            .accessibilityActions { voiceOverActions(locked: locked) }
    }

    private func word(size: CGFloat, locked: Bool) -> some View {
        let reduceMotion = reduceMotion
        return VStack(spacing: 8) {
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
            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content.offset(x: reduceMotion ? 0 : phase.value * 40)
            }
            .contentShape(Rectangle())
            .onTapGesture { tapped(locked: locked) }
            .contextMenu { menu(locked: locked) }
            .accessibilityLabel("\(item.japanese), \(item.romaji)")
            .accessibilityValue(locked ? String(localized: "Locked") : item.primaryTranslation)
            .accessibilityHint(locked ? "Opens the store" : "Plays the pronunciation")
            .accessibilityAddTraits(.isButton)
            .accessibilityActions { voiceOverActions(locked: locked) }
            if !locked {
                PackMetaLine(item: item, color: item.secondaryText, compact: true)
                    .frame(maxWidth: .infinity, alignment: item.layout == .left ? .leading : .center)
            }
        }
    }

    private var romaji: some View {
        Text(item.romaji)
            .font(MatopeFont.monoFixed(13))
            .tracking(5)
            .foregroundStyle(item.secondaryText)
            .accessibilityHidden(true)
    }

    /// Romaji, plus a brief glimpse of the meaning after listening.
    /// The meaning fades in for a moment and leaves again, so the screen stays art.
    private func caption(locked: Bool) -> some View {
        let leading = item.layout == .left
        let reduceMotion = reduceMotion
        return VStack(alignment: leading ? .leading : .center, spacing: 14) {
            romaji
            ZStack(alignment: leading ? .leading : .center) {
                if locked {
                    let specialty = item.collection.isSpecialty
                    let offersVideo = !specialty && model.canWatchRewardedVideo && model.rewardedAds.isReady
                    HStack(spacing: 10) {
                        Button {
                            model.presentPaywall(for: item)
                        } label: {
                            capsule(offersVideo ? String(localized: "UNLOCK") : unlockLabel, systemImage: nil)
                        }
                        .buttonStyle(.plain)
                        if offersVideo {
                            Button {
                                model.watchRewardedVideo()
                            } label: {
                                capsule(String(localized: "FREE · \(model.monetization.rewarded.wordsPerVideo) WORDS"),
                                        systemImage: "play.fill")
                            }
                            .buttonStyle(.plain)
                            .disabled(model.rewardedAds.isShowing)
                            .accessibilityLabel("Watch a short video to unlock \(model.monetization.rewarded.wordsPerVideo) words for free")
                        }
                    }
                } else {
                    Text(item.primaryTranslation)
                        .font(MatopeFont.serif(19, italic: true))
                        .foregroundStyle(item.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .opacity(showGlimpse ? 1 : 0)
                        .offset(y: showGlimpse || reduceMotion ? 0 : 6)
                        .accessibilityHidden(!showGlimpse)
                }
            }
            .frame(height: 26)
        }
        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
            content.offset(x: reduceMotion ? 0 : phase.value * 90)
        }
    }

    private func capsule(_ title: String, systemImage: String?) -> some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 8, weight: .bold))
            }
            Text(title)
                .font(MatopeFont.monoFixed(10, bold: true))
                .tracking(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .overlay(Capsule().stroke(item.primaryText.opacity(0.6), lineWidth: 1))
        .foregroundStyle(item.primaryText)
        .contentShape(Capsule())
    }

    private var unlockLabel: String {
        if item.collection == .dialect { return String(localized: "UNLOCK DIALECTS") }
        if item.collection == .kango { return String(localized: "UNLOCK KANGO") }
        return String(localized: "UNLOCK ALL WORDS")
    }

    @ViewBuilder
    private func menu(locked: Bool) -> some View {
        if locked {
            Button {
                model.presentPaywall(for: item)
            } label: {
                Label("Unlock More Words", systemImage: "lock.open")
            }
            if !item.collection.isSpecialty && model.canWatchRewardedVideo {
                Button {
                    model.watchRewardedVideo()
                } label: {
                    Label("Watch a Video: \(model.monetization.rewarded.wordsPerVideo) Free Words",
                          systemImage: "play.rectangle")
                }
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

    /// The same things the gestures do, for VoiceOver's actions rotor.
    @ViewBuilder
    private func voiceOverActions(locked: Bool) -> some View {
        if locked {
            Button("Unlock More Words") { model.isPaywallPresented = true }
            if model.canWatchRewardedVideo {
                Button("Watch a video for \(model.monetization.rewarded.wordsPerVideo) free words") {
                    model.watchRewardedVideo()
                }
            }
        } else {
            Button("Hear pronunciation") { model.speak(item) }
            Button("Show meaning") { model.showDetail() }
            Button(model.store.isFavorite(item.id) ? "Remove from Favorites" : "Add to Favorites") {
                model.toggleFavorite(item)
            }
            Button("Share Artwork") { model.share(item, format: .square) }
        }
    }

    private func tapped(locked: Bool) {
        if locked {
            model.ensureAdsPrepared()
            model.isPaywallPresented = true
        } else {
            let now = Date()
            if let last = lastTap, now.timeIntervalSince(last) < 0.35 {
                // Second tap of a double-tap: keep the word (the first tap already played it).
                lastTap = nil
                model.favoriteByDoubleTap(item)
                heartToken += 1
                return
            }
            lastTap = now
            playCount += 1
            if model.store.pronounceOnTap { model.speak(item) }
            if model.playsWordHaptics { model.feel(item) }
            glimpseToken += 1
            let token = glimpseToken
            withAnimation(.easeOut(duration: 0.35)) { showGlimpse = true }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                guard token == glimpseToken else { return }
                withAnimation(.easeInOut(duration: 0.6)) { showGlimpse = false }
            }
        }
    }
}

/// A heart that rises and fades after a double-tap. Draws nothing at rest.
/// One tap shares the word as an image with its caption and link (square 1:1).
/// Hold for the story size or to save the image.
private struct QuickShareButton: View {
    @Environment(AppModel.self) private var model
    let item: Onomatopoeia

    var body: some View {
        Button {
            model.share(item, format: .square)
        } label: {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 15, weight: .light))
                .foregroundStyle(item.secondaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            ForEach(ShareFormat.allCases) { format in
                Button {
                    model.share(item, format: format)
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
        .accessibilityLabel("Share \(item.japanese)")
        .accessibilityHint("Shares the artwork. Touch and hold for more sizes or to save it.")
    }
}

struct HeartPop: View {
    let token: Int
    let color: Color
    @State private var shown = false

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: 64, weight: .light))
            .foregroundStyle(color)
            .scaleEffect(shown ? 1 : 0.6)
            .opacity(shown ? 0.85 : 0)
            .offset(y: shown ? -8 : 8)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: token) { _, _ in
                withAnimation(.spring(duration: 0.3, bounce: 0.5)) { shown = true }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 650_000_000)
                    withAnimation(.easeOut(duration: 0.35)) { shown = false }
                }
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
                Text(pack.displayName.uppercased())
                    .font(MatopeFont.monoFixed(10, bold: true))
                    .tracking(2)
            }
        }
        .foregroundStyle(item.primaryText)
        .padding(16)
        .background(item.background.opacity(0.55), in: Circle())
    }
}

// MARK: - Swipe-up hint

/// A small upward triangle that quietly says "the meaning is above".
private struct SwipeUpHint: View {
    let color: Color

    var body: some View {
        UpTriangle()
            .fill(color)
            .frame(width: 10, height: 7)
            .opacity(0.75)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct UpTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}
