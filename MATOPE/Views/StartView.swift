import SwiftUI

/// Launch animation and start screen.
///
/// The screen flicks through a few words' colours, the letters of MATOPE
/// drop in one by one like a sound landing, then it settles on the colour of
/// the word you'll see first, so entering the viewer is seamless.
/// Tap anywhere (or swipe) to begin.
struct StartView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or the app's own Reduce Motion setting.
    private var reduceMotion: Bool { systemReduceMotion || model.store.reduceMotion }
    let onEnter: () -> Void

    @State private var palette: Onomatopoeia?
    @State private var revealed = 0
    @State private var showsTagline = false
    @State private var showsPrompt = false
    @State private var entering = false

    private let letters = Array("MATOPE")

    var body: some View {
        let item = palette ?? model.currentItem
        let background = item?.background ?? Color(hex: "#111111")
        let ink = item?.primaryText ?? .white
        let soft = item?.secondaryText ?? .gray

        ZStack {
            background.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // The logo is drawn in the word's ink colour so it reads on every
                // background, and is wiped in left to right as the "letters land".
                let progress = CGFloat(revealed) / CGFloat(letters.count)
                Image("Logo")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 260)
                    .foregroundStyle(ink)
                    .mask(alignment: .leading) {
                        GeometryReader { geo in
                            Rectangle().frame(width: geo.size.width * progress)
                        }
                    }
                    .offset(y: revealed == letters.count ? 0 : -10)
                    .accessibilityLabel("MATOPE")

                Text("マトペ")
                    .font(MatopeFont.display(.gothic, size: 20))
                    .tracking(10)
                    .foregroundStyle(soft)
                    .padding(.top, 14)
                    .opacity(showsTagline ? 1 : 0)

                Text("Feel Japanese beyond words.")
                    .font(MatopeFont.serif(22, italic: true))
                    .foregroundStyle(ink)
                    .padding(.top, 30)
                    .opacity(showsTagline ? 1 : 0)
                    .offset(y: showsTagline ? 0 : 8)

                Spacer()

                VStack(spacing: 10) {
                    Text("\(model.library.items.count) WORDS  ·  \(model.library.items.count) ARTWORKS")
                        .font(MatopeFont.monoFixed(10))
                        .tracking(3)
                        .foregroundStyle(soft)
                    Text("TAP TO BEGIN")
                        .font(MatopeFont.monoFixed(11, bold: true))
                        .tracking(5)
                        .foregroundStyle(ink)
                        .phaseAnimator([1.0, 0.35]) { content, alpha in
                            content.opacity(alpha)
                        } animation: { _ in .easeInOut(duration: 1.1) }
                }
                .opacity(showsPrompt ? 1 : 0)
                .padding(.bottom, 56)
                .accessibilityAddTraits(.isButton)
            }
            .scaleEffect(entering ? 1.06 : 1)
            .opacity(entering ? 0 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture { enter() }
        .gesture(DragGesture(minimumDistance: 30).onEnded { _ in enter() })
        .matopeHaptic(.impact(weight: .light, intensity: 0.5), trigger: revealed)
        .task { await runIntro() }
    }

    private func runIntro() async {
        let target = model.currentItem
        if reduceMotion {
            palette = target
            revealed = letters.count
            showsTagline = true
            showsPrompt = true
            return
        }
        // After the first launch the intro is short: no colour wash, quicker letters,
        // and the prompt shows almost at once (about 0.7 s instead of 2.3 s).
        if model.store.hasSeenFullIntro {
            palette = target
            for index in 1...letters.count {
                withAnimation(.spring(duration: 0.3, bounce: 0.45)) { revealed = index }
                try? await Task.sleep(nanoseconds: 40_000_000)
            }
            withAnimation(.easeOut(duration: 0.4)) { showsTagline = true }
            try? await Task.sleep(nanoseconds: 250_000_000)
            withAnimation(.easeOut(duration: 0.4)) { showsPrompt = true }
            return
        }
        // 1. A quick wash through a few words' colours.
        let wash = Array(model.orderedItems.filter { $0.id != target?.id }.shuffled().prefix(5))
        for word in wash {
            withAnimation(.easeInOut(duration: 0.14)) { palette = word }
            try? await Task.sleep(nanoseconds: 120_000_000)
        }
        // 2. Settle on the first word's colour.
        withAnimation(.easeInOut(duration: 0.35)) { palette = target }
        try? await Task.sleep(nanoseconds: 220_000_000)
        // 3. Letters land one by one.
        for index in 1...letters.count {
            withAnimation(.spring(duration: 0.42, bounce: 0.55)) { revealed = index }
            try? await Task.sleep(nanoseconds: 75_000_000)
        }
        try? await Task.sleep(nanoseconds: 200_000_000)
        withAnimation(.easeOut(duration: 0.6)) { showsTagline = true }
        try? await Task.sleep(nanoseconds: 500_000_000)
        withAnimation(.easeOut(duration: 0.6)) { showsPrompt = true }
        model.store.markFullIntroSeen()
    }

    private func enter() {
        guard !entering else { return }
        withAnimation(.easeIn(duration: 0.35)) { entering = true }
        onEnter()
    }
}
