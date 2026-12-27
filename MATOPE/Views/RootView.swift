import StoreKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    /// Shown once per launch, over the viewer (can be turned off in Settings).
    @State private var showsStart = UserLibraryStore.storedShowsStartScreen()

    var body: some View {
        ZStack {
            mainContent
            if showsStart {
                StartView {
                    withAnimation(.easeInOut(duration: 0.55)) { showsStart = false }
                    model.didEnterViewer()
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .onAppear {
            if !showsStart { model.didEnterViewer() }
        }
        .onChange(of: model.reviewRequest) { _, _ in
            requestReview()
        }
        .onOpenURL { url in
            if showsStart {
                withAnimation(.easeInOut(duration: 0.55)) { showsStart = false }
                model.didEnterViewer()
            }
            model.handle(url)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.didBecomeActive() }
            if phase == .background { model.didEnterBackground() }
        }
    }

    private var mainContent: some View {
        @Bindable var model = model
        let item = model.currentItem

        let homeCovered = model.isGalleryPresented || model.isCollectionPresented
            || model.isStudyPresented || model.isSenseMapPresented || model.isPackPickerPresented

        return ZStack {
            (item?.background ?? .black).ignoresSafeArea()
            if model.orderedItems.isEmpty {
                AmbientOnomatopoeiaBackground(
                    ink: item?.primaryText ?? .white,
                    luminance: item?.backgroundLuminance ?? 0.1
                )
                .ignoresSafeArea()
                EmptyLibraryView(message: model.loadError)
            } else {
                ViewerView(ambientPaused: homeCovered || showsStart)
            }
        }
        .overlay(alignment: .top) { TopChrome().opacity(showsStart ? 0 : 1) }
        .overlay(alignment: .bottom) { BottomChrome().opacity(showsStart ? 0 : 1) }
        .overlay(alignment: .top) {
            if let message = model.faintNotice {
                Text(message)
                    .font(MatopeFont.monoFixed(10))
                    .tracking(1.5)
                    .foregroundStyle((item?.secondaryText ?? .white).opacity(0.85))
                    .padding(.top, 58)
                    .transition(.opacity.combined(with: .offset(y: -6)))
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if let related = model.relatedItem {
                RelatedPanel(item: related)
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .overlay(alignment: .top) {
            if let message = model.toast {
                ToastView(message: message).padding(.top, 52)
            }
        }
        .animation(.spring(duration: 0.35), value: model.toast)
        .animation(.easeInOut(duration: 0.4), value: model.faintNotice)
        .animation(.spring(duration: 0.4, bounce: 0.15), value: model.relatedItem?.id)
        .matopeHaptic(.impact(weight: .light), trigger: model.store.favoriteIDs.count)
        .preferredColorScheme((item?.isDarkBackground ?? true) ? .dark : .light)
        .sheet(item: $model.detailItem, onDismiss: { model.detailDidDismiss() }) { detail in
            DetailView(item: detail).environment(model)
        }
        .sheet(isPresented: $model.isPaywallPresented, onDismiss: { model.paywallPackID = nil }) {
            PaywallView().environment(model)
        }
        .sheet(isPresented: $model.isPackPickerPresented) {
            PackPickerView().environment(model)
        }
        .sheet(item: $model.shareImage) { share in
            ActivityView(items: share.activityItems)
                .presentationDetents([.medium, .large])
                .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $model.isGalleryPresented) {
            GalleryView().environment(model)
        }
        .fullScreenCover(isPresented: $model.isCollectionPresented) {
            CollectionView().environment(model)
        }
        .fullScreenCover(isPresented: $model.isStudyPresented) {
            StudyView().environment(model)
        }
        .fullScreenCover(isPresented: $model.isSenseMapPresented) {
            SenseMapView().environment(model)
        }
    }
}

/// Wordmark and two small, quiet buttons. Nothing else sits on the artwork.
private struct TopChrome: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let tint = model.currentItem?.secondaryText ?? .white
        HStack(spacing: 22) {
            VStack(alignment: .leading, spacing: 3) {
                Text("MATOPE")
                    .font(MatopeFont.monoFixed(12, bold: true))
                    .tracking(4)
                Button {
                    model.isPackPickerPresented = true
                } label: {
                    HStack(spacing: 6) {
                        Text(model.selectedCollection.japaneseTitle)
                        if let number = catalogueNumber {
                            Text(number)
                                .contentTransition(.numericText())
                        }
                    }
                    .font(MatopeFont.monoFixed(9))
                    .tracking(2)
                    .opacity(0.7)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Collections")
                .accessibilityValue(model.selectedCollection.title)
            }
            Spacer()
            Button {
                model.isSenseMapPresented = true
            } label: {
                Image(systemName: "circle.hexagongrid")
            }
            .accessibilityLabel("Sense Map")
            Button {
                model.isStudyPresented = true
            } label: {
                Image(systemName: "rectangle.on.rectangle.angled")
            }
            .accessibilityLabel("Study")
            Button {
                model.isCollectionPresented = true
            } label: {
                Image(systemName: "heart")
            }
            .accessibilityLabel("Your collection")
            Button {
                model.isGalleryPresented = true
            } label: {
                Image(systemName: "square.grid.2x2")
            }
            .accessibilityLabel("Gallery")
        }
        .font(.system(size: 17, weight: .light))
        .foregroundStyle(tint)
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .animation(.easeInOut(duration: 0.35), value: model.currentID)
    }

    /// "No. 012 / 100", like a catalogue entry.
    private var catalogueNumber: String? {
        guard let id = model.currentID,
              let index = model.orderedItems.firstIndex(where: { $0.id == id }) else { return nil }
        return String(format: String(localized: "No. %03d / %03d"), index + 1, model.orderedItems.count)
    }
}

/// First-run hint (fades once the person has opened a meaning) and the ad bar.
private struct BottomChrome: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 10) {
            if model.isMeaningLanguageNoticeVisible {
                MeaningLanguageNotice()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if !model.store.hasLearnedGestures {
                VStack(spacing: 4) {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 13, weight: .light))
                        .phaseAnimator([0.0, -6.0]) { content, y in
                            content.offset(y: y)
                        } animation: { _ in .easeInOut(duration: 0.9) }
                    Text("swipe up for meaning  ·  pull down for related")
                        .font(MatopeFont.monoFixed(10))
                        .tracking(1)
                    Text("tap to hear  ·  double-tap to keep")
                        .font(MatopeFont.monoFixed(10))
                        .tracking(1)
                }
                .foregroundStyle((model.currentItem?.secondaryText ?? .white).opacity(0.8))
                .transition(.opacity)
                .accessibilityHidden(true)
            }
            if model.showsBanner {
                AdBannerBar()
                    .background(AdBarBackground(item: model.currentItem).ignoresSafeArea(edges: .bottom))
            }
        }
        .animation(.easeOut(duration: 0.4), value: model.store.hasLearnedGestures)
        .animation(.spring(duration: 0.45, bounce: 0.12), value: model.isMeaningLanguageNoticeVisible)
    }
}

/// Shown once, the first time the viewer opens: which language meanings are in,
/// with a one-tap way to change it. Goes away by itself after a while.
private struct MeaningLanguageNotice: View {
    @Environment(AppModel.self) private var model
    @State private var interacted = false

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Meanings in")
                    .font(MatopeFont.monoFixed(9))
                    .tracking(1.5)
                    .textCase(.uppercase)
                    .opacity(0.7)
                Text(model.meaningLanguage.nativeName)
                    .font(MatopeFont.serif(19, relativeTo: .headline))
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(MeaningLanguage.allCases) { language in
                    Button {
                        model.setMeaningLanguage(language)
                        close(after: 1.2)
                    } label: {
                        if language == model.meaningLanguage {
                            Label(language.nativeName, systemImage: "checkmark")
                        } else {
                            Text(language.nativeName)
                        }
                    }
                }
            } label: {
                Text("Change")
                    .font(MatopeFont.mono(12, bold: true))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.16), in: Capsule())
            }
            .simultaneousGesture(TapGesture().onEnded { interacted = true })
            Button {
                model.isMeaningLanguageNoticeVisible = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(6)
            }
            .accessibilityLabel("Close")
        }
        .foregroundStyle(.white)
        .padding(.leading, 18)
        .padding(.trailing, 10)
        .padding(.vertical, 12)
        .background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 18)
        .accessibilityElement(children: .contain)
        .task {
            // Stays a while; longer if the person is choosing.
            try? await Task.sleep(nanoseconds: 9_000_000_000)
            if !interacted { model.isMeaningLanguageNoticeVisible = false }
        }
    }

    private func close(after seconds: Double) {
        interacted = true
        Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            model.isMeaningLanguageNoticeVisible = false
        }
    }
}

private struct EmptyLibraryView: View {
    let message: String?

    var body: some View {
        VStack(spacing: 12) {
            Text("MATOPE").font(MatopeFont.monoFixed(14, bold: true)).tracking(6)
            Text(message ?? String(localized: "No words yet."))
                .font(MatopeFont.serif(18, italic: true))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .padding(40)
    }
}
