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
        }
    }

    private var mainContent: some View {
        @Bindable var model = model
        let item = model.currentItem

        return ZStack {
            (item?.background ?? .black).ignoresSafeArea()
            if model.orderedItems.isEmpty {
                EmptyLibraryView(message: model.loadError)
            } else {
                ViewerView()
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
        .sheet(isPresented: $model.isPaywallPresented) {
            PaywallView().environment(model)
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
                if let number = catalogueNumber {
                    Text(number)
                        .font(MatopeFont.monoFixed(9))
                        .tracking(2)
                        .opacity(0.7)
                        .contentTransition(.numericText())
                }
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
        return String(format: "No. %03d / %03d", index + 1, model.orderedItems.count)
    }
}

/// First-run hint (fades once the person has opened a meaning) and the ad bar.
private struct BottomChrome: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 10) {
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
    }
}

private struct EmptyLibraryView: View {
    let message: String?

    var body: some View {
        VStack(spacing: 12) {
            Text("MATOPE").font(MatopeFont.monoFixed(14, bold: true)).tracking(6)
            Text(message ?? "No words yet.")
                .font(MatopeFont.serif(18, italic: true))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .padding(40)
    }
}
